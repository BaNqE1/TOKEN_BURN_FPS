# 開発用: テスト画面が、いま使っている画面の前に出ないようにする。test_window.sh が起動の前に呼ぶ。
# 準備ができたら ready のファイルを作る。前に出ようとするのを禁じ、それでも出たら、元の画面をすぐ前に戻す。
param([string]$ready)
Add-Type @'
using System; using System.Runtime.InteropServices;
public class Front {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool LockSetForegroundWindow(uint code);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool on);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  public static uint Owner(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
  public static void Back(IntPtr to) {
    uint p; uint theirs = GetWindowThreadProcessId(GetForegroundWindow(), out p); uint me = GetCurrentThreadId();
    AttachThreadInput(me, theirs, true); SetForegroundWindow(to); AttachThreadInput(me, theirs, false);
  }
}
'@
$here = Join-Path $PSScriptRoot 'godot'
$last = [Front]::GetForegroundWindow()
$locked = [Front]::LockSetForegroundWindow(1)
Set-Content -Path $ready -Value "$locked"
$known = @{}
$end = (Get-Date).AddSeconds(15)
while ((Get-Date) -lt $end) {
    $now = [Front]::GetForegroundWindow()
    if ($now -ne $last -and $now -ne [IntPtr]::Zero) {
        $owner = [Front]::Owner($now)
        if (-not $known.ContainsKey($owner)) { $known[$owner] = (Get-Process -Id $owner -ErrorAction SilentlyContinue).Path -like "$here\*" }
        if ($known[$owner]) { [Front]::Back($last) } else { $last = $now }  # 自分で切り替えた画面は、そのまま
    }
    Start-Sleep -Milliseconds 10
}
[void][Front]::LockSetForegroundWindow(2)
