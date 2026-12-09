# -*- mode: powershell; coding: utf-8-dos -*-

# Run with Windows PowerShell 5.1; no network or MSYS2 needed.
$ErrorActionPreference='Stop'

# スクリプト共有変数：参照時はスコープ省略、代入・更新時は明示する。
$script:sRepo = $null
$script:sRunner = $null
$script:sFixtures = $null
$script:sUtf8 = $null
$script:sCount = $null
$script:sResult = $null
$script:sUnmanaged = $null
$script:sFile = $null
$script:sOutput = $null
$script:sCache = $null
$script:sLockPath = $null
$script:sHeld = $null
$script:sDestination = $null

$script:sRepo=Split-Path $PSScriptRoot -Parent
$script:sRunner=Join-Path $sRepo 'install-msys2.ps1'
$script:sFixtures=Join-Path $sRepo ('.work/tests/' + [Guid]::NewGuid().ToString( 'N' ))

[IO.Directory]::CreateDirectory( $sFixtures ) | Out-Null
$script:sUtf8=[Text.UTF8Encoding]::new( $false )
$script:sCount=0


function Check( [string]$text,[bool]$success,[string]$override='' )
{
    $file=Join-Path $sFixtures ([Guid]::NewGuid().ToString( 'N' ) + '.conf')

    [IO.File]::WriteAllText( $file,$text,$sUtf8 )
    $arguments=@('-NoProfile','-File',$sRunner,'-ConfigFile',$file,'-ValidateConfig')

    if ( $override )
    {
        $arguments+=@('-WorkRoot',$override)
    }

    $output=& powershell.exe @arguments

    if ( ($LASTEXITCODE -eq 0) -ne $success )
    {
        throw "Unexpected result for fixture $file : $output"
    }

    $script:sCount++
    if ( $success )
    {
        return ($output | ConvertFrom-Json)
    }
}


$script:sResult=Check "# comment`r`nWORK_ROOT=.work/space folder`r`n" $true

if ( $sResult.WorkRoot -ne (Join-Path $sRepo '.work/space folder') )
{
    throw 'Relative path resolution'
}
$script:sResult=Check 'WORK_ROOT=.work/from-config' $true '.work/from-argument'

if ( $sResult.WorkRoot -ne (Join-Path $sRepo '.work/from-argument') )
{
    throw 'Argument precedence'
}
$script:sResult=Check "WORK_ROOT=.work/base`nDOWNLOAD_CACHE_DIR=.work/custom-cache`nMSYS2_INSTALL_DIR=.work/custom-install" $true

if ( $sResult.CacheDir -ne (Join-Path $sRepo '.work/custom-cache') )
{
    throw 'Explicit cache path'
}
Check 'UNKNOWN=1' $false
Check "WORK_ROOT=a`nWORK_ROOT=b" $false
Check 'WORK_ROOT' $false
Check 'MSYS2_ENVIRONMENT=MINGW64' $false
Check 'MSYS2_ARCHIVE_SHA256=bad' $false
Check 'MSYS2_UPDATE_MAX_RESTARTS=-1' $false
Check 'MSYS2_UPDATE_MAX_RESTARTS=101' $false
Check 'MSYS2_ARCHIVE_FILE=../bad.sfx.exe' $false
Check 'MSYS2_ARCHIVE_URL=http://example.invalid/file.sfx.exe' $false
Check 'MSYS2_ARCHIVE_URL=https://user:secret@example.invalid/file.sfx.exe' $false
Check 'WORK_ROOT=.' $false
$script:sResult=Check 'WORK_ROOT=.work/$(Write-Output injected)' $true

if ( $sResult.WorkRoot -notlike '*$(Write-Output injected)' )
{
    throw 'Config evaluated code'
}
# An unmanaged destination must be rejected before any download.
$script:sUnmanaged=Join-Path $sFixtures 'unmanaged'

[IO.Directory]::CreateDirectory( $sUnmanaged ) | Out-Null
$script:sFile=Join-Path $sFixtures 'unmanaged.conf'

[IO.File]::WriteAllText( $sFile,"WORK_ROOT=$sFixtures/host`nMSYS2_INSTALL_DIR=$sUnmanaged",$sUtf8 )
$script:sOutput=& powershell.exe -NoProfile -File $sRunner -ConfigFile $sFile

if ( $LASTEXITCODE -eq 0 -or ($sOutput -join "`n") -notmatch 'unmanaged' )
{
    throw 'Unmanaged destination accepted'
}
Write-Host "PASS: $sCount config cases and unmanaged-directory rejection"
# A pinned cached archive must fail before SFX execution when its digest differs.
$script:sCache=Join-Path $sFixtures 'cache'

[IO.Directory]::CreateDirectory( $sCache ) | Out-Null
[IO.File]::WriteAllText( (Join-Path $sCache 'test.sfx.exe'),'not executable',$sUtf8 )
$script:sFile=Join-Path $sFixtures 'hash.conf'

[IO.File]::WriteAllText( $sFile,("WORK_ROOT=$sFixtures/hash-work`nDOWNLOAD_CACHE_DIR=$sCache`nMSYS2_ARCHIVE_FILE=test.sfx.exe`nMSYS2_ARCHIVE_SHA256=" + ('a' * 64)),$sUtf8 )
$script:sOutput=& powershell.exe -NoProfile -File $sRunner -ConfigFile $sFile

if ( $LASTEXITCODE -eq 0 -or ($sOutput -join "`n") -notmatch 'SHA-256 mismatch' )
{
    throw 'Hash mismatch accepted'
}
# Holding the same native lock must reject a concurrent invocation.
$script:sLockPath=Join-Path $sFixtures 'hash-work/state/bootstrap.lock'
$script:sHeld=[IO.File]::Open( $sLockPath,'OpenOrCreate','ReadWrite','None' )

try
{
    $script:sOutput=& powershell.exe -NoProfile -File $sRunner -ConfigFile $sFile

    if ( $LASTEXITCODE -eq 0 )
    {
        throw 'Concurrent invocation accepted'
    }
}
finally
{
    $sHeld.Dispose()
}
Write-Host 'PASS: SHA mismatch and concurrent invocation rejected'
# Different work roots must still share a lock on the same installation destination.
$script:sDestination=Join-Path $sFixtures 'hash-work/msys64'
$script:sHeld=[IO.File]::Open( ($sDestination + '.bootstrap.lock'),'OpenOrCreate','ReadWrite','None' )

try
{
    $script:sFile=Join-Path $sFixtures 'destination-lock.conf'

    [IO.File]::WriteAllText( $sFile,"WORK_ROOT=$sFixtures/other-work`nMSYS2_INSTALL_DIR=$sDestination",$sUtf8 )
    $script:sOutput=& powershell.exe -NoProfile -File $sRunner -ConfigFile $sFile

    if ( $LASTEXITCODE -eq 0 -or ($sOutput -join "`n") -notmatch 'msys64\.bootstrap\.lock' )
    {
        throw 'Shared destination lock not enforced'
    }
}
finally
{
    $sHeld.Dispose()
}
Write-Host 'PASS: shared installation lock across work roots'
