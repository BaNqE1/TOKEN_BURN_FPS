# 起動の前に最新版へ更新する。play.bat から呼ばれる。
# 更新できなくても、いまの版でそのまま遊べるようにする。手元の変更は消さない。
$root = Split-Path $PSScriptRoot
if (-not (Test-Path (Join-Path $root '.git'))) { exit }  # ZIPで受け取った場合
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host 'Git が見つからないので、更新せずに起動します。'
    Write-Host '自動で更新するには Git を入れてください: winget install --id Git.Git -e'
    Start-Sleep 5
    exit
}
Write-Host '最新版を確認しています...'
$env:GIT_TERMINAL_PROMPT = '0'  # 入力待ちで止まらないように
$before = git -C $root rev-parse HEAD
# 通信が10秒ほとんど進まなければあきらめる
git -C $root -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=10 pull --ff-only --quiet
if ($LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host '更新できませんでした。いまの版で起動します。'
    Write-Host 'ゲームが開いたままなら閉じて、ネットにつながっているか確認してから開き直してください。'
    Write-Host '2人の版が違うと、つながらないことがあります。'
    Start-Sleep 5
} elseif ((git -C $root rev-parse HEAD) -ne $before) {
    Write-Host '最新版に更新しました。'
} else {
    Write-Host 'すでに最新版です。'
}
