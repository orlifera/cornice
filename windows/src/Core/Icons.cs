namespace Cornice.Core;

/// Symbols as lines in a box of 24 by 24, the ones of the landing page. The pen is 1.8 wide with round ends.
public static class Icons
{
    const string Cloud = "M7 14.5 a4 4 0 0 1 -0.4 -7.96 a5.4 5.4 0 0 1 10.4 1 a3.5 3.5 0 0 1 0.4 6.96 z ";
    public static readonly Dictionary<string, string> All = new()
    {
        ["plus"] = "M12 6 v12 M6 12 h12",
        ["window"] = "M5 4.5 h14 a2 2 0 0 1 2 2 v11 a2 2 0 0 1 -2 2 h-14 a2 2 0 0 1 -2 -2 v-11 a2 2 0 0 1 2 -2 z M3 9 h18",
        ["desktops"] = "M4 4 h16 v10 h-16 z M4 19.5 h4 M10 19.5 h4 M16 19.5 h4",
        ["wind"] = "M3 9 h11 a3 3 0 1 0 -3 -3 M3 13 h16 a3 3 0 1 1 -3 3 M3 17 h7 a2.5 2.5 0 1 1 -2.5 2.5",
        ["branch"] = "M12 21 v-7 M12 14 c0 -4 -6 -3 -6 -9 M12 14 c0 -4 6 -3 6 -9 M3 8 l3 -3 l3 3 M15 8 l3 -3 l3 3",
        ["memory"] = "M4.5 6 h15 a2 2 0 0 1 2 2 v7 a2 2 0 0 1 -2 2 h-15 a2 2 0 0 1 -2 -2 v-7 a2 2 0 0 1 2 -2 z M6 17 v2.5 M10 17 v2.5 M14 17 v2.5 M18 17 v2.5",
        ["cpu"] = "M8 6 h8 a2 2 0 0 1 2 2 v8 a2 2 0 0 1 -2 2 h-8 a2 2 0 0 1 -2 -2 v-8 a2 2 0 0 1 2 -2 z M9 2.5 v3.5 M15 2.5 v3.5 M9 18 v3.5 M15 18 v3.5 M2.5 9 h3.5 M2.5 15 h3.5 M18 9 h3.5 M18 15 h3.5",
        ["calendar"] = "M6.5 5 h11 a3 3 0 0 1 3 3 v9 a3 3 0 0 1 -3 3 h-11 a3 3 0 0 1 -3 -3 v-9 a3 3 0 0 1 3 -3 z M3.5 10 h17 M8 2.5 v3.5 M16 2.5 v3.5",
        ["clock"] = "M3 12 a9 9 0 1 0 18 0 a9 9 0 1 0 -18 0 M12 7 v5 l3 2",
        ["wifi"] = "M2.5 9.5 a14 14 0 0 1 19 0 M6 13.2 a9 9 0 0 1 12 0 M9.3 16.7 a4 4 0 0 1 5.4 0 M12 20 v0.01",
        ["wifi-off"] = "M2.5 9.5 a14 14 0 0 1 19 0 M6 13.2 a9 9 0 0 1 12 0 M9.3 16.7 a4 4 0 0 1 5.4 0 M12 20 v0.01 M4 3 l16 18",
        ["wired"] = "M9.5 3 h5 v5 h-5 z M3 16 h5 v5 h-5 z M16 16 h5 v5 h-5 z M12 8 v4 M5.5 16 v-4 h13 v4",
        ["battery"] = "M5 7 h11 a3 3 0 0 1 3 3 v4 a3 3 0 0 1 -3 3 h-11 a3 3 0 0 1 -3 -3 v-4 a3 3 0 0 1 3 -3 z M22 10.5 v3",
        ["controls"] = "M3 7 h10 M19 7 h2 M3 17 h2 M11 17 h10 M13.3 7 a2.7 2.7 0 1 0 5.4 0 a2.7 2.7 0 1 0 -5.4 0 M5.3 17 a2.7 2.7 0 1 0 5.4 0 a2.7 2.7 0 1 0 -5.4 0",
        ["bluetooth"] = "M7 7.5 l10 9 l-5 4.5 v-18 l5 4.5 l-10 9",
        ["moon"] = "M20 14.5 a8.5 8.5 0 1 1 -10.5 -10.5 a7 7 0 0 0 10.5 10.5 z",
        ["cup"] = "M4 9 h13 v5 a5 5 0 0 1 -5 5 h-3 a5 5 0 0 1 -5 -5 z M17 10.5 h1.5 a2.5 2.5 0 0 1 0 5 h-1.8 M8 3 v3 M13 3 v3",
        ["sun"] = "M8 12 a4 4 0 1 0 8 0 a4 4 0 1 0 -8 0 M12 2.5 v2 M12 19.5 v2 M2.5 12 h2 M19.5 12 h2 M5.3 5.3 l1.4 1.4 M17.3 17.3 l1.4 1.4 M5.3 18.7 l1.4 -1.4 M17.3 6.7 l1.4 -1.4",
        ["sound"] = "M4 9.5 v5 h3.5 l4.5 4 v-13 l-4.5 4 z M15.5 9 a4.5 4.5 0 0 1 0 6 M18.2 6.3 a8 8 0 0 1 0 11.4",
        ["mute"] = "M4 9.5 v5 h3.5 l4.5 4 v-13 l-4.5 4 z M16 9.5 l5 5 M21 9.5 l-5 5",
        ["cloud"] = "M7 18 a4.7 4.7 0 0 1 -0.5 -9.35 a6.3 6.3 0 0 1 12.1 1.2 a4.1 4.1 0 0 1 -0.1 8.15 z",
        ["cloud-sun"] = "M6.5 20 a4 4 0 0 1 -0.4 -7.96 a5.4 5.4 0 0 1 10.4 1 a3.5 3.5 0 0 1 0 6.96 z M11.7 6.2 a4 4 0 1 1 7.2 3.4 M14.8 1.5 v1 M21.5 8 h1 M20 2.8 l-0.7 0.7 M9.6 2.8 l0.7 0.7",
        ["cloud-moon"] = "M6.5 20 a4 4 0 0 1 -0.4 -7.96 a5.4 5.4 0 0 1 10.4 1 a3.5 3.5 0 0 1 0 6.96 z M12.5 5.2 a5 5 0 0 1 3.5 -3.2 a4.2 4.2 0 0 0 5.5 5.5 a5 5 0 0 1 -2.3 3.2",
        ["fog"] = Cloud + "M5 18 h14 M8 21.5 h8",
        ["drizzle"] = Cloud + "M8.5 18 l-0.5 1.5 M12.5 18 l-0.5 1.5 M16.5 18 l-0.5 1.5",
        ["rain"] = Cloud + "M8.5 17.8 l-1.3 3.7 M12.5 17.8 l-1.3 3.7 M16.5 17.8 l-1.3 3.7",
        ["sleet"] = Cloud + "M8.5 17.8 l-1.3 3.7 M12 19.6 v0.01 M16.5 17.8 l-1.3 3.7",
        ["snow"] = Cloud + "M8 18 v0.01 M12 18 v0.01 M16 18 v0.01 M10 21.3 v0.01 M14 21.3 v0.01",
        ["storm"] = Cloud + "M12.8 16.8 l-2.4 2.7 h3.2 l-2.4 2.7",
    };
    /// Drawn as a filled shape: the four panes that open the Start menu, and the bolt of a battery that charges.
    public const string Start = "M3.5 3.5 h7.8 v7.8 h-7.8 z M12.7 3.5 h7.8 v7.8 h-7.8 z M3.5 12.7 h7.8 v7.8 h-7.8 z M12.7 12.7 h7.8 v7.8 h-7.8 z";
}
