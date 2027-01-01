"""3つのゲームをつなぎ、ドローンの位置、撃たれた分、落ちたこと、人に当たった分が全員の画面で同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 33500 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/drone_peer.tscn", "--",
                           str(i), str(port), l, "35", "10", "0.03"],
                          stdin=subprocess.DEVNULL, stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT)
         for i, l in enumerate(logs)]
deadline = time.time() + 32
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

rows = [[l.strip().split(",") for l in open(p, encoding="utf-8")] if os.path.exists(p) else [] for p in logs]
def get(i, kind, n=None):
    return next((r[1:] for r in rows[i] if r[0] == kind and (n is None or r[1] == str(n))), ["なし"])
def every(who, kind, n=None):
    return [get(i, kind, n) for i in who]
def same(name, who, kind, want=None, n=None):
    got = every(who, kind, n)
    check(name, got[0] != ["なし"] and all(g == got[0] for g in got) and (want is None or got[0] == want), str(got[0]) if all(g == got[0] for g in got) else str(got))

text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
check("エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l)[:2500])
got = every(range(3), "out")
spots = [[float(v) for v in g[0].split("/")[0].split()] if len(g) == 2 and g[0] != "-" else [99, 99, 99] for g in got]
check("ドローンを出すと、3人の画面で同じ所に、同じ体力で現れる", all(max(abs(a - b) for a, b in zip(s, spots[1])) < 0.35 for s in spots) and all(g[0].endswith("/150") for g in got), str(got))
check("敵と味方の色が、見る人で変わる", [g[1] for g in got] == ["true", "false", "true"], str(got))
got = every(range(3), "hurt")
check("2人に同時に撃たれても、残りが3人で同じ", got[0] == got[1] == got[2] and got[0][0] not in ("-", "150"), str(got))
same("撃ち落とすと、3人の画面で消える。倒した人数には入らない", range(3), "down", ["-", "0"])
told = [[r[1:] for r in rows[i] if r[0] == "told1"] for i in range(3)]
check("出したときの文が、敵と自分で変わる。数が足りないと出せない", told[0][0] == told[2][0] == ["-1", "相手のシロコのドローンが作動"] and told[1][0][0] == "0" and "あと2人" in told[1][0][1] and told[1][1] == ["1", "シロコのドローンが出動した"], str(told))
check("撃ち落とした人と、落とされた人に知らせる", told[2][-1] == ["1", "ドローンを撃ち落とした"] and told[1][-1] == ["0", "ドローンが撃ち落とされた"] and len(told[0]) == 1, str(told))
told = every(range(3), "told2")
check("味方が出すと、味方の文になる", told[0] == ["1", "味方のシロコのドローンが作動"] and told[1] == ["-1", "相手のシロコのドローンが作動"], str(told))
got = every(range(3), "shot")
hit = float(got[0][0].split()[1]) if len(got[0]) == 2 else 0
check("ドローンに撃たれた分が、3人の画面で同じ。4秒で20〜45", got[0][0] == got[1][0] == got[2][0] and 155 <= hit <= 180, str(got))
same("撃たれる側に、狙いの音、銃声、ピコピコが聞こえる", [1], "sound", ["true", "true", "true"])
same("次のラウンドでは消えている", range(3), "clean", ["0"])
got = every(range(3), "damage")
check("成績表は3人で同じ。撃ち落とした人のキルは増えない", got[0] == got[1] == got[2] and got[0][1].split()[0] == "2" and sorted(got[0][1].split()) == ["0", "0", "2"], str(got))
print(f"失敗: {bad}件")
