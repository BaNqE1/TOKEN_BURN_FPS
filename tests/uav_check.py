"""3つのゲームをつなぎ、UAVの位置、耐久、ピン、PING、味方の視認が、見る人ごとに正しいか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 34100 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/uav_peer.tscn", "--",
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
got = every(range(3), "sight")
check("味方の2が見ている敵は、背を向けた0の地図にも出る。1には2人とも見える", got == [["1"], ["2"], ["1"]], str(got))
got = every(range(3), "ping")
check("PINGは味方だけに見えて、音が鳴る", got == [["1", "true"], ["0", "false"], ["1", "true"]], str(got))
same("PINGは、3秒ほどで全員の画面から消える", range(3), "gone", ["0"])
got = every(range(3), "out")
ages = [float(g[0]) for g in got]
check("UAVは3人の画面で、ほぼ同じ所を飛ぶ", min(ages) > 2.5 and max(ages) - min(ages) < 0.35, str(got))
check("敵と味方の色が変わり、ピンは出した側の地図だけに2本立つ", [g[1:] for g in got] == [["true", "0"], ["false", "2"], ["true", "0"]], str(got))
same("2人に同時に撃たれても、残りが3人で同じ", range(3), "hurt", ["260"])
same("500削ると、3人の画面で落ちる", range(3), "down", ["-"])
told = [[r[1:] for r in rows[i] if r[0] == "told1"] for i in range(3)]
check("出したときの文が、敵と自分で変わる。数が足りないと出せない", told[0][0] == told[2][0] == ["-1", "敵のUAVが上空を旋回中"] and told[1][0][0] == "0" and "あと3人" in told[1][0][1], str(told))
check("撃ち落とした人、その味方、落とされた人に知らせる", told[2][-1] == ["1", "UAVを撃ち落とした"] and told[0][-1] == ["1", "敵のUAVが落ちた"] and told[1][-1] == ["-1", "UAVが撃ち落とされた"], str(told))
same("次のラウンドでは、何も残っていない", range(3), "clean", ["0"])
got = every(range(3), "ally")
check("味方のUAVなら、ほかの味方の地図にもピンが立つ", got == [["1", "false"], ["0", "true"], ["1", "false"]], str(got))
print(f"失敗: {bad}件")
