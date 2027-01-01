"""3つのゲームをつなぎ、炎上スラグで燃やして、体力、キル、アシスト、成績が全員の画面で同じか比べる。遅延と欠落をつける。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 37000 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/burn_peer.tscn", "--",
                           str(i), str(port), l, "35", "10", "0.03", "2"],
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
def same(name, who, kind, want):
    got = [next((r[1:] for r in rows[i] if r[0] == kind), ["なし"]) for i in who]
    check(name, all(g == got[0] for g in got) and got[0] != ["なし"] and want(got[0]), str(got[0]) if all(g == got[0] for g in got) else str(got))

text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
check("エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l or "res://" in l)[:2500])
same("本物のスラグで、全員の画面で燃え、スラグの音がする", range(3), "lit", lambda g: g[0].split()[1] == "1/36*" and g[1] == "true")
# 64 + 10 + 5ずつ。2人で燃やしても、3.45秒までに減るのは1人分(4〜5回)
same("2人で燃やしても倍にならず、撃った人が倒れても続く", range(3), "burnt", lambda g: g[0].split()[1] in ("1/6*", "1/1*") and g[3] == "1>0:chest")
same("燃え尽きて倒れると、撃った人のキル。復活した人は燃えていない", range(3), "back",
     lambda g: g[0] == "2/100 2/100 1/100" and g[1].split()[0].startswith("1/1/0/") and g[1].split()[1].startswith("1/1/0/") and g[2] == "1 1" and g[3] == "1>0:chest 0>1:burn+炎")
same("燃えている途中で撃った人が抜けても、残りの全員で同じ", range(2), "left", lambda g: g[0].split()[1] in ("2/90", "2/85") and g[0].endswith("-"))
same("倒れて復活すると、前の火は消えている", range(2), "again", lambda g: g[0].split()[1] == "3/100")
same("燃えている途中で決着しても、火は残らない", range(2), "end", lambda g: g == ["true", "0"])
print(f"失敗: {bad}件")
