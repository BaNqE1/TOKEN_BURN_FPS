"""3つのゲームを2対1でつないで試合を通し、全員の画面で結果が同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 28600 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/odd_peer.tscn", "--",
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
same("入った順に、2対1に分かれる", range(3), "teams", ["ホストA プレイヤー2B プレイヤー3A"])
same("3人が準備すると2対1で始まる", range(3), "start", ["1", "2", "1"], 1)
check("2人側の1人が倒れても続く", get(1, "one") == ["true", "1", "1"], str(get(1, "one")))
same("1人側が2人とも倒すと勝ち", range(3), "end", ["1", "1", "kill", "0", "1"], 1)
same("2人側が1人を倒すと勝ち", range(3), "end", ["2", "0", "kill", "1", "1"], 2)
same("ハンデなしなら同じ条件", range(3), "help", ["1", "100.0 100.0 100.0 - -", "0.80", "0.80"], 1)
same("ハンデありなら、1人側だけ体力2倍、エリアは半分", range(3), "help", ["2", "100.0 200.0 100.0 - -", "0.80", "0.40"], 2)
got = every(range(3), "hurt")
check("増えた体力が、当たった後も全員で合う", all(g == got[0] for g in got) and got[0] != ["なし"] and 100 < float(got[0][0].split()[1]) < 200, str(got))
same("試合をやめると元に戻る", range(3), "after", ["100.0", "0.8"])
same("1人側がエリアを取っても勝ち", range(3), "end", ["3", "1", "zone", "1", "2"], 3)
print(f"失敗: {bad}件")
