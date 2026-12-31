# Godot 本体(約160MB)は GitHub に置けないので、初回だけ公式の配布元から取ってくる。
# 中身が開発で使っているものと同じか確かめてから置く。
param([string]$Url = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # 進み具合の表示があると、とても遅くなる
$name = 'Godot_v4.8-stable_win64.exe'
$sha256 = '8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c'
$folder = Join-Path $PSScriptRoot 'godot'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('cqb_godot_' + [guid]::NewGuid().ToString('N'))
try {
    Write-Host '初回の準備: Godot 4.8 を公式の配布元からダウンロードしています。数分かかることがあります...'
    New-Item -ItemType Directory $temp | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile "$temp\godot.zip"
    Expand-Archive "$temp\godot.zip" "$temp\out"
    if ((Get-FileHash "$temp\out\$name" -Algorithm SHA256).Hash -ne $sha256) {
        throw 'ダウンロードしたファイルが想定と違います'
    }
    New-Item -ItemType Directory -Force $folder | Out-Null
    Move-Item "$temp\out\$name" "$folder\$name"
    Write-Host '準備ができました。ゲームを起動します。'
} catch {
    Write-Host "準備に失敗しました: $_"
    Write-Host 'ネットにつながっているか確認して、play.bat をもう一度開いてください。'
    exit 1
} finally {
    if (Test-Path $temp) { Remove-Item -Recurse -Force $temp }
}
