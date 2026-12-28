#Requires -Version 5.1
<#
  uninstall.ps1 — entfernt das "persist-exceptions"-Widget wieder.
  Die gesetzten Ausnahmen in Firefox bleiben erhalten.
#>
[CmdletBinding()]
param([switch]$Elevated)

$ErrorActionPreference = 'Stop'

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
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Elevated')
  Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
  return
}

$firefoxDir = Get-FirefoxDir
$prefFile = Join-Path $firefoxDir 'defaults\pref\autoconfig.js'
$cfgFile = Join-Path $firefoxDir 'firefox-persist.cfg'
$backup = "$prefFile.before-persist-exceptions"

if (Test-Path $cfgFile) { Remove-Item $cfgFile -Force; "entfernt: $cfgFile" }

if (Test-Path $prefFile) {
  if ((Get-Content $prefFile -Raw) -match 'firefox-persist\.cfg') {
    if (Test-Path $backup) {
      Move-Item $backup $prefFile -Force
      "autoconfig.js wiederhergestellt aus Sicherung"
    } else {
      Remove-Item $prefFile -Force
      "entfernt: $prefFile"
    }
  } else {
    'autoconfig.js gehoert nicht zu persist-exceptions - unveraendert gelassen.'
  }
}
''
'Deinstalliert. Firefox neu starten, damit der Button verschwindet.'
