using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;
using Cornice.Core;
using Kit;

namespace Cornice;

/// The weather, and the open pull requests.
static class Online
{
    public static Weather? Weather; public static Place? Place; public static int? Requests;
    static Place? found; static CancellationTokenSource? work; static (Place? Place, string Org) last;
    static readonly HttpClient web = new() { Timeout = TimeSpan.FromSeconds(10) };

    public static void Start()
    {
        last = (Program.Store.State.Place, Program.Store.State.GithubOrg); Net.Changed += () => ReadWeather(true); // another network can mean another place
        Program.Store.Changed += () =>
        {
            var s = Program.Store.State; var before = last; last = (s.Place, s.GithubOrg);
            if (s.Place != before.Place) ReadWeather(false); if (s.GithubOrg != before.Org) { Requests = null; ReadRequests(); }
        };
    }
    static bool Shown(string id) => !Program.Store.State.Hidden.Contains(id);

    public static async void ReadWeather(bool moved)
    {
        if (Sample.On || !Shown("weather")) return; // a hidden pill asks nobody anything
        work?.Cancel(); var mine = work = new(); var stop = mine.Token;
        foreach (int wait in new[] { 2, 30, 120, 0 }) // tries again soon after a failure, for example while the network comes back
        {
            try { if (moved || wait > 2) await Task.Delay(2000, stop); await Load(moved, stop); return; }
            catch (OperationCanceledException) when (stop.IsCancellationRequested) { return; }
            catch (Exception e) when (e is HttpRequestException or FormatException or OperationCanceledException) { Host.Log($"no weather: {e.Message}"); }
            try { await Task.Delay(wait * 1000, stop); } catch (OperationCanceledException) { return; }
        }
    }
    static async Task Load(bool moved, CancellationToken stop)
    {
        var at = Program.Store.State.Place ?? (moved ? null : found);
        if (at == null) found = at = Core.Weather.PlaceOf(await web.GetStringAsync("https://ipinfo.io/json", stop)) ?? throw new FormatException("no place for this network");
        var w = Core.Weather.Parse(await web.GetStringAsync(Core.Weather.Url(at), stop)); stop.ThrowIfCancellationRequested();
        Weather = w; Place = at; Bars.Refresh();
    }

    /// The GitHub command-line tool holds the login, so no token passes through here. Always by its full path, never one from the current folder.
    static string? Tool() => (Host.CustomData != null ? Host.Env("GH") : null) ?? (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';').Where(Path.IsPathFullyQualified).Append(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "GitHub CLI")).Select(d => Path.Combine(d, "gh.exe")).FirstOrDefault(File.Exists);
    public static async void ReadRequests()
    {
        var org = Program.Store.State.GithubOrg; if (Sample.On || !GitHub.Valid(org) || !Shown("github") || Tool() is not { } gh) return;
        try
        {
            var info = new ProcessStartInfo(gh) { CreateNoWindow = true, UseShellExecute = false, RedirectStandardOutput = true, RedirectStandardError = true }; foreach (var a in new[] { "api", GitHub.Query(org), "--jq", ".total_count" }) info.ArgumentList.Add(a);
            using var p = Process.Start(info)!; using var limit = new CancellationTokenSource(30_000);
            try { var problem = p.StandardError.ReadToEndAsync(limit.Token); var text = await p.StandardOutput.ReadToEndAsync(limit.Token); await problem; await p.WaitForExitAsync(limit.Token);
                if (p.ExitCode == 0 && org == Program.Store.State.GithubOrg && int.TryParse(text.Trim(), out var n)) { Requests = n; Bars.Refresh(); } else if (p.ExitCode != 0) Host.Log($"no pull requests: gh ended with {p.ExitCode}"); } // offline: keep the last number
            catch (OperationCanceledException) { p.Kill(); }
        }
        catch (Exception e) { Host.Log($"no pull requests: {e.Message}"); }
    }
}
