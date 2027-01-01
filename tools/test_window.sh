#!/bin/bash
# 開発用: 画面を見るテストを、サブモニターで、ほかのゲームの邪魔をせずに開く。
#   bash tools/test_window.sh --script 撮影.gd        (引数は Godot にそのまま渡る)
# 前に出ない、マウスもキーも奪わない、音を出さない、優先度を下げる、60fpsまで。
# サブモニターがなければ開かない。
cd "$(dirname "$0")/.."
[ -e override.cfg ] && { echo "override.cfg があります。別のテスト画面が開いているか、前回の残りです"; exit 1; }
# Godot の座標は、全モニターの左上の端が原点。メインの画面に重ならない側へ寄せる
at=$(powershell -NoProfile -Command 'Add-Type -AssemblyName System.Windows.Forms
$all = [System.Windows.Forms.Screen]::AllScreens
$main = ($all | Where-Object Primary).Bounds
$sub = ($all | Where-Object { -not $_.Primary } | Select-Object -First 1).Bounds
if ($sub) {
  $left = ($all.Bounds.X | Measure-Object -Minimum).Minimum
  $top = ($all.Bounds.Y | Measure-Object -Minimum).Minimum
  $w = [Math]::Min(1600, $sub.Width); $h = [int]($w * 9 / 16)  # はみ出すと、メインの画面に重なる
  $x = if ($sub.Right -le $main.X) { $sub.Right - $w } else { $sub.X }
  $y = if ($sub.Bottom -le $main.Y) { $sub.Bottom - $h } else { $sub.Y }
  "$($x - $left), $($y - $top) $w $h"
}' </dev/null | tr -d '\r')
[ -z "$at" ] && { echo "サブモニターがないので開きません"; exit 1; }
read -r x y w h <<<"$at"
powershell -NoProfile -ExecutionPolicy Bypass -File tools/low_priority.ps1 </dev/null >/dev/null 2>&1 &
low=$!
ready=$(mktemp -u)
powershell -NoProfile -ExecutionPolicy Bypass -File tools/keep_front.ps1 "$(cygpath -w "$ready")" </dev/null >/dev/null 2>&1 &
front=$!
trap 'kill $low $front 2>/dev/null; rm -f override.cfg "$ready"' EXIT
for i in $(seq 50); do [ -e "$ready" ] && break; sleep 0.1; done
[ -e "$ready" ] || { echo "前に出さない準備ができないので開きません"; exit 1; }
cat > override.cfg <<CFG
[display]
window/size/no_focus=true
window/size/borderless=true
window/size/initial_position_type=0
window/size/initial_position=Vector2i($x $y)
window/size/window_width_override=$w
window/size/window_height_override=$h
[audio]
driver/driver="Dummy"
CFG
CQB_QUIET=1 timeout "${LIMIT:-60}" tools/godot/Godot_v4.8-stable_win64_console.exe --path . --audio-driver Dummy --max-fps 60 "$@" </dev/null
