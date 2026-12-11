# -*- mode: powershell; coding: utf-8-dos -*-

[CmdletBinding()]
param(
    [string]$ConfigFile = 'config/msys2.conf',
    [string]$WorkRoot,
    [switch]$Help
)

$script:sHelp = $Help
if ( $sHelp )
{
    Write-Output @'
Usage: .\build-all.ps1 [-ConfigFile FILE] [-WorkRoot DIR] [-Help]
Set up MSYS2 UCRT64, then build and package Emacs.

Options:
  -ConfigFile FILE    Read MSYS2 settings from FILE (default: config/msys2.conf).
  -WorkRoot DIR       Override WORK_ROOT for setup, build output, and logs.
  -Help               Show this help and exit.

Examples:
  .\build-all.ps1
  .\build-all.ps1 -ConfigFile 'config/local.conf' -WorkRoot '.work/custom work'
'@
    exit 0
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:sConfigFile = $ConfigFile
$script:sBootstrapArgs = @{
    ConfigFile = $sConfigFile
}
if ( $PSBoundParameters.ContainsKey( 'WorkRoot' ) )
{
    $script:sBootstrapArgs.WorkRoot = $WorkRoot
}
$script:sInstall = $null
$script:sWork = $null
$script:sBuildWork = $null
$script:sBin = $null
$script:sBuildScript = $null
$script:sOriginalEncoding = [Console]::OutputEncoding
$script:sPhase = 'bootstrap'
$script:sStatus = 1

try
{
    & (Join-Path $PSScriptRoot 'install-msys2.ps1') @sBootstrapArgs -InstallDirResult ([ref]$script:sInstall) -WorkRootResult ([ref]$script:sWork)
    if ( !$sInstall -or !$sWork )
    {
        if ( $LASTEXITCODE )
        {
            $script:sStatus = $LASTEXITCODE
        }
        throw 'Bootstrap did not return the validated installation and work directories.'
    }

    $script:sPhase = 'emacs-build'
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new( $false )
    $script:sBin = Join-Path $sInstall 'usr/bin'
    $script:sBuildScript = & (Join-Path $sBin 'cygpath.exe') -u (Join-Path $PSScriptRoot 'build-shells/build-emacs.sh')
    if ( $LASTEXITCODE )
    {
        $script:sStatus = $LASTEXITCODE
        throw 'Build script path conversion failed.'
    }

    $script:sBuildWork = & (Join-Path $sBin 'cygpath.exe') -u $sWork
    if ( $LASTEXITCODE )
    {
        $script:sStatus = $LASTEXITCODE
        throw 'Work root path conversion failed.'
    }

    & (Join-Path $sBin 'env.exe') -u HOME -u BASH_ENV -u ENV -u SHELLOPTS -u BASHOPTS -u CDPATH MSYSTEM=UCRT64 MSYS2_PATH_TYPE=strict CHERE_INVOKING=1 /usr/bin/bash --login $sBuildScript --work-root $sBuildWork
    if ( $LASTEXITCODE )
    {
        $script:sStatus = $LASTEXITCODE
        throw 'Build script failed.'
    }
}
catch
{
    [Console]::Error.WriteLine( "FAILED: $sPhase (exit $sStatus). $($_.Exception.Message)" )
    exit $sStatus
}
finally
{
    [Console]::OutputEncoding = $sOriginalEncoding
}
exit 0
