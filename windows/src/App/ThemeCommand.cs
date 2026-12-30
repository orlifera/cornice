using System;
using System.IO;
using System.Linq;
using Cornice.Core;
using Kit;

namespace Cornice;

/// `Cornice theme <name>|auto|tavolozza|list`: sets the wallpaper of that name, or keeps a palette that has none.
static class ThemeCommand
{
    public const string Message = "app.cornice.theme";
    public static int Run(string[] args)
    {
        if (Native.GetStdHandle(-11) == IntPtr.Zero && Native.AttachConsole(-1)) { Console.SetOut(new StreamWriter(Console.OpenStandardOutput()) { AutoFlush = true }); Console.WriteLine(); }
        var store = new Store<AppState>(Environment.GetEnvironmentVariable("CORNICE_DATA") is { Length: > 0 } d ? Path.GetFullPath(d) : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Cornice"));
        var name = args.FirstOrDefault() ?? "list";
        if (name is "list" or "-h" or "--help") { Console.WriteLine($"usage: Cornice theme <name>|auto|tavolozza\navailable: {string.Join(' ', Palette.Names)}\ncurrent setting: {store.State.Theme}"); return 0; }
        if (name != "auto" && name != Palette.Tavolozza && Palette.Named(name) == null) { Console.WriteLine($"unknown theme '{name}' (see: Cornice theme list)"); return 1; }
        var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures), "Wallpapers");
        var picture = Palette.Named(name) == null ? null : new[] { "jpg", "jpeg", "png" }.Select(e => Path.Combine(folder, $"{name}.{e}")).FirstOrDefault(File.Exists);
        try { if (picture != null) { Wallpaper.Set(picture); Console.WriteLine($"wallpaper -> {picture}"); } } catch (Exception e) { Console.WriteLine($"Windows did not take the wallpaper: {e.Message}"); return 1; }
        string? problem = null; store.Problem = m => problem = m; store.Update(s => s with { Theme = picture != null ? "auto" : name }); if (problem != null) { Console.WriteLine($"could not save: {problem}"); return 1; }
        Messages.Post(Message); Console.WriteLine($"theme -> {(picture != null ? name : ThemeService.Current(name, Wallpaper.Path).Name)}"); return 0;
    }
}
