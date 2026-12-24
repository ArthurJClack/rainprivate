# RainshadowServer.exe, with the compiler that's part of Windows.
param([string]$Out = "build\launcher\RainshadowServer.exe")
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$fw = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$launcher = "$PSScriptRoot\..\launcher"
& "$fw\csc.exe" /nologo /target:winexe /optimize+ "/out:$Out" /main:Server "/win32icon:$launcher\icon.ico" /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.ServiceProcess.dll "$PSScriptRoot\Server.cs" "$launcher\Launcher.cs"
if ($LASTEXITCODE -ne 0) { throw "the server program didn't compile" }
