# Watches the start: when does the window appear, and is it blank at first?
# Puts a green area behind the window and reads two single pixels from the screen: green = not there yet. Nothing is saved.
param([string[]]$Arguments = @(), [string]$Build = 'Profile', [int]$Runs = 5, [int]$Watch = 1500)
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing @'
using System; using System.Windows.Forms; using System.Collections.Generic; using System.Diagnostics; using System.Runtime.InteropServices; using System.Threading;
public static class Watcher {
  [StructLayout(LayoutKind.Sequential)] public struct Rect { public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Rect r);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern IntPtr FindWindow(string c, string t);
  [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
  [DllImport("gdi32.dll")] static extern uint GetPixel(IntPtr dc, int x, int y);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int size);
  static string Name(uint c) { int r = (int)(c & 255), g = (int)(c >> 8 & 255), b = (int)(c >> 16 & 255); return r < 20 && g > 200 && b < 20 ? "green" : r > 235 && g > 235 && b > 235 ? "WHITE" : r + g + b < 6 ? "black" : r == 12 && g == 21 && b == 38 ? "EMPTY" : b > r ? "drawn" : "other"; }
  public static string Run(string exe, string args, int watch) {
    SetProcessDpiAwarenessContext((IntPtr)(-4));
    var back = new Form { FormBorderStyle = FormBorderStyle.None, StartPosition = FormStartPosition.Manual, BackColor = System.Drawing.Color.FromArgb(0, 255, 0), ShowInTaskbar = false, TopMost = true };
    back.Bounds = new System.Drawing.Rectangle(0, 0, 1910, 1010); back.Show(); back.Activate(); Application.DoEvents(); Thread.Sleep(150); back.TopMost = false; Application.DoEvents();
    var clock = Stopwatch.StartNew(); var p = Process.Start(new ProcessStartInfo(exe, args) { UseShellExecute = false });
    var log = new List<string>(); string last = ""; IntPtr h = IntPtr.Zero, dc = GetDC(IntPtr.Zero); long shown = -1; int n = 0;
    try {
      while (clock.ElapsedMilliseconds < 12000 && (shown < 0 || clock.ElapsedMilliseconds - shown < watch)) {
        if (h == IntPtr.Zero) { h = FindWindow("FLUTTER_RUNNER_WIN32_WINDOW", "design_probe"); if (h == IntPtr.Zero) { Thread.Sleep(2); continue; } log.Add(clock.ElapsedMilliseconds + " ms created"); }
        Application.DoEvents(); int hidden; DwmGetWindowAttribute(h, 14, out hidden, 4);
        if (hidden != 0 || !IsWindowVisible(h)) { if (last == "") { last = "before"; log.Add("before: " + Name(GetPixel(dc, 900, 700))); } Thread.Sleep(2); continue; }
        if (shown < 0) shown = clock.ElapsedMilliseconds;
        Rect r; GetWindowRect(h, out r); int w = r.R - r.L, t = r.B - r.T;
        string s = Name(GetPixel(dc, r.L + w * 45 / 100, r.T + t * 7 / 10)) + "/" + Name(GetPixel(dc, r.L + w / 4, r.T + t * 8 / 10)) + (GetForegroundWindow() == h ? "" : " (not in front)");
        n++; if (s != last) { log.Add(clock.ElapsedMilliseconds + " ms " + s); last = s; }
      }
    } finally { back.Close(); if (!p.HasExited) { p.Kill(); p.WaitForExit(); } }
    return string.Join(" -> ", log.ToArray()) + "   [" + n + " looks]";
  }
}
'@
$exe = (Resolve-Path (Join-Path $PSScriptRoot "..\build\windows\x64\runner\$Build\design_probe.exe")).Path
for ($n = 1; $n -le $Runs; $n++) { "run ${n}: " + [Watcher]::Run($exe, ($Arguments -join ' '), $Watch) }
