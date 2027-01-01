#!/bin/bash
# 全テストを実行する。スクリプトの読み込みに失敗したら待たずに終わる
cd "$(dirname "$0")/.."
# ほかのゲームを遊んでいる間も邪魔をしないよう、優先度を下げて動かす
quiet() { powershell -NoProfile -ExecutionPolicy Bypass -File tools/low_priority.ps1 </dev/null >/dev/null 2>&1 & low=$!; }
trap 'kill $low 2>/dev/null' EXIT
quiet
G=tools/godot/Godot_v4.8-stable_win64_console.exe
one() {
  local out; out=$(mktemp)
  timeout 90 $G --headless --path . --fixed-fps 120 "res://tests/${1%%:*}.tscn" $([ "${1%%:*}" != "$1" ] && echo "-- ${1#*:}") >"$out" 2>&1 &
  local pid=$!
  while kill -0 $pid 2>/dev/null; do
    grep -qE "Parse Error|Compile Error|SCRIPT ERROR" "$out" && { kill $pid; break; }
    sleep 0.3
  done
  wait $pid 2>/dev/null; local code=$?
  echo "== $1 (${SECONDS}秒)  OK $(grep -c '^OK' "$out")"; grep -vE "^OK|^Godot|^$" "$out"
  grep -q "^失敗:" "$out" || echo "FAIL $1 が最後まで終わらなかった(終了コード $code。124なら時間切れ)"  # 黙って抜けないように
  rm "$out"
}
some() { local js=(); for t in "$@"; do one $t & js+=($!); done; wait "${js[@]}"; }
some test_maps test_gear test_weapon test_arena test_arena_02 test_sidearm test_audio
some test_ui test_movement test_person test_stats test_modes
some test_michiru test_hina test_karin test_mech
some test_office test_academy test_china test_park  # 仕掛けの多いマップは重い。7本同時だと起動に失敗することがあったので、分けて動かす
some test_brazil test_burner test_sand test_drone test_orbit test_twin test_recon
some test_drone:0 test_drone:1 test_drone:2 test_drone:3 test_drone:4  # ドローンが全部のマップを飛べるか
echo "== 通信"  # 時間を測るので、他のテストと重ねず、優先度も下げない(ゲーム2つだけ)
kill $low
PYTHONIOENCODING=utf-8 python tests/net_check.py
quiet
# 残りの13個は互いに影響しないので、同時に動かす。一度に全部だと重くて参加の順番が狂うので、分けて動かす
export PYTHONIOENCODING=utf-8
a=$(mktemp); b=$(mktemp); c=$(mktemp); d=$(mktemp); e=$(mktemp); f=$(mktemp); g=$(mktemp); h=$(mktemp); i=$(mktemp); j=$(mktemp); k=$(mktemp); l=$(mktemp); m=$(mktemp)
python tests/match_check.py >"$a" 2>&1 & python tests/gear_check.py >"$b" 2>&1 & python tests/rotate_check.py >"$c" 2>&1 & python tests/team_check.py >"$d" 2>&1 & wait $(jobs -p | grep -v "^$low$")
python tests/odd_check.py >"$e" 2>&1 & python tests/watch_check.py >"$f" 2>&1 & python tests/office_check.py >"$g" 2>&1 & python tests/stats_check.py >"$h" 2>&1 & wait $(jobs -p | grep -v "^$low$")
python tests/mech_check.py >"$i" 2>&1 & python tests/modes_check.py >"$j" 2>&1 & python tests/burn_check.py >"$k" 2>&1 & python tests/drone_check.py >"$l" 2>&1 & wait $(jobs -p | grep -v "^$low$")
python tests/uav_check.py >"$m" 2>&1
echo "== 試合"; cat "$a"; echo "== 装備の通信"; cat "$b"; echo "== マップの変更"; cat "$c"; echo "== チーム戦"; cat "$d"; echo "== 2対1"; cat "$e"; echo "== 観戦と交代"; cat "$f"; echo "== 窓と落とし戸の通信"; cat "$g"; echo "== 成績表の通信"; cat "$h"; echo "== メカの通信"; cat "$i"; echo "== モードの通信"; cat "$j"; echo "== 炎の通信"; cat "$k"; echo "== ドローンの通信"; cat "$l"; echo "== UAVとPINGの通信"; cat "$m"; rm "$m" "$l" "$k" "$a" "$b" "$c" "$d" "$e" "$f" "$g" "$h" "$i" "$j"
