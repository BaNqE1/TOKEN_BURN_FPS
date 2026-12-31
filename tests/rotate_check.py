"""2つのゲームをつなぎ、ラウンドごとのマップ変更が両方で同じになるか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
port = 27100 + os.getpid() % 500
logs = [os.path.join(folder, r + ".csv") for r in ("host", "join")]
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "240", "res://tests/rotate_peer.tscn", "--", r, str(port), l],
                          stdin=subprocess.DEVNULL, stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT)
         for r, l in zip(("host", "join"), logs)]
deadline = time.time() + 42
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

rows = [[l.strip().split(",") for l in open(p, encoding="utf-8")] for p in logs]
get = lambda side, k: [r[1:] for r in rows[side] if r[0] == k]
text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
check("エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l)[:1500])
check("参加側の待機画面に、変わる設定が出る", get(1, "lobby") == [["lab", "7", "ランダム: 選んだ7枚"]], str(get(1, "lobby")))
h, j = get(0, "start"), get(1, "start")
maps = [r[1] for r in h]
check("18ラウンド", len(h) == len(j) == 18, f"{len(h)}, {len(j)}")
check("毎ラウンド、両方が同じマップ", maps == [r[1] for r in j], " ".join(maps))
check("7枚を1回ずつ使い切る", len(set(maps[:7])) == len(set(maps[7:14])) == 7)
POOL = {"town", "heli", "depot", "lab", "open", "twin", "small"}
check("選んでいないマップは出ない", set(maps[:14]) == POOL, str(set(maps[:14]) ^ POOL))
check("続けて同じマップにならない", all(a != b for a, b in zip(maps[:14], maps[1:14])))
check("試合中に選んだマップは次のラウンドから続く", maps[14:16] == ["arena"] * 2 and get(0, "mid")[13][1] == maps[13], str(maps[13:16]))
check("試合中に選び直した2枚だけになる", len(maps) == 18 and set(maps[16:]) == {"town", "heli"}, str(maps[16:]))
check("開始位置が点対称", all(abs(float(a[2]) + float(b[2])) < 0.11 and abs(float(a[3]) + float(b[3])) < 0.11 for a, b in zip(h, j)))
check("陣地が毎回入れ替わる", all((float(a[2]) > 0) != (float(b[2]) > 0) for a, b in zip(h, h[1:])))
check("開始の画面にマップ名が出る", all(r[4] == "true" for r in h + j))
check("弾痕はラウンドごとに消える", all(r[7] == "0" for r in h + j) and all(r == ["1"] for s in (0, 1) for r in get(s, "marks")) and len(get(0, "marks")) == 18)
gaps = [abs(float(a[1]) - float(b[1])) * 1000 for a, b in zip(get(0, "live"), get(1, "live"))]
check("同時に動き出す", gaps and max(gaps) < 60, "ずれms " + " ".join(f"{g:.0f}" for g in gaps))
check("抜けると、それぞれ自分の選んだマップに戻る", get(0, "back") and get(1, "back") == [["open", "true"]] and get(0, "back")[0] in (["town", "true"], ["heli", "true"]),
      f"{get(0, 'back')} {get(1, 'back')}")
want = ["350.0" if i in (14, 15) else "100.0" for i in range(18)]
check("体力350は、選んだ次のラウンドから両方に効き、戻せる", all([r[5 + k] for r in s] == want for s in (h, j) for k in (0, 1)), " ".join(r[5] for r in j))
dress = [["miyu"] * 3 + ["0.125"] if i < 14 else ["saori"] * 3 + ["0.12"] for i in range(18)]
check("待機画面から、部屋を作った人のキャラにそろう", get(1, "lobby_dress") == [["miyu", "true", "miyu"]], str(get(1, "lobby_dress")))
check("キャラと当たり判定が毎ラウンド全員同じで、選んだ次のラウンドから替わる", [r[8:] for r in h] == [r[8:] for r in j] == dress, f"{[r[8:] for r in h]} {[r[8:] for r in j]}")
check("抜けると、それぞれ自分の選んだキャラに戻る", get(0, "dress") == [["saori"]] and get(1, "dress") == [["arona"]], f"{get(0, 'dress')} {get(1, 'dress')}")
check("ショットガンの粒が全部相手に届く", get(1, "shot") == [["12", "7"]], str(get(1, "shot")))
a, b = get(0, "hurt"), get(1, "hurt")
check("9mで1発100以上、体力350なら倒れず、両方で同じ残り", a == b and len(a) == 1 and a[0][1] == "false" and 0 < float(a[0][0]) <= 250, f"{a} {b}")
print(f"失敗: {bad}件")
