"""3つのゲームをつなぎ、メカのシールドの残り、壊れたこと、榴弾での撃破が全員の画面で同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 32000 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/mech_peer.tscn", "--",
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
same("メカを呼ぶと、3人の画面でシールド500で乗っている", range(3), "called", ["-/200.0 500.0/200.0 -/200.0", "true"])
got = every(range(3), "hurt")
left = float(got[0][0].split()[1].split("/")[0].replace("-", "0")) if len(got[0]) == 1 and len(got[0][0].split()) == 3 else 0
check("2人に同時に撃たれても、残りが3人で同じ", got[0] == got[1] == got[2] and 100 < left < 450, str(got))
got = every(range(3), "head")
after = float(got[0][0].split()[1].split("/")[0].replace("-", "0")) if len(got[0]) == 1 and len(got[0][0].split()) == 3 else 0
check("頭に当てても倒れず、胸の2倍減る", got[0] == got[1] == got[2] and left - after in (64.0, 128.0) and "/200.0" in got[0][0].split()[1], str(got))
same("壊れて降り、体力は3人の画面で元のまま。また銃を持つ", range(3), "broke", ["-/200.0 -/200.0 -/200.0", "true"])
same("降りた後は、頭に当たると倒れる", range(3), "felled1", ["0", "1", "head"])
told = every(range(3), "told1")
check("味方と敵で、知らせの文が変わる。数が足りないと呼べない", told[0] == told[2] == ["-1", "敵がメカを呼んだ"] and told[1][0] == "0" and "あと3人" in told[1][1], str(told))
same("榴弾の直撃は127", range(3), "shell", ["500.0/200.0 -/72.7 -/200.0", "3"])
same("榴弾2発で倒れ、メカの榴弾の印が付く", range(3), "felled2", ["0", "1", "shell"])
same("次のラウンドでは消え、自分が倒した分だけ数えている", range(3), "clean", ["-/200.0 -/200.0 -/200.0", "2"])  # 2回のラウンドで1人ずつ。呼んでも数は戻らない
got = every(range(3), "damage")  # 壊したシールド500 + 倒した体力200 + 200
check("シールドへの分も、与えたダメージに入る。表は3人で同じ", got[0] == got[1] == got[2] and got[0][-1] == "900", str(got))
same("2丁SMGを手にすると、全員の画面で持ち替わる", range(3), "twin", ["13"])
told = every(range(3), "told3")
check("2丁SMGの知らせは、ほかの2人だけに出る", told == [["-1", "敵がトキの2丁SMGを手にした"], ["なし"], ["-1", "敵がトキの2丁SMGを手にした"]], str(told))
print(f"失敗: {bad}件")
