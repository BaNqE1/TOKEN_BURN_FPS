# 開発用: このフォルダの Godot だけ、優先度を下げ続ける。Godot は起動時に自分で優先度を上げるため。
# 別のフォルダにある、遊ぶためのゲームには触らない。呼んだ側が止める。止め忘れても10分で終わる。
$here = Join-Path $PSScriptRoot 'godot'
$end = (Get-Date).AddMinutes(10)
while ((Get-Date) -lt $end) {
    foreach ($p in Get-Process -Name 'Godot*' -ErrorAction SilentlyContinue) {
        try {
            if ($p.Path -like "$here\*" -and $p.PriorityClass -ne 'BelowNormal') { $p.PriorityClass = 'BelowNormal' }
        } catch {}  # 見ている間に終わった
    }
    Start-Sleep -Milliseconds 300
}
