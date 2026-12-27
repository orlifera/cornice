import Foundation

struct Weather: Equatable {
    var symbol, summary: String
    var temperature, feels, humidity, wind, gusts: Int
    var direction: String
    var uv: Double, uvMax: Double?
    var sunrise, sunset: String

    static func url(_ p: Place) -> URL {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [("latitude", "\(p.lat)"), ("longitude", "\(p.lon)"), ("current", "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index"),
                        ("daily", "sunrise,sunset,uv_index_max"), ("timezone", "auto"), ("forecast_days", "1")].map { URLQueryItem(name: $0.0, value: $0.1) }
        return c.url!
    }
    private struct Answer: Decodable {
        struct Current: Decodable { var temperature_2m, apparent_temperature, relative_humidity_2m, wind_speed_10m, wind_direction_10m, wind_gusts_10m: Double; var weather_code, is_day: Int; var uv_index: Double? }
        struct Daily: Decodable { var sunrise, sunset: [String]?; var uv_index_max: [Double?]? }
        var current: Current, daily: Daily?
    }
    static func parse(_ d: Data) throws -> Weather {
        let a = try JSONDecoder().decode(Answer.self, from: d), c = a.current, k = condition(c.weather_code, day: c.is_day == 1)
        return Weather(symbol: k.symbol, summary: k.text, temperature: round(c.temperature_2m), feels: round(c.apparent_temperature), humidity: round(c.relative_humidity_2m), wind: round(c.wind_speed_10m), gusts: round(c.wind_gusts_10m),
                       direction: compass(c.wind_direction_10m), uv: c.uv_index ?? 0, uvMax: a.daily?.uv_index_max?.first ?? nil, sunrise: clock(a.daily?.sunrise?.first), sunset: clock(a.daily?.sunset?.first))
    }
    static func round(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }
    static func compass(_ degrees: Double) -> String { ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][((Int(((degrees + 22.5) / 45).rounded(.down)) % 8) + 8) % 8] }
    /// "2026-09-19T06:55" becomes "6:55 AM".
    static func clock(_ iso: String?) -> String {
        guard let t = iso?.split(separator: "T").last?.split(separator: ":"), t.count >= 2, let h = Int(t[0]) else { return "—" }
        return "\(h % 12 == 0 ? 12 : h % 12):\(t[1]) \(h >= 12 ? "PM" : "AM")"
    }
    /// WMO weather codes.
    static func condition(_ code: Int, day: Bool) -> (symbol: String, text: String) {
        switch code {
        case 0: (day ? "sun.max.fill" : "moon.stars.fill", "Clear")
        case 1: (day ? "sun.max.fill" : "moon.stars.fill", "Mainly clear")
        case 2: (day ? "cloud.sun.fill" : "cloud.moon.fill", "Partly cloudy")
        case 3: ("cloud.fill", "Overcast")
        case 45: ("cloud.fog.fill", "Fog")
        case 48: ("cloud.fog.fill", "Rime fog")
        case 51: ("cloud.drizzle.fill", "Light drizzle")
        case 53: ("cloud.drizzle.fill", "Drizzle")
        case 55: ("cloud.drizzle.fill", "Dense drizzle")
        case 56, 57: ("cloud.sleet.fill", "Freezing drizzle")
        case 61: ("cloud.rain.fill", "Light rain")
        case 63: ("cloud.rain.fill", "Rain")
        case 65: ("cloud.heavyrain.fill", "Heavy rain")
        case 66, 67: ("cloud.sleet.fill", "Freezing rain")
        case 71: ("cloud.snow.fill", "Light snow")
        case 73: ("cloud.snow.fill", "Snow")
        case 75: ("wind.snow", "Heavy snow")
        case 77: ("cloud.snow.fill", "Snow grains")
        case 80: (day ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill", "Light showers")
        case 81: (day ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill", "Showers")
        case 82: ("cloud.heavyrain.fill", "Violent showers")
        case 85: ("cloud.snow.fill", "Snow showers")
        case 86: ("wind.snow", "Heavy snow showers")
        case 95: ("cloud.bolt.fill", "Thunderstorm")
        case 96: ("cloud.bolt.rain.fill", "Thunderstorm, hail")
        case 99: ("cloud.bolt.rain.fill", "Thunderstorm, heavy hail")
        default: ("cloud.fill", "Unknown")
        }
    }
    /// Phase name and lit percentage, counted from the new moon of 6 January 2000.
    static func moon(_ now: Date) -> (name: String, percent: Int) {
        let days = (now.timeIntervalSince1970 - 947182440) / 86400, phase = days / 29.530588853 - (days / 29.530588853).rounded(.down)
        let names = ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"]
        return (names[Int((phase * 8 + 0.5).rounded(.down)) % 8], round((1 - cos(2 * .pi * phase)) / 2 * 100))
    }
}

/// The answer of ipinfo.io.
struct NetworkPlace: Decodable {
    var loc: String, city: String?
    var place: Place? { let p = loc.split(separator: ",").compactMap { Double($0) }; return p.count == 2 ? Place(lat: p[0], lon: p[1], name: city) : nil }
}
