"""2つのゲームをつなぎ、盾・グレネード・自爆・ドア・マップ選びが両方で合うか比べる。"""
import os, subprocess, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
port = 26400 + os.getpid() % 500
logs = [os.path.join(folder, r + ".csv") for r in ("host", "join")]
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "240", "res://tests/gear_peer.tscn", "--",
                           r, str(port), l, "40", "10", "0.03"], stdin=subprocess.DEVNULL,
                          stdout=open(l + ".log", "wb"), stderr=subprocess.STDOUT) for r, l in zip(("host", "join"), logs)]
for p in procs:
    try:
        p.wait(34)
    except subprocess.TimeoutExpired:
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)

bad = 0
def check(name, ok, detail=""):
    global bad
    bad += not ok
    print(("OK   " if ok else "FAIL ") + name, detail)

rows = [{}, {}]
for side, path in enumerate(logs):
    for l in open(path, encoding="utf-8"):
        k, *v = l.strip().split(",")
        rows[side][k + (v.pop(0) if k == "end" else "")] = v
h, j = rows
text = "".join(open(l + ".log", encoding="utf-8", errors="replace").read() for l in logs)
check("エラーなし", "ERROR" not in text, "\n".join(l for l in text.splitlines() if "ERROR" in l or " at:" in l)[:1500])
check("ホストのマップになり、三人称は使えない", h.get("map") == ["lab", "false", "0"] and j.get("map") == ["lab", "false", "4"], f"{h.get('map')} {j.get('map')}")
check("相手の盾の構えが見える", h.get("see") == ["4", "1.0"] and j.get("see") == ["0", "-1.0"], f"{h.get('see')} {j.get('see')}")
check("盾は胸と頭への弾を止める", h.get("shield") == ["100.0"], str(h.get("shield")))
check("足には当たる", h.get("foot") == ["true"] and 60 < float(j.get("health", [0])[0]) < 100, f"{h.get('foot')} {j.get('health')}")
check("拳銃に替えると、相手の画面でも盾が下がる", h.get("see2") == ["5", "0.0"], str(h.get("see2")))
check("ドアが両方で同じように開く", h.get("doors") == j.get("doors") and h.get("doors", []).count("1") == 3, f"{h.get('doors')} {j.get('doors')}")
check("次のラウンドでドアが元に戻る", h.get("doors2") == j.get("doors2") and h.get("doors2", []).count("1") == 2, f"{h.get('doors2')}")
check("グレネードで撃破", h.get("end1") == ["0", "kill", "1", "0", "false", "true"] and j.get("end1") == ["0", "kill", "1", "0", "true", "false"],
      f"{h.get('end1')} {j.get('end1')}")
check("自爆は相手の得点", h.get("end2") == ["0", "kill", "2", "0", "false", "true"] and j.get("end2") == ["0", "kill", "2", "0", "true", "false"],
      f"{h.get('end2')} {j.get('end2')}")
check("次のラウンドで体力が戻る", h.get("done") == j.get("done") == ["2", "0", "100.0", "100.0"], f"{h.get('done')} {j.get('done')}")
check("試合中の装備変更が、相手にもすぐ見える", h.get("refit") == ["8", "7", "true"] and j.get("refit") == ["7", "8", "true"], f"{h.get('refit')} {j.get('refit')}")
check("ロールケーキを振る動きが相手に見える", h.get("swing") == j.get("swing") == ["true"], f"{h.get('swing')} {j.get('swing')}")
check("殴られた盾が、両方の画面でのけぞる。体力は減らない", h.get("knock") == j.get("knock") == ["true", "100.0", "100.0"], f"{h.get('knock')} {j.get('knock')}")
check("盾のない相手は、ロールケーキ1発で倒れる", h.get("cake") == ["true", "false"] and j.get("cake") == ["false", "true"], f"{h.get('cake')} {j.get('cake')}")
print(f"失敗: {bad}件")
