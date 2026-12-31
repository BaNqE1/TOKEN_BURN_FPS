"""3つのゲームで1対1と観戦、交代を通し、全員の画面で結果が同じか比べる。"""
import os, subprocess, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
folder = tempfile.mkdtemp()
logs = [os.path.join(folder, f"{i}.csv") for i in range(3)]
port = 29200 + os.getpid() % 500
procs = [subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "144", "res://tests/watch_peer.tscn", "--",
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
same("1人が観戦に回ると1対1になる", range(3), "teams", ["1", "ホストA プレイヤー2B プレイヤー3W"], 1)
same("観戦の人の準備を待たずに、1対1で始まる。人数差のハンデは付かない", range(3), "start", ["11", "1", "1", "100.0", "100.0", "true"], 11)
check("観戦の人の体は、ほかの画面に出ない", every(range(3), "body", 11) == [["11", "false"], ["11", "false"], ["11", "true"]], str(every(range(3), "body", 11)))
got = get(2, "watch", 11)[1:]
check("両方の人を切り替えて見られる", set(got) == {"ホスト", "プレイヤー2"} and got[0] == got[2] != got[1], str(got))
check("見ている人の名前、体力、武器が出る", get(2, "hud", 11)[1] == "true" and "体力 100" in get(2, "hud", 11)[2] and "AR" in get(2, "hud", 11)[2], str(get(2, "hud", 11)))
got = [r[:5] + [" ".join(r[5].split()[:2])] if len(r) > 5 else r for r in every(range(3), "end", 11)]
check("観戦の画面でも、結果と体力が合う", got == [["11", "0", "kill", "1", "0", "100.0 0.0"]] * 3, str(got))
check("観戦の人には、勝った人の名前が出る", get(2, "head", 11) == ["11", "ホスト がラウンド獲得"], str(every(range(3), "head", 11)))
got = every(range(3), "lobby")
check("出ている人が抜けると、3人とも部屋に残って待機画面へ", got == [["true", "true", "3", "false"]] * 2 + [["true", "true", "3", "true"]], str(got))
same("1回押すだけで、ホストと観戦の人が交代する", range(3), "teams", ["2", "プレイヤー2B プレイヤー3A ホストW"], 2)
check("観戦のホストからは、青がチーム0", every(range(3), "perspective") == [["0", "2", "true"], ["1", "1", "true"], ["0", "0", "true"]], str(every(range(3), "perspective")))
same("ホストが観戦していても始まる", range(3), "start", ["21", "1", "1", "100.0", "100.0", "true"], 21)
check("ホストも両方の人を見られる", set(get(0, "watch", 21)[1:]) == {"プレイヤー2", "プレイヤー3"}, str(get(0, "watch", 21)))
got = [r[:5] for r in every(range(3), "end", 21)]
check("ホストが観戦していても決着する", got == [["21", "1", "kill", "0", "1"]] * 3, str(got))
check("決着の画面に勝った人の名前が出る", get(0, "head", 21)[1].startswith("プレイヤー2 の勝利"), str(get(0, "head", 21)))
same("観戦の人は「もう一度」を押せない", range(3), "done", ["true", "1"])
check("2丁SMGの銃声が、別の銃に化けない", get(0, "kinds") == ["13"] and get(2, "kinds") == ["13"], str(every(range(3), "kinds")))
print(f"失敗: {bad}件")
