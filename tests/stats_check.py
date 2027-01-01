"""5つのゲームをつなぎ、全員の成績表が同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(5)]
port = 34000 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/stats_peer.tscn", "--",
                           str(i), str(port), l, "35", "10", "0.03"],
                          stdin=subprocess.DEVNULL, stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT)
         for i, l in enumerate(logs)]
deadline = time.time() + 38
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
check("キーを押している間だけ出る", every(range(4), "key") == [["false", "true"]] * 4, str(every(range(4), "key")))
got = [r[1:][0].removesuffix(" 4:0/0/0/0") for r in every(range(4), "table", "途中") if len(r) > 1]  # 4はもう来ているかもしれない
check("ラウンドの途中でも同じ", got == ["0:0/0/1/30 1:0/1/0/0 2:1/0/0/70 3:0/0/0/0"] * 4, str(got))
got = [r[1:] for r in every(range(4), "table", 11)]
first = ["0:1/0/1/130 1:0/1/0/0 2:1/0/0/70 3:0/1/0/0 4:0/0/0/0", "0:0/0/1/30 1:0/1/0/0 2:2/0/0/170 3:0/1/0/0 4:0/0/0/0"]
check("2人が同時に倒しても、撃破は1つ。全員同じ", got[0][0] in first and got == [got[0]] * 4, str(got))
late = first.index(got[0][0]) if got[0][0] in first else 0  # 同時に倒したのが、どちらに数えられたか
zero, two = [(2, 230, 1, 70), (1, 130, 2, 170)][late][:2], [(2, 230, 1, 70), (1, 130, 2, 170)][late][2:]
def want(k0, d0, dmg0, k2, dmg2, rest):
    return f"0:{zero[0] + k0}/{d0}/1/{zero[1] + dmg0} {rest[0]} 2:{two[0] + k2}/1/0/{two[1] + dmg2} {rest[1]} 4:0/1/0/0"
same("相打ち、自爆、途中から来た人も同じ", (0, 2, 3, 4), "table", ["12", want(0, 1, 0, 0, 0, ("1:1/2/0/100", "3:1/1/1/125"))], 12)
third = want(0, 1, 0, 1, 100, ("1:1/2/0/100", "3:1/2/1/125"))
same("1人抜けても続きを数える", (0, 2, 3, 4), "table", ["13", third], 13)
same("戻った人にも今の表が届く", range(5), "table", ["戻った", third], "戻った")
same("決着の画面でも同じ", range(5), "table", ["14", want(2, 1, 200, 1, 100, ("1:1/3/0/100", "3:1/3/1/125"))], 14)
check("決着の画面では、押さなくても出る", every(range(5), "done") == [["true"]] * 5, str(every(range(5), "done")))
same("もう一度始めると0に戻り、退出した人は消える", range(4), "table", ["21", "0:0/0/0/0 1:0/0/0/0 2:0/0/0/0 3:0/0/0/0"], 21)
print(f"失敗: {bad}件")
