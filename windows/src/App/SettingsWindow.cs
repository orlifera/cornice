using System;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using Cornice.Core;
using Kit;

namespace Cornice;

static class SettingsWindow
{
    static Window? window;
    public static void Show()
    {
        if (window == null)
        {
            window = new Window { Title = "Cornice", Width = 480, Height = Math.Min(760, SystemParameters.WorkArea.Height - 40), MinWidth = 420, MinHeight = 360, WindowStartupLocation = WindowStartupLocation.CenterScreen, FontFamily = Ui.Font };
            using (var icon = typeof(SettingsWindow).Assembly.GetManifestResourceStream("app.ico")!) window.Icon = BitmapFrame.Create(icon, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
            window.Content = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = new Border { Padding = new Thickness(20, 16, 20, 20), Child = Content() } }; window.Closed += (_, _) => window = null;
        }
        window.Show(); if (window.WindowState == WindowState.Minimized) window.WindowState = WindowState.Normal; window.Activate(); Native.SetForegroundWindow(new System.Windows.Interop.WindowInteropHelper(window).Handle);
    }

    public static UIElement Content()
    {
        var store = Program.Store; var s = store.State; var all = Ui.Column(0);
        void Section(string? title, string? note, params UIElement[] rows)
        {
            if (title != null) { var t = Ui.Text(title, 14, bold: true); t.Margin = new Thickness(2, all.Children.Count == 0 ? 0 : 20, 0, 8); all.Children.Add(t); }
            var list = new StackPanel(); foreach (var r in rows) { if (list.Children.Count > 0) list.Children.Add(Ui.Divider()); list.Children.Add(new Border { Padding = new Thickness(14, 7, 14, 7), MinHeight = 44, Child = r }); }
            var box = new Border { CornerRadius = new CornerRadius(8), BorderThickness = new Thickness(1), Child = list, Margin = new Thickness(0, title == null ? 12 : 0, 0, 0) }; box.SetResourceReference(Border.BackgroundProperty, "CardBackgroundFillColorDefaultBrush"); box.SetResourceReference(Border.BorderBrushProperty, "CardStrokeColorDefaultBrush"); all.Children.Add(box);
            if (note != null) { var n = Ui.Text(note, 12, faint: true); n.Margin = new Thickness(2, 6, 2, 0); all.Children.Add(n); }
        }
        CheckBox Box(string name, bool on, Action<bool> set) { var c = new CheckBox { IsChecked = on, MinWidth = 0, Padding = new Thickness(0), VerticalAlignment = VerticalAlignment.Center }; AutomationProperties.SetName(c, name); c.Click += (_, _) => set(c.IsChecked == true); return c; }
        TextBox Field(string name, string text) { var t = new TextBox { Text = text, Width = 190 }; AutomationProperties.SetName(t, name); return t; }
        var ink = Look.Brush(Theme.Text);

        Section("General", null,
            Ui.Between(Ui.Text("Open when I sign in"), Box("Open when I sign in", Startup.On, v => Startup.On = v)),
            Ui.Between(Ui.Text("Theme"), Ui.Pick("Theme", new[] { "auto", Palette.Tavolozza }.Concat(Palette.Names).Select(n => (n, Palette.Title(n))).ToList(), s.Theme, v => store.Update(x => x with { Theme = v }))));
        Section("Pills", null, Widgets.All.Select(w => (UIElement)Ui.Between(Ui.Line(12, Draw.Icon(w.Icon, ink, 19), Ui.Text(w.Name)), Box(w.Name, !s.Hidden.Contains(w.Id), v => { store.Update(x => x.Show(w.Id, v)); if (v) Beat.Jobs.Run(Environment.TickCount64, everything: true); Bars.Refresh(); }))).ToArray());

        var org = Field("GitHub organisation", s.GithubOrg); var lat = Field("Latitude", Number(s.Place?.Lat)); var lon = Field("Longitude", Number(s.Place?.Lon)); var town = Field("Name", s.Place?.Name ?? ""); var said = Ui.Text("", 13, faint: true); said.VerticalAlignment = VerticalAlignment.Center;
        Section("GitHub", "Counts its open pull requests, using your GitHub CLI login.", Ui.Between(Ui.Text("Organisation"), org));
        Section("Weather location", "Leave empty to find it from your network address, with ipinfo.io.", Ui.Between(Ui.Text("Latitude"), lat), Ui.Between(Ui.Text("Longitude"), lon), Ui.Between(Ui.Text("Name"), town));
        void Save()
        {
            string o = org.Text.Trim(); bool nowhere = lat.Text.Trim().Length == 0 && lon.Text.Trim().Length == 0; var place = nowhere ? null : Place.Parse(lat.Text, lon.Text, town.Text);
            if (o.Length > 0 && !GitHub.Valid(o)) { said.Text = "That is not a GitHub organisation name."; return; }
            if (!nowhere && place == null) { said.Text = "That is not a place: 41.9 and 12.5, for example."; return; }
            store.Update(x => x with { GithubOrg = o, Place = place }); said.Text = "Saved.";
        }
        var end = Ui.Between(said, Ui.Button("Quit Cornice", Host.Quit), Ui.Button("Save", Save, main: true)); end.Margin = new Thickness(0, 20, 0, 0); all.Children.Add(end); return all;
    }
    static string Number(double? v) => v?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "";
}
