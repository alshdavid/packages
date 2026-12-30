# Installs, runs and removes generated manifests, and copies those that work to
# another folder. Only for throwaway machines: it installs Scoop.
#
#   test-manifests.ps1 <generated dir> <new dir for passed> <name>...
param(
    [Parameter(Mandatory)] [string] $Generated,
    [Parameter(Mandatory)] [string] $Passed,
    [Parameter(Mandatory, ValueFromRemainingArguments)] [string[]] $Names
)
$ErrorActionPreference = 'Stop'

if ($env:CI -ne 'true') {
    throw 'This installs Scoop and packages. Set CI=true on a throwaway machine.'
}

$Generated = (Resolve-Path $Generated).Path
$PassedBucket = (New-Item -ItemType Directory -Force (Join-Path $Passed 'bucket')).FullName
$packages = Get-Content "$PSScriptRoot/../../packaging/packages.json" -Raw | ConvertFrom-Json
$temp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$work = (New-Item -ItemType Directory (Join-Path $temp "scoop-$PID")).FullName

$env:SCOOP = Join-Path $work 'scoop'
Invoke-RestMethod https://get.scoop.sh -OutFile "$work/install.ps1"
& "$work/install.ps1" -ScoopDir $env:SCOOP -RunAsAdmin
$env:PATH = "$env:SCOOP\shims;$env:PATH"

# GitHub's machines set this, which overrides the folder our Node.js packages use
Remove-Item Env:npm_config_prefix -ErrorAction Ignore

# Runs in this process, so that changes to PATH reach the tests
function Invoke-Scoop {
    $ErrorActionPreference = 'Continue'
    & "$env:SCOOP\shims\scoop.ps1" @args *>&1 | Out-Host
}

# Scoop clones buckets from a Git repo
$bucket = Join-Path $work 'alshdavid/packages'
Copy-Item $Generated $bucket -Recurse -Force
git -C $bucket init -q -b main
git -C $bucket add .
git -C $bucket -c user.name=ci -c user.email=ci@localhost commit -qm Generated
if ($LASTEXITCODE -ne 0) { throw 'Could not create the bucket' }
Invoke-Scoop bucket add alshdavid "file:///$($bucket.Replace('\', '/'))"
if (!(Test-Path "$env:SCOOP\buckets\alshdavid\bucket")) { throw 'Could not add the bucket' }

function Test-Manifest([string] $Name) {
    $package = $packages | Where-Object { $_.name -eq $Name -or $_.scoop.name -eq $Name }
    $test = if ($package.scoop.test) { $package.scoop.test } else { $package.test }
    $app = "$env:SCOOP\apps\$Name"

    Invoke-Scoop install "alshdavid/$Name"
    # Scoop doesn't always fail with an exit code
    if (!(Test-Path "$app\current")) { throw 'Not installed' }

    # The machine may have its own copy of the tool
    $command = ($test -split ' ')[0]
    $source = (Get-Command $command).Source
    if (!$source.StartsWith($env:SCOOP, 'OrdinalIgnoreCase')) { throw "$command runs $source" }

    $folder = New-Item -ItemType Directory (Join-Path $work "test-$Name")
    Push-Location $folder
    try {
        $global:LASTEXITCODE = 0
        Invoke-Expression $test | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Test failed with exit code $LASTEXITCODE" }
    } finally {
        Pop-Location
    }

    Invoke-Scoop uninstall $Name
    if (Test-Path $app) { throw 'Not uninstalled' }
}

$failed = @()
foreach ($name in $Names) {
    Write-Host "::group::$name"
    try {
        Test-Manifest $name
        Copy-Item "$Generated/bucket/$name.json" $PassedBucket
        $result = "PASS: $name"
    } catch {
        Write-Host $_
        $failed += $name
        $result = "FAIL: $name"
        # Don't let its commands reach the next test
        Invoke-Scoop uninstall $name
    }
    Write-Host '::endgroup::'
    Write-Host $result
}

if ($failed) {
    Write-Host "FAILED: $($failed -join ' ')"
    exit 1
}
exit 0
