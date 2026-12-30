using System.Text.Json;
using Cornice.Core;
using Xunit;

public class CoreTests
{
    // Themes

    [Fact] public void TheWallpaperPicksTheTheme()
    {
        Assert.Equal("great-wave", Palette.Resolve("auto", @"C:\x\Great-Wave.jpg").Name); Assert.Equal("red-fuji", Palette.Resolve("auto", @"C:\wave\red-something-fuji.png").Name);
        Assert.Equal("catppuccin", Palette.Resolve("auto", @"C:\x\red.png").Name); Assert.Equal("catppuccin", Palette.Resolve("auto", null).Name); Assert.Equal("catppuccin", Palette.Resolve("auto", "").Name);
        Assert.Equal("horatii", Palette.Resolve("horatii", @"C:\x\wave.jpg").Name); Assert.Equal("catppuccin", Palette.Resolve("gone", null).Name);
        foreach (var (file, theme) in new[] { ("The oath of the Horatii.jpg", "horatii"), ("tago.png", "tago-bay"), ("ejiri.png", "tago-bay"), ("Gaifu.png", "red-fuji"), ("kanagawa.png", "great-wave") }) Assert.Equal(theme, Palette.Matching("/x/" + file));
    }
    [Fact] public void EveryThemeHasItsColours()
    {
        Assert.All(Palette.Names, n => Assert.Equal(n, Palette.Named(n)!.Name)); Assert.Null(Palette.Named("tavolozza"));
        // The same numbers as in the Mac app.
        var p = Palette.Named("great-wave")!; Assert.Equal((0x1b2748u, 0xf2ecdcu, 0x1b234au, 0x9cc3ddu, 0x6fb1c9u, 0xd4b07au, 0xd96b5cu), (p.Pill, p.Highlight, p.OnHighlight, p.Icon, p.Accent, p.Warning, p.Critical));
        Assert.Equal((0x151f40u, 0xdce9f5u, 0x1b234au, 0xbdc98au), (p.Terminal.Pill, p.Terminal.Highlight, p.Terminal.OnHighlight, p.Terminal.Ansi.Yellow));
        var c = Palette.Named("catppuccin")!; Assert.Equal((0xeed49fu, 0xd9e2a2u, 0xc6a0f6u, 0xd9e2a2u), (c.Ansi.Yellow, c.Terminal.Ansi.Yellow, c.Warning, c.Terminal.Warning));
        Assert.Equal(["Follow the wallpaper", "Follow Tavolozza", "Great Wave"], new[] { "auto", "tavolozza", "great-wave" }.Select(Palette.Title));
    }
    static string Tavolozza(int version = 1, string text = "#eeeeee", int colours = 16) =>
        $$"""{"version":{{version}},"name":"great-wave","light":{},"dark":{"background":"#101820","surface":"#1","border":"#303840","muted":"#808890","subtext":"#b0b8c0","text":"{{text}}","accent":"#7fb08f","onAccent":"#101820","ansi":[{{string.Join(",", Enumerable.Range(0, colours).Select(i => $"\"#0000{i:x2}\""))}}] } }""";
    [Fact] public void FollowsTavolozza()
    {
        var p = Palette.Resolve("tavolozza", "/x/wave.jpg", Tavolozza()); Assert.Equal("tavolozza", p.Name); Assert.Equal((0x101820u, 0x7fb08fu, 0x101820u), (p.Pill, p.Highlight, p.OnHighlight)); Assert.Equal(new Ansi(1, 2, 3, 4, 5, 6), p.Ansi); Assert.Equal(p, p.Terminal);
        // Without a file it can read, it follows the wallpaper.
        foreach (var bad in new[] { null, "", "{}", "[]", "3", """{"version":"x"}""", """{"version":1,"dark":3}""", Tavolozza(2), Tavolozza(text: "red"), Tavolozza(colours: 1) }) Assert.Equal("great-wave", Palette.Resolve("tavolozza", "/x/wave.jpg", bad).Name);
        Assert.Equal("great-wave", Palette.Resolve("auto", "/x/wave.jpg", Tavolozza()).Name);
    }
    [Fact] public void ReadsAFileThatTavolozzaWrote()
    {
        var p = Palette.FromTavolozza(File.ReadAllText("palette.json"))!; Assert.Equal((0x0f1c2du, 0xcaac7fu, 0x0f1c2du, 0xe4ecf6u, 0x71bdc1u, 0xc5aa77u, 0xda9c96u), (p.Pill, p.Highlight, p.OnHighlight, p.Text, p.Accent, p.Warning, p.Critical));
    }
    [Fact] public void Colours()
    {
        Assert.Equal(0x101010u, Rgb.Dark(0x101010)); Assert.True(Rgb.Hsl(Rgb.Dark(0x9cc3dd)).L <= 0.345); Assert.Equal("#0a0b0c", Rgb.Hex(0x0a0b0c)); Assert.Equal(0x7f7f7fu, Rgb.Mix(0, 0xffffff, 0.5));
        foreach (uint c in new uint[] { 0xb0432e, 0x7fb08f, 0x5f8fd0, 0x808080, 0xffffff }) { var v = Rgb.Hsl(c); Assert.Equal(c, Rgb.From(v.H, v.S, v.L)); }
        foreach (var bad in new[] { null, "", "#12345", "1234567", "#12345g", "#+12345" }) Assert.Throws<FormatException>(() => Rgb.Parse(bad));
    }
    [Fact] public void TheSchemeOfWindowsTerminal()
    {
        using var d = JsonDocument.Parse(TerminalScheme.Json(Palette.Named("great-wave")!)); var s = d.RootElement.GetProperty("schemes")[0];
        Assert.Equal("Cornice", s.GetProperty("name").GetString()); Assert.Equal("#151f40", s.GetProperty("background").GetString()); Assert.Equal("#a293c4", s.GetProperty("purple").GetString());
        foreach (var k in new[] { "black", "red", "green", "yellow", "blue", "purple", "cyan", "white" }) { Assert.Matches("^#[0-9a-f]{6}$", s.GetProperty(k).GetString()); Assert.Matches("^#[0-9a-f]{6}$", s.GetProperty("bright" + char.ToUpper(k[0]) + k[1..]).GetString()); }
    }

    // Weather

    [Fact] public void Forecast()
    {
        var w = Weather.Parse("""{"current":{"temperature_2m":7.5,"apparent_temperature":-0.6,"relative_humidity_2m":81,"weather_code":80,"is_day":0,"wind_speed_10m":12.6,"wind_direction_10m":350,"wind_gusts_10m":30.2,"uv_index":0.0},"daily":{"sunrise":["2026-12-27T07:48"],"sunset":["2026-12-27T16:41"],"uv_index_max":[1.35]}}""");
        Assert.Equal(["N", "rain", "Light showers", "7:48 AM", "4:41 PM"], new[] { w.Direction, w.Icon, w.Summary, w.Sunrise, w.Sunset }); Assert.Equal([8, -1, 13, 30, 81], new[] { w.Temperature, w.Feels, w.Wind, w.Gusts, w.Humidity });
        Assert.Equal(1.35, w.UvMax); Assert.StartsWith("0.0 (max 1.", w.UvText);
        foreach (var bad in new[] { "", "{}", "[]", """{"current":{"temperature_2m":"x"}}""" }) Assert.Throws<FormatException>(() => Weather.Parse(bad));
    }
    [Fact] public void ForecastWithoutUvOrSunTimes()
    {
        foreach (var daily in new[] { "{}", """{"sunrise":[],"uv_index_max":[null]}""" })
        {
            var w = Weather.Parse($$"""{"current":{"temperature_2m":1,"apparent_temperature":1,"relative_humidity_2m":1,"weather_code":0,"is_day":1,"wind_speed_10m":1,"wind_direction_10m":1,"wind_gusts_10m":1},"daily":{{daily}} }""");
            Assert.Null(w.UvMax); Assert.Equal(("0.0", "–", "–"), (w.UvText, w.Sunrise, w.Sunset));
        }
    }
    [Fact] public void EveryWeatherHasASymbol()
    {
        foreach (int code in new[] { 0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 99, 4 }) foreach (var day in new[] { true, false })
        { var c = Weather.Condition(code, day); Assert.Equal(code == 4, c.Text == "Unknown"); Assert.True(Icons.All.ContainsKey(c.Icon), c.Icon); }
    }
    [Fact] public void TimesCompassAndMoon()
    {
        Assert.Equal(["12:05 AM", "12:00 PM", "–", "–"], new[] { "2026-01-01T00:05", "2026-01-01T12:00", null, "x" }.Select(Weather.Time)); Assert.Equal(["N", "NE", "E", "S", "N", "N"], new[] { 0, 22.5, 90, 200, 337.5, 360 }.Select(Weather.Compass));
        var start = DateTimeOffset.FromUnixTimeSeconds(947182440); Assert.Equal(("New moon", 0), Weather.Moon(start)); Assert.Equal(("Full moon", 100), Weather.Moon(start.AddDays(14.765)));
    }
    [Fact] public void Places()
    {
        Assert.Equal(new Place(1.5, -2.25, "X"), Weather.PlaceOf("""{"loc":"1.5,-2.25","city":"X"}""")); foreach (var bad in new[] { "", "{}", """{"loc":""}""", """{"loc":"1,2,3"}""", """{"loc":4}""", """{"loc":"95,0"}""" }) Assert.Null(Weather.PlaceOf(bad));
        Assert.Equal(new Place(41.9, -12.5), Place.Parse(" 41,9", "-12.5", " ")); foreach (var (a, o) in new[] { ("", ""), ("91", "0"), ("0", "181"), ("x", "1"), ("NaN", "1"), ("1", "") }) Assert.Null(Place.Parse(a, o, ""));
        var u = new Uri(Weather.Url(new(41.9, -12.5, "Secret"))); Assert.Equal("api.open-meteo.com", u.Host); Assert.Contains("latitude=41.9&longitude=-12.5&", u.Query); Assert.DoesNotContain("Secret", u.Query);
    }

    // Readings

    [Fact] public void TheClockWaitsForAnEvenSecond()
    {
        var t = new DateTime(2026, 12, 30, 23, 59, 58, 500);
        for (int i = 0; i < 40; i++) { var next = t + Clock.Wait(t); Assert.InRange((next - t).TotalSeconds, 0.015, 2.016); Assert.Equal(0, next.Second % 2); Assert.InRange(next.Millisecond, 14, 16); t = next.AddMilliseconds(i * 13); }
        // So no minute begins between two looks at the clock.
        var a = new DateTime(2026, 12, 30, 23, 59, 59, 990); Assert.Equal(new DateTime(2026, 12, 31, 0, 0, 0, 15), a + Clock.Wait(a));
    }
    [Fact] public void TimeAndDate()
    {
        var t = new DateTime(2026, 5, 3, 16, 5, 0); Assert.Equal("4:05 PM", Clock.Time(t, "h:mm tt")); Assert.Equal("16:05", Clock.Time(t, "HH:mm")); Assert.Equal("16:05", Clock.Time(t, "H.mm")); Assert.Equal("03 May Sun", Clock.Date(t));
    }
    [Fact] public void JobsRunWhenDue()
    {
        int often = 0, seldom = 0, problems = 0; var j = new Jobs(_ => problems++); j.Add(0, () => { often++; throw new IOException(); }); j.Add(10, () => seldom++);
        for (long now = 0; now <= 20_000; now += 2_000) j.Run(now + now % 7); Assert.Equal((11, 3, 11), (often, seldom, problems));
        j.Run(20_100, everything: true); Assert.Equal(4, seldom); j.Run(28_000); Assert.Equal(4, seldom); j.Run(30_000); Assert.Equal(5, seldom);
        j.Run(9_000_000); Assert.Equal(6, seldom); // after a long sleep: once, not once for each time it missed
    }
    [Fact] public void Processor()
    {
        Assert.Null(Reading.Cpu(null, (1, 2, 3))); Assert.Equal(25, Reading.Cpu((100, 200, 50), (175, 280, 70))); Assert.Null(Reading.Cpu((1, 1, 1), (1, 1, 1))); Assert.Null(Reading.Cpu((9, 9, 9), (1, 1, 1))); Assert.Equal(0, Reading.Cpu((0, 0, 0), (100, 100, 0)));
        Assert.Equal([Level.Normal, Level.Warning, Level.Critical], new[] { 74, 75, 90 }.Select(v => Reading.Of(v, 75, 90))); Assert.Equal("9.8G", Reading.Gigabytes(10_522_669_875));
    }
    [Fact] public void Batteries()
    {
        Assert.Equal(new Battery(64, false, 312), Battery.From(0, 0, 64, 18720)); Assert.Equal(new Battery(64, true), Battery.From(1, 8, 64, 18720)); Assert.Equal(new Battery(5, false), Battery.From(0, 4, 5, -1));
        Assert.Null(Battery.From(1, 128, 255, -1)); Assert.Null(Battery.From(255, 255, 50, -1)); Assert.Null(Battery.From(1, 0, 255, -1));
        Assert.True(new Battery(29, false).Low); Assert.False(new Battery(5, true).Low); Assert.Equal("2:05 h", new Battery(5, false, 125).Remaining); Assert.Equal("No estimate", new Battery(5, false).Remaining);
    }
    [Fact] public void OrganisationNames()
    {
        Assert.True(GitHub.Valid("some-org1")); foreach (var bad in new[] { "", "-a", "a-", "a--b", "a b", "a&q=x", "a/b", "a\n", new string('a', 40) }) Assert.False(GitHub.Valid(bad), bad); Assert.Equal("search/issues?q=org:acme+is:pr+is:open&per_page=1", GitHub.Query("acme"));
    }

    // Desktops

    static readonly Guid A = Guid.Parse("11111111-2222-3333-4444-555555555555"), B = Guid.Parse("aaaaaaaa-2222-3333-4444-555555555555"), C = Guid.Parse("cccccccc-2222-3333-4444-555555555555");
    static byte[] Ids(params Guid[] g) => g.SelectMany(x => x.ToByteArray()).ToArray();
    [Fact] public void DesktopsFromTheRegistry()
    {
        var l = Desktop.List(Ids(A, B, C), B.ToByteArray(), id => id == C ? "Music" : null, [(B, new("b.exe", "Zed")), (B, new("a.exe", "Alpha")), (B, new("b.exe", "Zed")), (C, new("c.exe", "C"))]);
        Assert.Equal([1, 2, 3], l.Select(d => d.Number)); Assert.Equal([false, true, false], l.Select(d => d.Active)); Assert.Equal(["Desktop 1", "Desktop 2", "Music"], l.Select(d => d.Title)); Assert.Equal(["a.exe", "b.exe"], l[1].Programs.Select(p => p.Key));
        Assert.Equal((-1, 0, 1), (Desktop.Steps(l, A), Desktop.Steps(l, B), Desktop.Steps(l, C))); Assert.Null(Desktop.Steps(l, Guid.NewGuid()));
    }
    [Fact] public void BeforeThereIsASecondDesktop()
    {
        var one = Assert.Single(Desktop.List(null, null, _ => null, [(A, new("a.exe", "A"))])); Assert.True(one.Active); Assert.Equal(1, one.Number); Assert.Single(one.Programs);
        Assert.True(Assert.Single(Desktop.List(Ids(A), null, _ => null, [])).Active); Assert.Equal(2, Desktop.List([.. Ids(A, B), 1, 2], [1], _ => null, []).Count); Assert.Null(Desktop.Steps(Desktop.List(Ids(A, B), null, _ => null, []), A));
    }
    [Fact] public void ManyDesktopsHideTheProgramsOfInactiveOnes()
    {
        var p = Enumerable.Range(1, 6).Select(i => new Program($"{i}", $"{i}")).ToList(); var on = new Desktop(A, 1, null, true, p); Assert.Equal(4, on.Icons(9).Count()); Assert.Empty((on with { Active = false }).Icons(9)); Assert.Equal(4, (on with { Active = false }).Icons(5).Count());
    }

    // Layout

    static readonly Layout.Item[] pills = [new("desktops", 120, false), new("title", 300, false, 4, true), new("weather", 120, false, 5), new("github", 50, false, 6), new("stats", 150, true, 1), new("date", 120, true, 2), new("time", 100, true)];
    [Fact] public void PillsOnAWideScreen()
    {
        var at = Layout.Place(pills, 1920); Assert.Equal((12, 120), at["desktops"]); Assert.Equal((138, 300), at["title"]); Assert.Equal((444, 120), at["weather"]); Assert.Equal((1808, 100), at["time"]); Assert.Equal((1682, 120), at["date"]); Assert.Equal(7, at.Count);
        Assert.False(Layout.Place([new("battery", 0, true)], 1000).ContainsKey("battery"));
    }
    [Fact] public void PillsNeverOverlap()
    {
        for (int w = 200; w < 1400; w += 7)
        {
            var at = Layout.Place(pills, w).OrderBy(p => p.Value.X).ToList(); Assert.Contains(at, p => p.Key == "time"); Assert.Contains(at, p => p.Key == "desktops"); if (w < 260) continue;
            for (int i = 1; i < at.Count; i++) Assert.True(at[i].Value.X - at[i - 1].Value.X - at[i - 1].Value.Width >= Layout.Gap - 0.001, $"{w}: {at[i - 1]} {at[i]}");
            Assert.True(at[^1].Value.X + at[^1].Value.Width <= w - 11.99); if (at.FirstOrDefault(p => p.Key == "title") is { Key: not null } t) Assert.InRange(t.Value.Width, Layout.Least, 300);
        }
        var tight = Layout.Place(pills, 900); Assert.InRange(tight["title"].Width, 90, 299); Assert.Equal(7, tight.Count); // the title gives way first
        Assert.DoesNotContain("github", Layout.Place(pills, 780).Keys); Assert.Contains("weather", Layout.Place(pills, 780).Keys);
    }
    [Fact] public void ACardStaysOnTheScreen() { Assert.Equal(12, Layout.Card(12, 40, 264, 1000)); Assert.Equal(724, Layout.Card(950, 38, 264, 1000)); Assert.Equal(388, Layout.Card(500, 40, 264, 1000)); }

    // Store

    static string Temporary() => Directory.CreateTempSubdirectory().FullName;
    [Fact] public void SettingsAreKept()
    {
        var d = Temporary(); var bar = new Store<AppState>(d); var command = new Store<AppState>(d); int told = 0; bar.Changed += () => told++;
        bar.Update(s => s with { Theme = "horatii" }); bar.Update(s => s with { Theme = "horatii" }); Assert.Equal(1, told); command.Reload(); Assert.Equal("horatii", command.State.Theme);
        command.Update(s => s with { Theme = "red-fuji", Place = new(1, 2, "X") }); bar.Reload(); bar.Reload(); Assert.Equal(2, told); Assert.Equal("red-fuji", bar.State.Theme); Assert.Equal(new Place(1, 2, "X"), new Store<AppState>(d).State.Place);
        var f = Path.Combine(d, "state.json"); File.WriteAllText(f, "{}"); var s = new Store<AppState>(d).State; Assert.Equal(("auto", "", null), (s.Theme, s.GithubOrg, s.Place)); Assert.Empty(s.Hidden);
        File.WriteAllText(f, "oops"); Assert.Equal("auto", new Store<AppState>(d).State.Theme); Assert.Equal("oops", File.ReadAllText(f + ".damaged"));
    }
    [Fact] public void HidingPills()
    {
        var s = new AppState().Show("time", false); Assert.Equal(["time"], s.Hidden); Assert.Equal(["time"], s.Show("time", false).Hidden); Assert.Empty(s.Show("time", true).Hidden);
    }
    [Fact] public void AFailedSaveIsTold()
    {
        var d = Temporary(); File.WriteAllText(Path.Combine(d, "x"), ""); string? m = null; var s = new Store<AppState>(Path.Combine(d, "x", "y")) { Problem = t => m = t }; s.Update(x => x with { Theme = "horatii" }); Assert.NotNull(m); Assert.Equal("horatii", s.State.Theme);
    }
}
