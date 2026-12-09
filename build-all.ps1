# -*- mode: powershell; coding: utf-8-dos -*-

[CmdletBinding()]
param(
    [string]$ConfigFile = 'config/msys2.conf',
    [string]$WorkRoot
)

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
$script:sBin = $null
$script:sBuildScript = $null
$script:sOriginalEncoding = [Console]::OutputEncoding
$script:sPhase = 'bootstrap'
$script:sStatus = 1

try
{
    & (Join-Path $PSScriptRoot 'install-msys2.ps1') @sBootstrapArgs -InstallDirResult ([ref]$script:sInstall)
    if ( !$sInstall )
    {
        if ( $LASTEXITCODE )
        {
            $script:sStatus = $LASTEXITCODE
        }
        throw 'Bootstrap did not return the validated installation directory.'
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

    & (Join-Path $sBin 'env.exe') -u HOME -u BASH_ENV -u ENV -u SHELLOPTS -u BASHOPTS -u CDPATH MSYSTEM=UCRT64 MSYS2_PATH_TYPE=strict CHERE_INVOKING=1 /usr/bin/bash --login $sBuildScript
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
