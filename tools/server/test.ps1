# RainshadowServer.exe with the real game: runs the world, moves it to a new build, then does the same as a Windows service.
# Needs an administrator, for the service. Meant for the release workflow's machine, not for one with a world on it.
#   tools/server/test.ps1 <RainshadowServer.exe> <Rainshadow.exe> <exported game folder>
param([string]$Exe, [string]$Launcher, [string]$Game)
$ErrorActionPreference = "Stop"
if (Get-Service RainshadowServer -ErrorAction SilentlyContinue) { throw "there is a server on this machine already" }
$root = "C:\rainshadow-server-test"
if (Test-Path $root) { Remove-Item -Recurse -Force $root }
New-Item -ItemType Directory $root | Out-Null
$Exe = (Resolve-Path $Exe).Path

function Feed($n, $folder) {
    $out = "$root\feed"
    if (Test-Path $out) { Remove-Item -Recurse -Force $out }
    $url = ([Uri]$out).AbsoluteUri
    python "$PSScriptRoot\..\launcher\package.py" $n $url $folder $Launcher $out | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "package.py failed" }
    return "$url/manifest.json"
}
function Order($line) {
    $f = "$root\answer.txt"
    if (Test-Path $f) { Remove-Item $f }
    $p = Start-Process $Exe -ArgumentList "order", "`"$line`"", $f -PassThru -Wait
    if (Test-Path $f) { return (Get-Content $f -Raw) } else { return "" }
}
function Until($what, $s, $test) {
    $end = (Get-Date).AddSeconds($s)
    while ((Get-Date) -lt $end) { if (& $test) { Write-Host "ok    $what"; return }; Start-Sleep 2 }
    Get-ChildItem $env:RAINSHADOW_SERVER_HOME -Recurse -Filter *.log -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "--- $($_.FullName)"; Get-Content $_.FullName -Tail 40 | Out-Host }
    throw "FAIL: $what"
}

$env:RAINSHADOW_SERVER_HOME = "$root\home"
$env:RAINSHADOW_FEED = Feed 1 $Game
$env:RAINSHADOW_LOOK = "5"
$p = Start-Process $Exe -ArgumentList "run" -PassThru
Until "the world comes up" 480 { (Order "who") -match "^0 of" }
Write-Host (Order "stats")
$world = Get-Process Rainshadow-game
if ($world.PriorityClass -ne "BelowNormal") { throw "FAIL: it runs at $($world.PriorityClass)" }
Until "it writes to disk" 30 { (Order "stats") -match "journal [1-9]\d* rounds, [1-9]" }
$world.Kill()
Until "killed, it comes back" 60 { (Order "log") -match "the world as of day" }
$first = (Get-Process Rainshadow-game).Id
Feed 2 $Game | Out-Null
Until "a new build is taken in, and nobody has to do a thing" 120 { (Test-Path "$root\home\builds\2") -and ((Get-Content "$root\home\launcher.log" -Raw) -match "build 2 runs") -and (Order "who") -match "^0 of" }
Order "stop" | Out-Null
if (-not $p.WaitForExit(60000)) { throw "FAIL: it doesn't stop" }
if ($p.ExitCode -ne 0) { throw "FAIL: it stopped with $($p.ExitCode)" }
Write-Host "ok    it stops when told"

# As a service, where it really lives. A service doesn't see our environment: the feed goes in the file for that.
$env:RAINSHADOW_SERVER_HOME = ""
$env:RAINSHADOW_FEED = ""
$there = "$env:ProgramData\RainshadowServer"
New-Item -ItemType Directory -Force $there | Out-Null
[IO.File]::WriteAllText("$there\feed.txt", ([Uri]"$root\feed").AbsoluteUri + "/manifest.json")
$env:RAINSHADOW_SERVER_HOME = $there
$i = Start-Process $Exe -ArgumentList "install" -PassThru
if (-not $i.WaitForExit(120000)) { $i.Kill(); Get-Content "$there\launcher.log" -ErrorAction SilentlyContinue | Out-Host; throw "FAIL: installing hangs" }
if ($i.ExitCode -ne 0) { Get-Content "$there\launcher.log" -ErrorAction SilentlyContinue | Out-Host; throw "FAIL: installing ended with $($i.ExitCode)" }
Until "the service runs the world" 240 { (Order "who") -match "^0 of" }
$w = Get-CimInstance Win32_Process -Filter "Name='Rainshadow-game.exe'"
$who = (Invoke-CimMethod -InputObject $w -MethodName GetOwner).User
if ($who -ne "LOCAL SERVICE") { throw "FAIL: it runs as $who" }
Write-Host "ok    as $who"
$r = Start-Process $Exe -ArgumentList "remove" -PassThru
if (-not $r.WaitForExit(120000)) { $r.Kill(); throw "FAIL: removing hangs" }
if ($r.ExitCode -ne 0 -or (Get-Service RainshadowServer -ErrorAction SilentlyContinue)) { throw "FAIL: it is still there" }
if (Get-Process Rainshadow-game -ErrorAction SilentlyContinue) { throw "FAIL: the world still runs" }
if (-not (Get-ChildItem "$there\world\world\*.snap")) { throw "FAIL: the world is gone with it" }
Write-Host "SERVER PROGRAM TEST: PASS"
exit 0
