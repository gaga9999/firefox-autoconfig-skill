#Requires -Version 5.1
<#
  install.ps1 — installiert das "persist-exceptions"-Widget in Firefox.

  Schreibt zwei Dateien in den Firefox-Installationsordner (dafür ist eine
  UAC-Bestätigung nötig):
    <Firefox>\defaults\pref\autoconfig.js     (schaltet Autoconfig ein)
    <Firefox>\firefox-persist.cfg             (das eigentliche Skript)

  Aufruf:  powershell -ExecutionPolicy Bypass -File .\install.ps1
#>
[CmdletBinding()]
param([switch]$Elevated)

$ErrorActionPreference = 'Stop'
$SourceDir = $PSScriptRoot

function Get-Elevated {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  return ([Security.Principal.WindowsPrincipal]$id).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-FirefoxDir {
  $candidates = @()
  foreach ($view in @('HKLM:\SOFTWARE\Mozilla\Mozilla Firefox', 'HKLM:\SOFTWARE\WOW6432Node\Mozilla\Mozilla Firefox')) {
    if (Test-Path $view) {
      $ver = (Get-ItemProperty $view).CurrentVersion
      if ($ver) {
        $main = Join-Path $view "$ver\Main"
        if (Test-Path $main) { $candidates += (Get-ItemProperty $main).'Install Directory' }
      }
    }
  }
  $candidates += 'C:\Program Files\Mozilla Firefox'
  $candidates += 'C:\Program Files (x86)\Mozilla Firefox'
  foreach ($c in $candidates) {
    if ($c -and (Test-Path (Join-Path $c 'firefox.exe'))) {
      return (Resolve-Path $c).Path.TrimEnd('\')
    }
  }
  throw 'Firefox-Installationsordner nicht gefunden.'
}

if (-not (Get-Elevated)) {
  Write-Host 'Starte mit Administratorrechten (UAC-Dialog bestaetigen) ...'
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Elevated')
  Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
  return
}

$firefoxDir = Get-FirefoxDir
$prefDir = Join-Path $firefoxDir 'defaults\pref'
$prefFile = Join-Path $prefDir 'autoconfig.js'
$cfgFile = Join-Path $firefoxDir 'firefox-persist.cfg'
$cfgSource = Join-Path $SourceDir 'firefox-persist.cfg'
$prefSource = Join-Path $SourceDir 'autoconfig.js'

if (-not (Test-Path $cfgSource)) { throw "Quelldatei fehlt: $cfgSource" }
if (-not (Test-Path $prefSource)) { throw "Quelldatei fehlt: $prefSource" }

"Firefox: $firefoxDir"

# Sicherung einer fremden, bereits vorhandenen autoconfig.js
if (Test-Path $prefFile) {
  $existing = Get-Content $prefFile -Raw
  if ($existing -notmatch 'firefox-persist\.cfg') {
    $backup = "$prefFile.before-persist-exceptions"
    if (-not (Test-Path $backup)) {
      Copy-Item $prefFile $backup
      "Fremde autoconfig.js gesichert nach: $backup"
      Write-Warning 'Es gab bereits eine autoconfig.js. Sie wurde gesichert und ueberschrieben.'
    }
  }
}

New-Item -ItemType Directory -Force -Path $prefDir | Out-Null
Copy-Item $prefSource $prefFile -Force
Copy-Item $cfgSource $cfgFile -Force

"geschrieben: $prefFile"
"geschrieben: $cfgFile"
''
'Fertig. Firefox neu starten, dann erscheint der Button in der Symbolleiste.'
'Ist er nicht sichtbar: Menue > Weitere Werkzeuge > Symbolleiste anpassen,'
'und das Symbol "Beim Beenden behalten" in die Symbolleiste ziehen.'
