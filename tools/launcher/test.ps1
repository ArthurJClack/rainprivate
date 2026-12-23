# Runs the real Rainshadow.exe against a made-up feed on disk: install, update, broken download, no internet, new launcher.
#   tools/launcher/test.ps1 <Rainshadow.exe> <exported game folder>
param([string]$Exe, [string]$Game)
$ErrorActionPreference = "Stop"
$root = Join-Path ([IO.Path]::GetTempPath()) "rainshadow-test"
if (Test-Path $root) { Remove-Item -Recurse -Force $root }
New-Item -ItemType Directory $root | Out-Null
$here = $PSScriptRoot
$app = "$root\Rainshadow.exe"
Copy-Item $Exe $app
$env:RAINSHADOW_HOME = "$root\home"
$env:RAINSHADOW_QUIET = "1"
$log = "$root\home\launcher.log"

function Feed($n, $folder, $launcher = $Exe) {
    $out = "$root\feed$n"
    $url = ([Uri]$out).AbsoluteUri
    python "$here\package.py" $n $url $folder $launcher $out
    if ($LASTEXITCODE -ne 0) { throw "package.py failed" }
    $env:RAINSHADOW_FEED = "$url/manifest.json"
}
function Play($want = 0) {
    if (Test-Path $log) { Remove-Item $log }
    $p = Start-Process $app -ArgumentList "--headless -- --check" -PassThru -Wait
    $said = Get-Content $log -Raw
    Write-Host $said
    if ($p.ExitCode -ne $want) { throw "exit code $($p.ExitCode), wanted $want" }
    return $said
}
function Need($ok, $what) { if (-not $ok) { throw "FAIL: $what" }; Write-Host "ok    $what" }

$env:RAINSHADOW_FEED = "file:///$root/nothing/manifest.json"
$s = Play 1
Need ($s -match "Couldn't download the game") "no internet and nothing installed says so"

Feed 1 $Game
$s = Play
Need ($s -match "installed build 1" -and $s -match "starting .*\\1") "first run installs and plays"
$s = Play
Need ($s -notmatch "downloading") "second run downloads nothing"

# A new pck with the same engine, which is what nearly every update is.
$next = "$root\next"
Copy-Item -Recurse $Game $next
# An exported .pck still opens with bytes after its end.
$f = [IO.File]::OpenWrite((Get-ChildItem "$next\*.pck").FullName); $f.Seek(0, "End") | Out-Null; $f.WriteByte(0); $f.Close()
Feed 2 $next
$s = Play
Need ($s -match "installed build 2" -and $s -match "downloading .*pck" -and $s -notmatch "downloading .*exe") "an update downloads only what changed"
Need (-not (Test-Path "$root\home\builds\1")) "the old build is gone"

Feed 3 $Game
$bad = "$root\feed3\Rainshadow-game.pck.gz"
Copy-Item "$root\feed3\Rainshadow.exe.gz" $bad -Force
$s = Play
Need ($s -match "didn't download right" -and $s -match "starting .*\\2") "a broken download keeps the old build"

$env:RAINSHADOW_FEED = "file:///$root/nothing/manifest.json"
$s = Play
Need ($s -match "update failed" -and $s -match "starting .*\\2") "no internet plays what's there"

# A launcher with a higher version replaces the one on disk.
$cs = "$root\Launcher.cs"
(Get-Content "$here\Launcher.cs" -Raw) -replace "const int Version = \d+;", "const int Version = 99;" | Set-Content $cs
& "$here\build.ps1" -Out "$root\new\Rainshadow.exe" -Source $cs
Feed 4 $next "$root\new\Rainshadow.exe"
$m = Get-Content "$root\feed4\manifest.json" -Raw | ConvertFrom-Json
$m.launcher.version = 99
$m | ConvertTo-Json -Depth 5 | Set-Content "$root\feed4\manifest.json"
Remove-Item $log
Start-Process $app -ArgumentList "--headless -- --check" -Wait
$end = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $end -and -not ((Get-Content $log -Raw) -match "starting .*\\4")) { Start-Sleep 1 }
$s = Get-Content $log -Raw
Write-Host $s
Need ($s -match "launcher replaced" -and $s -match "installed build 4" -and $s -match "starting .*\\4") "a new launcher takes over and carries on"
Need ((Get-FileHash $app).Hash -eq (Get-FileHash "$root\new\Rainshadow.exe").Hash) "the .exe on disk is the new one"
Write-Host "LAUNCHER TEST: PASS"
exit 0
