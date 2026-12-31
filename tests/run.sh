#!/bin/bash
# 全テストを実行する。スクリプトの読み込みに失敗したら待たずに終わる
cd "$(dirname "$0")/.."
G=tools/godot/Godot_v4.8-stable_win64_console.exe
one() {
  local out; out=$(mktemp)
  timeout 60 $G --headless --path . --fixed-fps 120 "res://tests/$1.tscn" >"$out" 2>&1 &
  local pid=$!
  while kill -0 $pid 2>/dev/null; do
    grep -qE "Parse Error|Compile Error|SCRIPT ERROR" "$out" && { kill $pid; break; }
    sleep 0.3
  done
  wait $pid 2>/dev/null
  echo "== $1 (${SECONDS}秒)  OK $(grep -c '^OK' "$out")"; grep -vE "^OK|^Godot|^$" "$out"; rm "$out"
}
for t in test_movement test_weapon test_arena test_arena_02 test_sidearm test_audio test_arona; do one $t & done; wait
echo "== 通信"  # 時間を測るので、他のテストと重ねない
PYTHONIOENCODING=utf-8 python tests/net_check.py
echo "== 試合"
PYTHONIOENCODING=utf-8 python tests/match_check.py
