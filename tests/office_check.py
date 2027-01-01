"""3つのゲームをオフィスでつなぎ、割れた窓と落とし戸が全員の画面で同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 30000 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/office_peer.tscn", "--",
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
got = every(range(3), "first")
check("割れた窓が、3人の画面で同じ", got[0] == got[1] == got[2] and len(got[0]) == 3 and got[0][0] == "office" and 1 <= len(got[0][1].split()) <= 12, str(got))
check("撃った落とし戸と F で開けた落とし戸が、3人の画面で開く", all(len(g) == 3 and g[2].count("1") == 2 for g in got), str([g[-1] for g in got]))
same("次のラウンドで、窓も落とし戸も元に戻る", range(3), "second", ["office", "", "0000"])
print(f"失敗: {bad}件")
