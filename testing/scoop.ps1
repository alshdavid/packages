# Installs a package from the live Scoop bucket, then removes it. Needs a
# Windows PC with Scoop and Git that doesn't have the package yet.
#
#   testing/scoop.ps1 [package]                    (default: 8zip)
param([string] $Package = '8zip')
$ErrorActionPreference = 'Stop'

$root = if ($env:SCOOP) { $env:SCOOP } else { "$env:USERPROFILE\scoop" }
Write-Host "TESTING: scoop install alshdavid/$Package"

if (Test-Path "$root\apps\$Package") { throw "$Package is already installed" }
if (!(Test-Path "$root\buckets\alshdavid")) {
    scoop bucket add alshdavid https://github.com/alshdavid/mirrors
}

scoop install "alshdavid/$Package"
if (!(Test-Path "$root\apps\$Package\current\install.json")) {
    throw "FAIL: scoop install alshdavid/$Package"
}
scoop uninstall $Package
if (Test-Path "$root\apps\$Package") { throw "FAIL: scoop uninstall $Package" }
Write-Host "PASS: scoop install alshdavid/$Package"
