"""2つのゲームを起動してつなぎ、相手の画面での動きを本当の動きと比べる。"""
import bisect, math, os, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
# 名前, 片道の遅延ms, 揺れms, 欠落率, 許す位置誤差(m), 許す遅れ(ms), 両者のfps
CASES = [("遅延なし", 0, 0, 0.0, 0.05, 60, 240), ("片道25ms", 25, 5, 0.01, 0.06, 95, 240),
         ("片道50ms 揺れ20ms 欠落5%", 50, 20, 0.05, 0.12, 150, 240),
         ("50fpsのPC", 25, 5, 0.0, 0.06, 130, 50), ("75fpsのPC", 25, 5, 0.0, 0.06, 120, 75)]


def start(role, port, log, case):
    return subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", str(case[6]), "res://tests/net_peer.tscn",
                             "--", role, str(port), log, str(case[1]), str(case[2]), str(case[3])],
                            stdin=subprocess.DEVNULL, stdout=open(log + ".log", "wb"), stderr=subprocess.STDOUT)


def read(path):
    truth, seen, end = [], [], None
    for line in open(path, encoding="utf-8"):
        f = line.strip().split(",")
        if f[0] == "end":
            end = f
        elif len(f) == 9:
            (truth if f[0] == "truth" else seen).append([float(v) for v in f[1:]])
    # 1フレームに物理計算がまとめて走っても、本当の動きは等間隔。物理の時刻に直して比べる
    if truth:
        shift = min(t[0] - t[7] for t in truth)
        for t in truth:
            t[0] = t[7] + shift
    return truth, seen, end


def errors(truth, seen, lag):
    times = [t[0] for t in truth]
    out = []
    for s in seen:
        t = s[0] - lag
        i = bisect.bisect(times, t)
        if 0 < i < len(times):
            a, b = truth[i - 1], truth[i]
            f = (t - a[0]) / max(b[0] - a[0], 1e-9)
            out.append(math.dist([a[k] + (b[k] - a[k]) * f for k in (1, 2, 3)], s[1:4]))
    return out


folder = tempfile.mkdtemp()
runs = []
for i, case in enumerate(CASES):
    logs = [os.path.join(folder, f"{i}_{r}.csv") for r in ("host", "join")]
    port = 25100 + i + os.getpid() % 500
    runs.append((case, logs, [start(r, port, l, case) for r, l in zip(("host", "join"), logs)]))

# 全部で30秒まで。残ったら、起動した子プロセスごと止める
deadline = time.time() + 30
stuck = []
for case, logs, procs in runs:
    for p in procs:
        try:
            p.wait(max(0.1, deadline - time.time()))
        except subprocess.TimeoutExpired:
            stuck.append(case[0])
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)

bad = 0
def check(name, ok, detail=""):
    global bad
    bad += not ok
    print(("OK   " if ok else "FAIL ") + name, detail)

for case, logs, procs in runs:
    text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
    if case[0] in stuck:
        check(case[0] + ": 時間内に終わる", False)
    if "ERROR" in text:
        check(case[0] + ": エラーなし", False, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l)[:1500])
    data = [read(l) for l in logs]
    for me, other, who in ((0, 1, "ホスト側"), (1, 0, "参加側")):
        truth, seen, end = data[other][0], data[me][1], data[me][2]
        if len(seen) < 200 or not end:
            check(f"{case[0]} {who}: 相手が見える", False, f"{len(seen)}回")
            continue
        seen = [s for s in seen if s[0] > seen[0][0] + 0.5]
        lag = min((x / 1000 for x in range(0, 260, 4)), key=lambda l: sum(errors(truth, seen, l)))
        e = sorted(errors(truth, seen, lag))
        p99 = e[int(len(e) * 0.99)]
        jump = max(math.dist(a[1:4], b[1:4]) - 9.0 * max(b[0] - a[0], 1 / case[6]) for a, b in zip(seen, seen[1:]))
        check(f"{case[0]} {who}", p99 < case[4] and lag * 1000 < case[5] and jump < 0.12,
              f"遅れ {lag*1000:.0f}ms  誤差 99%が{p99*100:.1f}cm以内  飛び {max(jump,0)*100:.1f}cm  ping {end[1]}ms  欠落 {float(end[2])*100:.1f}%")
    a, b = data[0][2], data[1][2]
    if a and b:
        check(f"{case[0]}: 銃声と足音が届く", int(a[4]) > 5 and a[4] == b[5] and b[4] == a[5] and int(a[6]) > 8 and int(b[6]) > 8,
              f"撃った/聞こえた {a[4]}/{b[5]}, {b[4]}/{a[5]}  足音 {a[6]}, {b[6]}")
    check(f"{case[0]}: 相手の退出に気づく", data[0][2] and data[0][2][3] == "noticed")
print(f"失敗: {bad}件")
sys.exit(bool(bad))
