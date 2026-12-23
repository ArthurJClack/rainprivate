# Rainshadow.exe from Launcher.cs, with the compiler that's part of Windows.
param([string]$Out = "build\launcher\Rainshadow.exe", [string]$Source = "$PSScriptRoot\Launcher.cs")
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$fw = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
& "$fw\csc.exe" /nologo /target:winexe /optimize+ "/out:$Out" "/win32icon:$PSScriptRoot\icon.ico" /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll $Source
if ($LASTEXITCODE -ne 0) { throw "the launcher didn't compile" }
