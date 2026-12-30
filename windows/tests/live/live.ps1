. "$PSScriptRoot/kit.ps1"
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win2 {
  [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; public override string ToString() { return Left + "," + Top + " to " + Right + "," + Bottom; } }
  [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint b, ref Rect r, uint f);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SystemParametersInfo(uint a, uint b, string s, uint f);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out Rect r, int n);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int r, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern uint RegisterWindowMessage(string s);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  public static Rect Work() { var r = new Rect(); SystemParametersInfo(0x30, 0, ref r, 0); return r; }
  public static void Wallpaper(string file) { SystemParametersInfo(0x14, 0, file, 3); }
  /// The edges that are seen, without the shadow.
  public static Rect Edges(IntPtr h) { Rect r; DwmGetWindowAttribute(h, 9, out r, 16); return r; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string s);
  public static bool Cloaked(IntPtr h) { int c; DwmGetWindowAttribute(h, 14, out c, 4); return c != 0; }
  public static void Post(string name) { PostMessage((IntPtr)0xffff, RegisterWindowMessage(name), IntPtr.Zero, IntPtr.Zero); }
}
'@
$A = [System.Windows.Automation.AutomationElement]; $wide = [System.Windows.Forms.SystemInformation]::VirtualScreen.Width; $high = [System.Windows.Forms.SystemInformation]::VirtualScreen.Height

# What another program can see of the bar
function BarOf($p) { [Win]::Of($p.Id) | Where-Object { [Win]::Title($_) -eq 'Cornice bar' } | Select-Object -First 1 }
function CardOf($p) { [Win]::Of($p.Id) | Where-Object { [Win]::Title($_) -like 'Cornice ?*' -and [Win]::Title($_) -ne 'Cornice bar' } | Select-Object -First 1 }
function Part($window, $id) { if (-not $window) { return $null }; $A::FromHandle($window).FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition $A::AutomationIdProperty, $id)) }
function Says($p, $id) { $e = Part (BarOf $p) $id; if ($e) { $e.Current.Name } }
function Middle($e) { if (-not $e) { return 500, 600 }; $r = $e.Current.BoundingRectangle; [int]($r.X + $r.Width / 2); [int]($r.Y + $r.Height / 2) }
function ClickPart($window, $id) { $x, $y = Middle (Part $window $id); [Win]::Click($x, $y) }
function Colour($picture, $x, $y) { $c = $picture.GetPixel($x, $y); '{0:x2}{1:x2}{2:x2}' -f $c.R, $c.G, $c.B }
function Near($a, $b, $by = 4) { if (-not $a) { return $false }; foreach ($i in 0, 2, 4) { if ([math]::Abs([Convert]::ToInt32($a.Substring($i, 2), 16) - [Convert]::ToInt32($b.Substring($i, 2), 16)) -gt $by) { return $false } }; return $true }
# The colour of the active desktop, next to its number: always the exact highlight of the theme.
function Highlight($p, $number = 1) { $e = Part (BarOf $p) "desktop-$number"; if (-not $e) { return $null }; $r = $e.Current.BoundingRectangle; $s = Picture 'now'; $c = Colour $s ([int]($r.X + 5)) ([int]($r.Y + $r.Height / 2)); $s.Dispose(); $c }
function Active($p) { foreach ($n in 1..6) { if ((Says $p "desktop-$n") -like '*the one you are on*') { return $n } }; 0 }
function Count($p) { $n = 0; foreach ($k in 1..6) { if (Says $p "desktop-$k") { $n++ } }; $n }
function Aside { [Win]::SetCursorPos(500, 600) | Out-Null }

foreach ($look in 'light', 'dark') {
  Snapshot "bar-$look" '{"theme":"great-wave","githubOrg":"example"}' @{ CORNICE_LOOK = $look }
  Snapshot "settings-$look" '{"theme":"great-wave","githubOrg":"example","place":{"lat":35,"lon":135.8,"name":"Kyoto"}}' @{ CORNICE_LOOK = $look; CORNICE_SCREEN = 'settings' }
  foreach ($s in 'weather', 'network', 'battery', 'controls') { Snapshot "card-$s-$look" '{"theme":"red-fuji"}' @{ CORNICE_LOOK = $look; CORNICE_SCREEN = $s } }
}
Snapshot 'bar-narrow' '{"theme":"tago-bay","githubOrg":"example"}' @{ CORNICE_LOOK = 'dark'; CORNICE_WIDTH = '900' }
Snapshot 'bar-fewer' '{"theme":"horatii","hidden":["stats","date","weather","title"]}' @{ CORNICE_LOOK = 'dark' }

# A wallpaper with the name of a theme: sky, hills and a sun.
$file = "$Out/my-great-wave.png"; $b = New-Object System.Drawing.Bitmap $wide, $high; $g = [System.Drawing.Graphics]::FromImage($b); $all = New-Object System.Drawing.Rectangle 0, 0, $wide, $high
$g.FillRectangle((New-Object System.Drawing.Drawing2D.LinearGradientBrush $all, ([System.Drawing.Color]::FromArgb(236, 214, 178)), ([System.Drawing.Color]::FromArgb(60, 98, 140)), 60), $all)
$g.FillEllipse([System.Drawing.Brushes]::Coral, 620, -60, 200, 200); $g.FillEllipse([System.Drawing.Brushes]::SteelBlue, -200, 420, 900, 700); $g.FillEllipse([System.Drawing.Brushes]::MidnightBlue, 400, 560, 900, 700); $g.Dispose(); $b.Save($file); $b.Dispose()
[Win2]::Wallpaper($file); Start-Sleep 2
$free = [Win2]::Work(); "work area at first: $free"

# Stands in for the GitHub tool, and answers only the question it should get.
[IO.File]::WriteAllText("$Out/gh.cs", 'class P { static int Main(string[] a) { if (string.Join(" ", a) != "api search/issues?q=org:example+is:pr+is:open&per_page=1 --jq .total_count") return 1; System.Console.WriteLine(4); return 0; } }')
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/out:$((Resolve-Path $Out).Path)\gh.exe" "$((Resolve-Path $Out).Path)\gh.cs"
$app = StartApp 'bar' '{"githubOrg":"example","place":{"lat":35,"lon":135.8,"name":"Kyoto"}}' @{ CORNICE_GH = "$Out/gh.exe" }
Check 'the bar opens' (Until 20 { BarOf $app }); Start-Sleep 5; Aside
$bar = BarOf $app; $r = New-Object Win+Rect; [Win]::GetWindowRect($bar, [ref]$r) | Out-Null
Check 'it lies along the top of the screen' ($r.Left -eq 0 -and $r.Top -eq 0 -and $r.Right -eq $wide -and $r.Bottom -eq 40) "$($r.Left),$($r.Top) to $($r.Right),$($r.Bottom)"
$w = [Win2]::Work(); Check 'its space is kept free, and only that' ($w.Top -eq 40 -and $w.Bottom -eq $free.Bottom -and $w.Left -eq $free.Left -and $w.Right -eq $free.Right) "$w"
Check 'the taskbar is still there' ([bool]([Win]::Of(0) | Where-Object { [Win]::Class($_) -eq 'Shell_TrayWnd' }))
Picture 'bar-on-desktop' | Out-Null
foreach ($id in 'desktops', 'stats', 'time', 'network', 'controls', 'github') { "        $id = $(Says $app $id)" }
Check 'no battery here, so no battery pill' (-not (Says $app 'battery'))
Check 'the colours follow the name of the wallpaper' (Near (Highlight $app) 'f2ecdc') (Highlight $app)
Check 'open pull requests, from the GitHub tool' ((Says $app 'github') -eq 'Open pull requests: 4') (Says $app 'github')
$fragment = Get-Content "$($app.Data)/Terminal/cornice.json" -Raw | ConvertFrom-Json; Check 'the scheme for Windows Terminal' ($fragment.schemes[0].background -eq '#151f40')

# The clock. On the Mac it once froze.
function Shown { (Says $app 'time') -replace '^Time: ' }
function Right { $t = Get-Date; $f = if ((Get-Culture).DateTimeFormat.ShortTimePattern -cmatch 'H') { 'HH:mm' } else { 'h:mm tt' }; $t.ToString($f, [cultureinfo]::InvariantCulture) }
Check 'the clock is right' ((Shown) -eq (Right)) "$(Shown), not $(Right)"
Check 'and the date' ((Says $app 'date') -eq "Date: $((Get-Date).ToString('dd MMM ddd', [cultureinfo]::InvariantCulture))") (Says $app 'date')
while ((Get-Date).Second -gt 45) { Start-Sleep -Milliseconds 500 }
$cpu = @{}; $before = Shown; $old = Picture 'clock-before'; $minute = (Get-Date).Minute
while ((Get-Date).Minute -eq $minute) { $cpu["$(Says $app 'stats')"] = 1; Start-Sleep -Milliseconds 900 }; Start-Sleep 2
Check 'the clock changes with the minute' ((Shown) -ne $before -and (Shown) -eq (Right)) "$before, then $(Shown), at $(Right)"
$new = Picture 'clock-after'; $t = (Part $bar 'time').Current.BoundingRectangle; $moved = 0; foreach ($x in [int]($t.X + 30)..[int]($t.X + $t.Width - 8)) { foreach ($y in 12..28) { if ((Colour $old $x $y) -ne (Colour $new $x $y)) { $moved++ } } }
Check 'and so do its pixels' ($moved -gt 5 -and $moved -lt 900) $moved
Check 'the readings change by themselves' ($cpu.Count -gt 2) "$($cpu.Keys -join '; ')"
$zone = (Get-TimeZone).Id; Set-TimeZone -Id 'Tokyo Standard Time'; [TimeZoneInfo]::ClearCachedData(); Check 'the clock follows another time zone' (Until 6 { (Shown) -eq (Right) }) "$(Shown), not $(Right)"; "        in Tokyo: $(Shown)"
Set-TimeZone -Id $zone; [TimeZoneInfo]::ClearCachedData(); Until 6 { (Shown) -eq (Right) } | Out-Null
Set-Date (Get-Date).AddMinutes(3) | Out-Null; Check 'the clock follows a new time' (Until 5 { (Shown) -eq (Right) }) "$(Shown), not $(Right)"; Set-Date (Get-Date).AddMinutes(-3) | Out-Null; Check 'and back' (Until 5 { (Shown) -eq (Right) }) "$(Shown), not $(Right)"

function Cpu { if ((Says $app 'stats') -match 'processor (\d+)%') { [int]$Matches[1] } else { -1 } }
$busy = 1..([Environment]::ProcessorCount) | ForEach-Object { Start-Process pwsh -ArgumentList '-NoProfile', '-Command', '$e = (Get-Date).AddSeconds(14); while ((Get-Date) -lt $e) { }' -WindowStyle Hidden -PassThru }
Check 'a busy processor shows' (Until 13 { (Cpu) -ge 85 -and (Cpu) -le 100 }) (Cpu); Picture 'busy' | Out-Null; $busy | ForEach-Object { StopApp $_ }
Check 'and calms down' (Until 25 { (Cpu) -ge 0 -and (Cpu) -lt 60 }) (Cpu)
$os = Get-CimInstance Win32_OperatingSystem; $used = ($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB; $shows = if ((Says $app 'stats') -match 'memory ([\d.]+)G') { [double]$Matches[1] } else { -1 }
Check 'the memory is the one Windows reports' ([math]::Abs($shows - $used) -lt 0.5) "$shows and $used"
$address = @((Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' }).IPAddress); "        addresses: $address"

# Windows
$n = OpenNotepad 100 100 500 300; Front $n; Check 'the title of the window in use' (Until 5 { (Says $app 'title') -eq "Window title: $([Win]::Title($n))" }) (Says $app 'title')
[Win]::ShowWindow($n, 3) | Out-Null; Start-Sleep 1; $e = [Win2]::Edges($n); Picture 'maximised' | Out-Null
Check 'a maximised window starts right below the bar' ($e.Top -eq 40 -and $e.Bottom -le $free.Bottom -and $e.Bottom -gt 400) "$e"
[Win]::Click(500, 300); [System.Windows.Forms.SendKeys]::SendWait('hello'); Check 'and its title, when that changes' (Until 5 { (Says $app 'title') -eq 'Window title: *Untitled - Notepad' }) (Says $app 'title')
[System.Windows.Forms.SendKeys]::SendWait('^a{DEL}'); [Win]::ShowWindow($n, 9) | Out-Null
$long = "$Out/A very long name for a page of notes about the frieze, the column and the scaffold.txt"; [IO.File]::WriteAllText($long, 'x'); $seen = [Win]::Of(0); Start-Process notepad.exe "`"$long`""
$script:m = $null; Until 15 { $script:m = [Win]::Of(0) | Where-Object { $_ -notin $seen -and [Win]::Class($_) -eq 'Notepad' } | Select-Object -First 1; $script:m } | Out-Null; $m = $script:m; [Win]::MoveWindow($m, 300, 250, 500, 300, $true) | Out-Null; Front $m
Check 'the title follows to another window' (Until 5 { (Says $app 'title') -like 'Window title: A very long name*Notepad' }) (Says $app 'title'); Picture 'long-title' | Out-Null
$long = (Part $bar 'title').Current.BoundingRectangle.Width
Front $n; Check 'and back again' (Until 5 { (Says $app 'title') -like '*Untitled - Notepad' }) (Says $app 'title')
Start-Sleep 1; $short = (Part $bar 'title').Current.BoundingRectangle.Width; foreach ($k in 1..6) { Front $m; Front $n }; Start-Sleep 2; $now = (Part $bar 'title').Current.BoundingRectangle.Width
Check 'the pill fits its title, also after quick changes' ($short -gt 100 -and $short -lt $long -and $now -eq $short) "$long, $short, $now"
# Short titles, one under the other in a picture: none may end in dots.
$wides = @{}; $cut = @(); $sheet = New-Object System.Drawing.Bitmap 500, 240; $g = [System.Drawing.Graphics]::FromImage($sheet); $i = 0
foreach ($s in 'Default', 'Default ', "Default`t", 'Hi', 'Mail - Inbox', 'Fjord, Tail & Wave') { [Win2]::SetWindowText($n, $s) | Out-Null; Start-Sleep 3; $wides[$s] = (Part $bar 'title').Current.BoundingRectangle.Width; $s2 = Picture 'now'
  $right = [int](Part $bar 'title').Current.BoundingRectangle.Right - 11; $ink = 0; foreach ($x in ($right - 9)..($right - 1)) { foreach ($y in 16..21) { if ($s2.GetPixel($x, $y).GetBrightness() -lt 0.45) { $ink++ } } }; if ($ink -lt 3 -or $ink -gt 45) { $cut += "$s ($ink)" } # dots are lower than letters
  $g.DrawImage($s2, (New-Object System.Drawing.Rectangle 0, ($i * 40), 500, 40), (New-Object System.Drawing.Rectangle 0, 0, 500, 40), 'Pixel'); $s2.Dispose(); $i++; "        '$s' is $($wides[$s]) wide, says '$(Says $app 'title')'" }
$g.Dispose(); $sheet.Save("$Out/short-titles.png"); $sheet.Dispose(); [Win2]::SetWindowText($n, 'Untitled - Notepad') | Out-Null; Start-Sleep 3
Check 'titles that fit are whole' ($cut.Count -eq 0) "cut: $($cut -join ', ')"
Check 'spaces after a title take no room' ($wides['Default '] -eq $wides['Default'] -and $wides['Default'] -gt $wides['Hi'])
$x, $y = Middle (Part $bar 'time'); [Win]::Click($x, $y); Start-Sleep 1; Check 'a click on the bar leaves the window in front' ([Win]::GetForegroundWindow() -eq $n); Aside

# Virtual desktops
Check 'one desktop, with Notepad on it' ((Count $app) -eq 1 -and (Says $app 'desktop-1') -like 'Desktop 1, the one you are on: *Notepad*') (Says $app 'desktop-1')
[Win]::Keys(0x11, 0x5B, 0x44); Check 'Win+Ctrl+D: a second one, and it is the active one' (Until 8 { (Count $app) -eq 2 -and (Active $app) -eq 2 }) "$(Count $app), $(Active $app)"
Start-Sleep 2; Picture 'second-desktop' | Out-Null; $on = Highlight $app 2
Check 'the bar is there too' ((BarOf $app) -and -not [Win2]::Cloaked($bar) -and (Near $on 'f2ecdc')) $on
Check 'Notepad stayed on the first' ([Win2]::Cloaked($n) -and (Says $app 'desktop-1') -like 'Desktop 1: *Notepad*' -and (Says $app 'desktop-2') -notlike '*Notepad*') "$(Says $app 'desktop-1') / $(Says $app 'desktop-2')"
Check 'no title on an empty desktop' (Until 5 { -not (Says $app 'title') }) (Says $app 'title')
[Win]::Keys(0x11, 0x5B, 0x44); Check 'a third' (Until 8 { (Count $app) -eq 3 -and (Active $app) -eq 3 }) "$(Count $app), $(Active $app)"; Start-Sleep 1
ClickPart $bar 'desktop-1'; Check 'a click on 1 goes two desktops back' (Until 8 { (Active $app) -eq 1 -and -not [Win2]::Cloaked($n) }) (Active $app); Aside
[Win]::Keys(0x11, 0x5B, 0x27); Check 'Ctrl+Win+Right shows in the bar' (Until 8 { (Active $app) -eq 2 }) (Active $app); Start-Sleep 1
ClickPart $bar 'desktop-3'; Check 'a click on 3 goes to the right' (Until 8 { (Active $app) -eq 3 }) (Active $app); Aside; Start-Sleep 1
foreach ($k in 1, 2) { [Win]::Keys(0x11, 0x5B, 0x73); Start-Sleep 2 }; Check 'closed desktops leave the bar' (Until 8 { (Count $app) -eq 1 -and (Active $app) -eq 1 }) "$(Count $app), $(Active $app)"
[Win]::ShowWindow($m, 6) | Out-Null
ClickPart $bar 'start'; Start-Sleep 2; Picture 'start-menu' | Out-Null; Check 'the four panes open Start' ([Win]::Class([Win]::GetForegroundWindow()) -eq 'Windows.UI.Core.CoreWindow') ([Win]::Class([Win]::GetForegroundWindow())); [Win]::Keys(0x1B); Start-Sleep 1; Aside

# Full screen
[IO.File]::WriteAllText("$Out/full.ps1", 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.Text = "Film"; $f.FormBorderStyle = "None"; $f.BackColor = "Black"; $f.StartPosition = "Manual"; $f.Bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $t = New-Object System.Windows.Forms.Timer; $t.Interval = 9000; $t.Add_Tick({ $f.Close() }); $t.Start(); $f.Add_Shown({ $f.Activate() }); [System.Windows.Forms.Application]::Run($f)')
$film = Start-Process pwsh -ArgumentList '-NoProfile', '-File', "`"$Out/full.ps1`"" -WindowStyle Hidden -PassThru
Check 'the bar leaves for a full screen program' (Until 12 { -not [Win]::IsWindowVisible($bar) }); Start-Sleep 1; $p = Picture 'full-screen'; Check 'nothing of it is left' ((Brightness $p 60 18) -lt 3) (Brightness $p 60 18)
$film.WaitForExit(20000) | Out-Null; Check 'and comes back after it' (Until 6 { [Win]::IsWindowVisible($bar) }); $w = [Win2]::Work(); Check 'with its space' ($w.Top -eq 40) "$w"

# Cards
Front $n; ClickPart $bar 'network'; Start-Sleep 2; $card = CardOf $app; Check 'a click opens a card, and it stays' ($card -and [Win]::Title($card) -eq 'Cornice Network'); Picture 'card-network-live' | Out-Null
if ($card) {
  [Win]::GetWindowRect($card, [ref]$r) | Out-Null; Check 'under its pill and on the screen' ($r.Top -ge 40 -and $r.Top -lt 60 -and $r.Right -le $wide -and $r.Bottom - $r.Top -gt 90) "$($r.Left),$($r.Top) to $($r.Right),$($r.Bottom)"
  $texts = $A::FromHandle($card).FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name }; Check 'with an address of this machine' ([bool]($texts | Where-Object { $_ -in $address })) "$texts"
}
[Win]::Keys(0x1B); Check 'Escape closes it' (Until 3 { -not (CardOf $app) })
ClickPart $bar 'network'; Start-Sleep 1; ClickPart $bar 'network'; Start-Sleep 1; Check 'a second click closes it' (-not (CardOf $app))
ClickPart $bar 'network'; Start-Sleep 1; $open = [bool](CardOf $app); Aside; Check 'leaving with the pointer closes it' ($open -and (Until 3 { -not (CardOf $app) })) $open
ClickPart $bar 'controls'; Start-Sleep 2; $card = CardOf $app; Picture 'card-controls-live' | Out-Null
$key = 'HKCU:/Software/Microsoft/Windows/CurrentVersion/Themes/Personalize'; $was = (Get-ItemProperty $key).AppsUseLightTheme; if ($null -eq $was) { $was = 1 }; $next = [int]($was -eq 0)
"        volume here: $([bool](Part $card 'volume')), brightness: $([bool](Part $card 'brightness')), Wi-Fi: $([bool](Part $card 'wifi')), Bluetooth: $([bool](Part $card 'bluetooth'))"
ClickPart $card 'caffeine'; Start-Sleep 1; $q = powercfg /requests | Out-String; Check 'caffeine keeps the PC awake' ($q -match 'Cornice\.exe') $q
ClickPart $card 'caffeine'; Start-Sleep 1; Check 'and lets it sleep again' ((powercfg /requests | Out-String) -notmatch 'Cornice\.exe')
ClickPart $card 'dark'; Start-Sleep 3; $k = Get-ItemProperty $key; Check 'dark mode switches Windows' ($k.AppsUseLightTheme -eq $next -and $k.SystemUsesLightTheme -eq $next); $p1 = Picture 'card-controls-other-look'
ClickPart $card 'dark'; Start-Sleep 3; $p2 = Picture 'card-controls-back'; $t = (Part $bar 'time').Current.BoundingRectangle; $x = [int]($t.X + $t.Width - 9); $one = Brightness $p1 $x 18; $two = Brightness $p2 $x 18
Check 'and the pills with it' ([math]::Abs($one - $two) -gt 60 -and [math]::Min($one, $two) -gt 8 -and [math]::Max($one, $two) -lt 252) "$one, $two"; Aside; Until 3 { -not (CardOf $app) } | Out-Null

# The weather, if this machine can reach it.
$real = try { (Invoke-RestMethod 'https://api.open-meteo.com/v1/forecast?latitude=35&longitude=135.8&current=wind_speed_10m' -TimeoutSec 10).current.wind_speed_10m } catch { $null }
if ($null -ne $real) {
  $found = Until 45 { Says $app 'weather' }; $shows = if ((Says $app 'weather') -match '(\d+) km/h') { [int]$Matches[1] } else { -99 }; Check 'the wind is the one in the forecast' ($found -and [math]::Abs($shows - $real) -le 4) "$shows, not $real"
  if ($found) { ClickPart $bar 'weather'; Start-Sleep 2; Picture 'card-weather-live' | Out-Null; Aside; Until 3 { -not (CardOf $app) } | Out-Null }
} else { '        the forecast could not be reached: weather not tested' }

# The theme command, and the menu
$env:CORNICE_DATA = $app.Data; $t = Start-Process $Exe 'theme', 'red-fuji' -Wait -PassThru -RedirectStandardOutput "$Out/theme.txt"; Remove-Item env:CORNICE_DATA
Check 'the theme command reaches the bar' ($t.ExitCode -eq 0 -and (Get-Content "$Out/theme.txt" -Raw) -match 'theme -> red-fuji' -and (Until 4 { Near (Highlight $app) 'b0432e' })) "$(Get-Content "$Out/theme.txt") $(Highlight $app)"
function RightClick($id) { $x, $y = Middle (Part $bar $id); [Win]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 100; [Win]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero); [Win]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 1 }
Front $n; $none = @([Win]::Of($app.Id)).Count; RightClick 'time'; Picture 'menu' | Out-Null; $menu = @([Win]::Of($app.Id)).Count; [Win]::Click(300, 250); Start-Sleep 1; $after = @([Win]::Of($app.Id)).Count; Check 'the menu opens, and a click elsewhere closes it' ($menu -gt $none -and $after -eq $none) "$none, $menu, $after"
RightClick 'time'; [Win]::Keys(0x26); Start-Sleep -Milliseconds 400; Picture 'menu-quit' | Out-Null; [Win]::Keys(0x0D); Check 'Quit in the menu ends it' ($app.WaitForExit(8000))
Check 'the space is given back' (Until 5 { [Win2]::Work().Top -eq $free.Top }) "$([Win2]::Work())"
[Win]::ShowWindow($n, 3) | Out-Null; Start-Sleep 1; Check 'and a maximised window uses it' ([Win2]::Edges($n).Top -eq $free.Top) "$([Win2]::Edges($n))"; [Win]::ShowWindow($n, 9) | Out-Null

# Tavolozza's file, as it writes it
Copy-Item "$PSScriptRoot/../Core.Tests/palette.json" "$Out/palette.json"; $app = StartApp 'tavolozza' '{"theme":"tavolozza"}' @{ CORNICE_TAVOLOZZA = "$Out/palette.json" }; Until 20 { BarOf $app } | Out-Null; Start-Sleep 4; Aside
Check 'takes the colours of Tavolozza' (Near (Highlight $app) 'caac7f') (Highlight $app); Picture 'tavolozza' | Out-Null
$text = (Get-Content "$Out/palette.json" -Raw).Replace('#caac7f', '#c05a8a'); [IO.File]::WriteAllText("$Out/palette.new", $text); Move-Item -Force "$Out/palette.new" "$Out/palette.json"; [Win2]::Post('app.tavolozza.palette'); Start-Sleep 2
Check 'and new ones as soon as it says so' (Near (Highlight $app) 'c05a8a') (Highlight $app)
StopApp $app; Start-Sleep 2; "work area after the app was killed: $([Win2]::Work())"

$app = StartApp 'after-a-crash' '{}'; Until 20 { BarOf $app } | Out-Null; Start-Sleep 3; $w = [Win2]::Work(); Check 'after a crash there is still one strip, not two' ($w.Top -eq 40) "$w"
$bar = BarOf $app; [Win]::GetWindowRect($bar, [ref]$r) | Out-Null; Check 'at the very top' ($r.Top -eq 0) $r.Top
RightClick 'time'; [Win]::Keys(0x26); Start-Sleep -Milliseconds 400; [Win]::Keys(0x0D); $app.WaitForExit(8000) | Out-Null; Check 'and quitting gives it back' (Until 5 { [Win2]::Work().Top -eq $free.Top }) "$([Win2]::Work())"
foreach ($h in $n, $m) { [Win]::ShowWindow($h, 6) | Out-Null }
LikeAPerson
[Win]::Of(0) | Where-Object { [Win]::Class($_) -like 'CASCADIA*' } | ForEach-Object { $s = [Win]::Title($_); "        title of Terminal: '$s' = $(($s.ToCharArray() | ForEach-Object { [int]$_ }) -join ' ')" }
Finish
