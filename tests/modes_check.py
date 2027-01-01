"""4つのゲームをつなぎ、コンクエストとチームデスマッチで、点、ゲージ、体力、命の数、成績、勝者が全員の画面で同じか比べる。
引数に 1 か 2 を付けると、そのモードだけ。"""
import os, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
bad = 0
def check(name, ok, detail=""):
    global bad
    bad += not ok
    print(("OK   " if ok else "FAIL ") + name, detail)

def run(mode):
    folder = tempfile.mkdtemp()
    logs = [os.path.join(folder, f"{i}.csv") for i in range(4)]
    port = 36000 + os.getpid() % 400 + mode * 400
    procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/modes_peer.tscn", "--",
                               str(i), str(port), l, "35", "10", "0.03", str(mode)],
                              stdin=subprocess.DEVNULL, stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT)
             for i, l in enumerate(logs)]
    return logs, procs

def finish(logs, procs):
    deadline = time.time() + 30
    for p in procs:
        try:
            p.wait(max(0.1, deadline - time.time()))
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
    text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
    check("エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l or "res://" in l)[:2500])
    return [[l.strip().split(",") for l in open(p, encoding="utf-8")] if os.path.exists(p) else [] for p in logs]

def same(name, rows, who, kind, want=None):
    got = [next((r[1:] for r in rows[i] if r[0] == kind), ["なし"]) for i in who]
    check(name, got[0] != ["なし"] and all(g == got[0] for g in got) and (want is None or want(got[0])), str(got[0]) if all(g == got[0] for g in got) else str(got))
    return got[0]

ALL = range(4)
if "2" not in sys.argv[1:]:
    print("-- コンクエスト")
    rows = finish(*run(1))
    same("待機画面で、モードとマップが伝わる", rows, range(3), "lobby", lambda g: g == ["brazil", "1", "1", "2"])
    same("2対1でAを確保。点は0の側だけ", rows, range(3), "taken", lambda g: "A:0:0.00" in g[0])
    same("1対1の間は、同じ所で止まる", rows, range(3), "stopped", lambda g: "B:-1:0." in g[0] and g[1] == "false true")
    same("途中から来た人も、すぐ入れる", rows, [3], "joined", lambda g: g[1] == "true")
    same("乱れ撃ちの後、命の数、体力、地点、成績が全員で同じ", rows, ALL, "riot", lambda g: "x" not in g[0] and any(int(p.split("/")[0]) > 1 for p in g[0].split()[:4]))
    same("決着の点と勝者と成績が同じ", rows, ALL, "end", lambda g: g[0] == "0" and g[1] == "goal" and int(g[2].split()[0]) >= 13 and g[4] == "true")
    same("決着のときの地点も同じ", rows, ALL, "last", lambda g: "A:0" in g[0])
    same("もう一度、で0から", rows, ALL, "again", lambda g: g == ["0 0", "0/0/0/0 0/0/0/0 0/0/0/0 0/0/0/0", "false"])
if "1" not in sys.argv[1:]:
    print("-- チームデスマッチ")
    rows = finish(*run(2))
    same("待機画面で、モードとマップが伝わる", rows, ALL, "lobby", lambda g: g == ["park", "2", "2", "0"])
    same("2人が同時に倒しても1点", rows, ALL, "both", lambda g: g[1] == "1 0" and "1/0.0x" in g[0])
    same("復活すると、全員の画面で満タン", rows, ALL, "back", lambda g: g[0] == "1/100.0 2/100.0 1/100.0 1/100.0")
    got = same("前の命への弾は効かず、自爆は点にならない", rows, [0, 1, 3], "self", lambda g: g[-1] == "1 0" and "2/100.0" in ",".join(g))
    same("待機画面から戻った人も含めて同じ", rows, ALL, "rejoined", lambda g: "x" not in g[0])
    same("乱れ撃ちの後、命の数、体力、成績、点が全員で同じ", rows, ALL, "riot", lambda g: "x" not in g[0])
    def adds(g):
        kills = [int(p.split("/")[0]) for p in g[3].split()]
        return g[1] == "goal" and max(map(int, g[2].split())) >= 10 and int(g[0]) == int(int(g[2].split()[1]) > int(g[2].split()[0])) and [kills[0] + kills[2], kills[1] + kills[3]] == list(map(int, g[2].split())) and g[4] == "true"
    same("決着の点と勝者と成績が同じ。点はキル数の合計", rows, ALL, "end", adds)
    same("もう一度、で0から", rows, ALL, "again", lambda g: g == ["0 0", "0/0/0/0 0/0/0/0 0/0/0/0 0/0/0/0", "false"])
print(f"失敗: {bad}件")
