using System.Globalization;
using System.Text.Json;

namespace Cornice.Core;

public sealed record Weather(string Icon, string Summary, int Temperature, int Feels, int Humidity, int Wind, int Gusts, string Direction, double Uv, double? UvMax, string Sunrise, string Sunset)
{
    public static string Url(Place p) => string.Create(CultureInfo.InvariantCulture, $"https://api.open-meteo.com/v1/forecast?latitude={p.Lat}&longitude={p.Lon}") +
        "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index&daily=sunrise,sunset,uv_index_max&timezone=auto&forecast_days=1";

    /// Throws FormatException on anything that is not a forecast.
    public static Weather Parse(string json)
    {
        try
        {
            using var d = JsonDocument.Parse(json); var c = d.RootElement.GetProperty("current"); double N(string k) => c.GetProperty(k).GetDouble();
            JsonElement? First(string k) => d.RootElement.TryGetProperty("daily", out var day) && day.TryGetProperty(k, out var l) && l.ValueKind == JsonValueKind.Array && l.GetArrayLength() > 0 && l[0].ValueKind != JsonValueKind.Null ? l[0] : null;
            var (icon, text) = Condition((int)N("weather_code"), N("is_day") == 1);
            return new(icon, text, Round(N("temperature_2m")), Round(N("apparent_temperature")), Round(N("relative_humidity_2m")), Round(N("wind_speed_10m")), Round(N("wind_gusts_10m")), Compass(N("wind_direction_10m")),
                c.TryGetProperty("uv_index", out var u) && u.ValueKind == JsonValueKind.Number ? u.GetDouble() : 0, First("uv_index_max")?.GetDouble(), Time(First("sunrise")?.GetString()), Time(First("sunset")?.GetString()));
        }
        catch (Exception e) when (e is JsonException or KeyNotFoundException or InvalidOperationException) { throw new FormatException("not a forecast", e); }
    }
    static int Round(double x) => (int)Math.Floor(x + 0.5);
    public static string Compass(double degrees) => new[] { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }[(((int)Math.Floor((degrees + 22.5) / 45) % 8) + 8) % 8];
    /// "2026-09-19T06:55" becomes "6:55 AM".
    public static string Time(string? iso) => iso?.Split('T')[^1].Split(':') is { Length: >= 2 } t && int.TryParse(t[0], out var h) ? $"{(h % 12 == 0 ? 12 : h % 12)}:{t[1]} {(h >= 12 ? "PM" : "AM")}" : "–";
    public string UvText => Uv.ToString("0.0", CultureInfo.InvariantCulture) + (UvMax is { } m ? $" (max {m.ToString("0.0", CultureInfo.InvariantCulture)})" : "");
    /// WMO weather codes. The icons are in `Icons`.
    public static (string Icon, string Text) Condition(int code, bool day) => code switch
    {
        0 => (day ? "sun" : "moon", "Clear"), 1 => (day ? "sun" : "moon", "Mainly clear"), 2 => (day ? "cloud-sun" : "cloud-moon", "Partly cloudy"), 3 => ("cloud", "Overcast"),
        45 => ("fog", "Fog"), 48 => ("fog", "Rime fog"),
        51 => ("drizzle", "Light drizzle"), 53 => ("drizzle", "Drizzle"), 55 => ("drizzle", "Dense drizzle"), 56 or 57 => ("sleet", "Freezing drizzle"),
        61 => ("rain", "Light rain"), 63 => ("rain", "Rain"), 65 => ("rain", "Heavy rain"), 66 or 67 => ("sleet", "Freezing rain"),
        71 => ("snow", "Light snow"), 73 => ("snow", "Snow"), 75 => ("snow", "Heavy snow"), 77 => ("snow", "Snow grains"),
        80 => ("rain", "Light showers"), 81 => ("rain", "Showers"), 82 => ("rain", "Violent showers"), 85 => ("snow", "Snow showers"), 86 => ("snow", "Heavy snow showers"),
        95 => ("storm", "Thunderstorm"), 96 => ("storm", "Thunderstorm, hail"), 99 => ("storm", "Thunderstorm, heavy hail"), _ => ("cloud", "Unknown"),
    };
    /// Phase name and lit percentage, counted from the new moon of 6 January 2000.
    public static (string Name, int Percent) Moon(DateTimeOffset now)
    {
        double days = (now.ToUnixTimeMilliseconds() / 1000.0 - 947182440) / 86400, phase = days / 29.530588853 - Math.Floor(days / 29.530588853);
        string[] names = ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"];
        return (names[(int)Math.Floor(phase * 8 + 0.5) % 8], Round((1 - Math.Cos(2 * Math.PI * phase)) / 2 * 100));
    }
    /// The answer of ipinfo.io. Null when it has no location.
    public static Place? PlaceOf(string json)
    {
        try
        {
            using var d = JsonDocument.Parse(json); var l = d.RootElement.GetProperty("loc").GetString()?.Split(','); if (l is not { Length: 2 }) return null;
            return Place.Parse(l[0], l[1], d.RootElement.TryGetProperty("city", out var c) ? c.GetString() ?? "" : "");
        }
        catch (Exception e) when (e is JsonException or KeyNotFoundException or InvalidOperationException) { return null; }
    }
}
