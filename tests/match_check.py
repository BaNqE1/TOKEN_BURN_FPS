"""2つのゲームをつなぎ、試合を最後まで通して、両方の画面で結果が同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
CASES = [("片道25ms", 25, 5, 0.0), ("片道60ms 揺れ20ms 欠落5%", 60, 20, 0.05)]
WANT = {1: ("0", "kill"), 2: ("1", "kill"), 3: ("-1", "both"), 4: ("-1", "time"),
        5: ("1", "zone"), 6: ("0", "zone"), 7: ("0", "kill")}

folder = tempfile.mkdtemp()
runs = []
for i, case in enumerate(CASES):
    logs = [os.path.join(folder, f"{i}_{r}.csv") for r in ("host", "join")]
    port = 25700 + i + os.getpid() % 500
    runs.append((case, logs, [subprocess.Popen(
        [GODOT, "--headless", "--path", ROOT, "--max-fps", "240", "res://tests/match_peer.tscn", "--", r, str(port), l,
         *map(str, case[1:])], stdin=subprocess.DEVNULL, stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT)
        for r, l in zip(("host", "join"), logs)]))

deadline = time.time() + 42
for _, _, procs in runs:
    for p in procs:
        try:
            p.wait(max(0.1, deadline - time.time()))
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)

bad = 0
def check(name, ok, detail=""):
    global bad
    bad += not ok
    print(("OK   " if ok else "FAIL ") + name, detail)

for case, logs, procs in runs:
    find = lambda side, k: next((l.strip() for l in open(logs[side], encoding="utf-8") if l.startswith(k + ",")), "なし")
    fell = [sorted(l.strip() for l in open(logs[s], encoding="utf-8") if l.startswith("fell,")) for s in (0, 1)]
    check(f"{case[0]}: 何で倒したかが、両方の画面で同じ", len(fell[0]) >= 5 and fell[0] == fell[1], f"{fell[0]}" if fell[0] == fell[1] else f"{fell}")
    check(f"{case[0]}: 2人とも準備するまで始まらない", find(0, "wait") == "wait,true,false,true", find(0, "wait"))
    check(f"{case[0]}: 試合中は待機画面が閉じている", find(0, "play") == find(1, "play") == "play,false")
    check(f"{case[0]}: 片方が抜けると、つながったまま両方が待機画面に戻る", find(0, "back") == "back,true,false,false,true" and find(1, "back") == "back,true,false,false,true",
          find(0, "back") + " / " + find(1, "back"))
    text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
    check(f"{case[0]}: エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l)[:1500])
    rows = [[l.strip().split(",") for l in open(p, encoding="utf-8")] for p in logs]
    kind = [{k: [r for r in side if r[0] == k] for k in ("start", "live", "end")} for side in rows]
    h, j = kind
    check(f"{case[0]}: 7ラウンド", len(h["end"]) == len(j["end"]) == 7, f"{len(h['end'])}, {len(j['end'])}")
    for a, b in zip(h["end"], j["end"]):
        n = int(a[1])
        same = a[1:6] == b[1:6] and a[6] == b[7] and a[7] == b[6] and a[8] == b[9] and a[9] == b[8] and a[11] == b[11]
        check(f"{case[0]}: ラウンド{n} {a[3]}", same and (a[2], a[3]) == WANT.get(n),
              f"勝者{a[2]} 得点{a[4]}-{a[5]} 体力 ホスト{a[6]} 参加側{b[6]} 撃った数{a[10]}/{b[10]}" + ("" if same else f"  食い違い {a} {b}"))
    gaps = [abs(float(a[2]) - float(b[2])) * 1000 for a, b in zip(h["live"], j["live"])]
    check(f"{case[0]}: 同時に動き出す", gaps and max(gaps) < 60, "ずれms " + " ".join(f"{g:.0f}" for g in gaps))
    check(f"{case[0]}: 陣地が毎回入れ替わる", all(float(a[4]) == -float(b[4]) for a, b in zip(h["start"], j["start"]))
          and all(float(a[4]) == -float(b[4]) for a, b in zip(h["start"][:7], h["start"][1:7])), " ".join(r[4] for r in h["start"]))
    check(f"{case[0]}: 毎回、体力と弾が満タン", all(float(r[5]) == float(r[6]) == 100 and r[7] == "30" for s in kind for r in s["start"]))
    check(f"{case[0]}: 3点で終わり、再戦できる", len(h["end"]) == 7 and h["end"][-1][11] == "true"
          and h["start"][-1][1:4] == j["start"][-1][1:4] == ["1", "0", "0"])
print(f"失敗: {bad}件")
