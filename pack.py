"""友人に渡すZIPを dist/ に作る。 使い方: python pack.py"""
import os, zipfile

ROOT = os.path.dirname(os.path.abspath(__file__))
FOLDER = "CQB1v1"
README = """CQB  対戦版(2〜8人)

1. Steamを起動してログインしておく
2. このフォルダをどこかに展開し、play.bat をダブルクリックする
   (Windowsの警告が出たら「詳細情報」から実行)
3. 待機画面で、相手からもらったコードを貼り付けて「参加」を押す
4. つながったら、全員「準備OK」を押すと試合が始まる

・部屋を作った人とSteamでフレンドになっている必要があります
・遊んでいる間、Steamには「Spacewar」と表示されます
・部屋を作る側は「部屋を作る」を押し、出たコードを相手に送ります
・全員が同じ版のZIPを使ってください

【ルール】 先に5ラウンド取れば勝ち
・相手チームを全滅させるか、15秒後に出る中央エリアを合計7秒踏むと、ラウンド獲得
・両チームが中央エリアにいる間は、どちらの秒数も進みません
・60秒で決着しないとき、相打ちのときは、引き分けでやり直し
・試合が終わったら T でもう一度

【操作】 WASD 移動 / Shift ダッシュ / Ctrl・C しゃがみ、スライディング / Space ジャンプ、乗り越え
左クリック 射撃 / 右クリック 狙う / R リロード / 1・2・ホイール 持ち替え / Q・E リーン / Esc 設定

【使っている3Dモデル】 作者と改変の内容は CREDITS.txt にあります
"""
ITEMS = ["play.bat", "project.godot", "addons", "audio", "data", "models", "CREDITS.txt", "scenes", "scripts", "shaders",
         "tools/godot/Godot_v4.8-stable_win64.exe", "tools/.gdignore", "tools/start.bat", "tools/update.ps1",
         ".godot/extension_list.cfg"]  # これがないと、初回にSteamの部品が読み込まれない


def files():
    for item in ITEMS:
        path = os.path.join(ROOT, item)
        if os.path.isfile(path):
            yield item
        for base, _, names in os.walk(path):
            for name in names:
                yield os.path.relpath(os.path.join(base, name), ROOT)


os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
open(os.path.join(ROOT, "dist", ".gdignore"), "w").close()
out = os.path.join(ROOT, "dist", FOLDER + ".zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for name in files():
        z.write(os.path.join(ROOT, name), FOLDER + "/" + name.replace("\\", "/"))
    z.writestr(FOLDER + "/はじめに読んでください.txt", README.replace("\n", "\r\n").encode("utf-8-sig"))
print(out, round(os.path.getsize(out) / 1e6, 1), "MB")
