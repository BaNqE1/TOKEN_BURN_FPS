"""5つのゲームをつないでチーム戦を通し、全員の画面で結果が同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(5)]
port = 28000 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/team_peer.tscn", "--",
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
check("チームを替えられる", get(3, "moved") == ["0", "3"], str(get(3, "moved")))
same("名簿が全員で同じ", range(4), "roster", ["ホストA プレイヤー2B プレイヤー3A プレイヤー4B"])
check("全員が準備するまで始まらない", get(0, "wait") == ["false", "3"], str(get(0, "wait")))
starts = every(range(4), "start", 1)
check("味方は隣に並び、敵は反対側", [s[1:] for s in starts] == [["-18.5", "0.0", "2", "2"], ["18.5", "0.0", "2", "2"], ["-18.5", "1.3", "2", "2"], ["18.5", "-1.3", "2", "2"]], str(starts))
check("1人倒れても続く", every((2, 3), "alive") == [["2", "true", "2", "1"], ["3", "true", "2", "1"]], str(every((2, 3), "alive")))
check("倒れたら味方を観戦", get(1, "watch") == ["true", "プレイヤー4"], str(get(1, "watch")))
same("味方の弾は当たらない", (0, 2, 3), "friend", ["100.0 0.0 100.0 100.0 -"])
check("途中で来た人は待機画面で待つ", get(4, "late") == ["true", "true", "false"], str(get(4, "late")))
same("全滅で勝ち", range(4), "end", ["1", "0", "kill", "1", "0", "100.0 0.0 100.0 0.0 -"], 1)
got = [r[3:] for r in every(range(5), "start", 2)]
check("途中で来た人は次のラウンドから入る", got == [["3", "2"]] * 5, str(got))
got = every(range(5), "both")
check("2人で同時に撃っても体力が合う", all(g == got[0] for g in got) and 0 < float(got[0][0].split()[1]) < 70 if got[0] != ["なし"] else False, str(got))
check("両チームが中にいると止まる", get(0, "held")[-1] == "true" and max(map(float, get(0, "held")[:2])) <= 0.2, str(get(0, "held")))
check("試合を抜けて待機画面にいても、通信は続く", get(4, "away") == ["true", "false", "true", "true"], str(get(4, "away")))
same("1人が抜けても、残りは続く", range(4), "left", ["true", "2", "2", "false"])
got = [r[1:] for r in every(range(5), "start", 3)]
check("戻った人は次のラウンドから入る", [g[2:] for g in got] == [["3", "2"]] * 5, str(got))
got = [r[:5] for r in every(range(4), "end", 2)]
check("エリアの制圧で勝ち", got == [["2", "1", "zone", "1", "1"]] * 4, str(got))
lives = [[float(get(i, "live", n)[1]) for i in range(4 if n == 1 else 5)] for n in (1, 2, 3) if all(len(g) > 1 for g in every(range(4 if n == 1 else 5), "live", n))]
gaps = [(max(l) - min(l)) * 1000 for l in lives]
check("全員が同時に動き出す", len(gaps) == 3 and max(gaps) < 70, "ずれms " + " ".join(f"{g:.0f}" for g in gaps))
same("1人抜けても続く", (0, 1, 2, 4), "short", ["true", "3", "1", "1"])
same("片方のチームが全員抜けると、全員がつながったまま待機画面へ", (0, 1, 2, 4), "back", ["true", "false", "true", "true", "small", "true", "150/80/100/70/40/200"])
same("ダメージの倍率は、始まりの知らせで全員に伝わる", range(4), "scales", ["1", "300/60/100/100/50/100"], 1)
print(f"失敗: {bad}件")
