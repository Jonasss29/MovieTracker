# Starts the built probe, takes a picture of its window only (not of the screen) and closes it again.
# powershell -File tool/window.ps1 -Out picture.png -Arguments '--size=1498x756','--design=violett' [-Keys '{TAB}{DOWN}']
param([string]$Out, [string[]]$Arguments = @(), [string]$Build = 'Profile', [int]$Wait = 2500)
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct Rect { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out Rect r, int size);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Rect r);
}
'@
[void][Win]::SetProcessDpiAwarenessContext([IntPtr](-4))
$exe = Join-Path $PSScriptRoot "..\build\windows\x64\runner\$Build\design_probe.exe"
$p = if ($Arguments.Count) { Start-Process $exe -ArgumentList $Arguments -PassThru } else { Start-Process $exe -PassThru }
try {
  Start-Sleep -Milliseconds $Wait
  $p.Refresh()
  $h = $p.MainWindowHandle
  $r = New-Object Win+Rect; $v = New-Object Win+Rect
  [void][Win]::GetWindowRect($h, [ref]$r)
  [void][Win]::DwmGetWindowAttribute($h, 9, [ref]$v, 16) # visible frame without the shadow
  $whole = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
  $g = [Drawing.Graphics]::FromImage($whole); $dc = $g.GetHdc()
  $ok = [Win]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
  $cut = New-Object Drawing.Rectangle ($v.L - $r.L), ($v.T - $r.T), ($v.R - $v.L), ($v.B - $v.T)
  $whole.Clone($cut, $whole.PixelFormat).Save($Out)
  "$Out  $($cut.Width) x $($cut.Height)  ok=$ok"
} finally { if (-not $p.HasExited) { Stop-Process -Id $p.Id } }
