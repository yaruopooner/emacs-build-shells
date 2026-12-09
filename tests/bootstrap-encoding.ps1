# -*- mode: powershell; coding: utf-8-dos -*-

# Run with Windows PowerShell 5.1. Uses Bash only; no updates or downloads.
param( [Parameter(Mandatory=$true)][string]$BashPath )

$ErrorActionPreference='Stop'

# スクリプト共有変数：参照時はスコープ省略、代入・更新時は明示する。
$script:sRepo = $null
$script:sBash = $null
$script:sBashPath = $BashPath
$script:sCygpath = $null
$script:sFixture = $null
$script:sTokens = $null
$script:sErrors = $null
$script:sAst = $null
$script:sName = $null
$script:sFn = $null
$script:sJapanese = $null
$script:sUtf8 = $null
$script:sShellFile = $null
$script:sShell = $null
$script:sWorker = $null
$script:sUnixRepo = $null
$script:sUnixState = $null
$script:sRunId = $null
$script:sStatusFile = $null
$script:sOriginalEncoding = $null
$script:sSaved = $null
$script:sCodePage = $null
$script:sStage = $null
$script:sEntryPoint = $null
$script:sLogFile = $null
$script:sExpectedExit = $null
$script:sWorkerExit = $null
$script:sText = $null
$script:sStream = $null
$script:sThrown = $null

$script:sRepo=Split-Path $PSScriptRoot -Parent
$script:sBash=(Resolve-Path -LiteralPath $sBashPath).Path
$script:sCygpath=Join-Path (Split-Path $sBash -Parent) 'cygpath.exe'
$script:sFixture=Join-Path $sRepo ('.work/encoding-test/' + [Guid]::NewGuid().ToString( 'N' ))

[IO.Directory]::CreateDirectory( $sFixture ) | Out-Null
$script:sTokens=$null; $script:sErrors=$null
$script:sAst=[Management.Automation.Language.Parser]::ParseFile( (Join-Path $sRepo 'install-msys2.ps1'),[ref]$script:sTokens,[ref]$script:sErrors )

if ( $sErrors.Count )
{
    throw 'Host syntax errors'
}
foreach ( $script:sName in @('Log','Run-Worker') )
{
    $script:sFn=$sAst.Find( { param( $n ) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $sName },$true )

    Invoke-Expression $sFn.Extent.Text
}


# Process discovery is irrelevant to the encoding test and is isolated here.
function Assert-Idle
{
}


$script:sJapanese=-join ([char[]]@(0x8b66,0x544a,0xff1a,0x65e5,0x672c,0x8a9e))
$script:sUtf8=[Text.UTF8Encoding]::new( $false,$true )
$script:sShellFile=Join-Path $sFixture 'output.sh'
$script:sShell="#!/usr/bin/env bash`nprintf '%s\n' '$sJapanese stdout'`nprintf '%s\n' '$sJapanese stderr' >&2`n" + '[[ $1 != failure ]] || exit 7' + "`n"

[IO.File]::WriteAllText( $sShellFile,$sShell,$sUtf8 )
$script:sWorker=& $sCygpath -u $sShellFile

if ( $LASTEXITCODE )
{
    throw 'Path conversion failed'
}
$script:sUnixRepo='unused'; $script:sUnixState='unused'; $script:sRunId='encoding-test'
$script:sStatusFile=Join-Path $sFixture 'status'
$script:sOriginalEncoding=[Console]::OutputEncoding
$script:sSaved=@{}

foreach ( $script:sName in @('MSYSTEM','MSYS2_PATH_TYPE','CHERE_INVOKING','HOME','BASH_ENV','ENV') )
{
    $script:sSaved[$script:sName]=[Environment]::GetEnvironmentVariable( $sName,'Process' )

    [Environment]::SetEnvironmentVariable( $sName,$null,'Process' )
}
try
{
    $env:MSYSTEM='UCRT64'; $env:MSYS2_PATH_TYPE='strict'; $env:CHERE_INVOKING='1'

    foreach ( $script:sCodePage in @(932,65001) )
    {
        foreach ( $script:sStage in @('success','failure') )
        {
            $script:sEntryPoint='EncodingTest'
            $script:sLogFile=Join-Path $sFixture "$sCodePage-$sStage.log"
            [Console]::OutputEncoding=[Text.Encoding]::GetEncoding( $sCodePage )

            Run-Worker $sStage
            if ( [Console]::OutputEncoding.CodePage -ne $sCodePage )
            {
                throw 'Console encoding not restored'
            }
            $script:sExpectedExit=if ( $sStage -eq 'failure' )
            {
                7
            }
            else
            {
                0
            }

            if ( $sWorkerExit -ne $sExpectedExit )
            {
                throw 'Native exit code changed'
            }
            $script:sText=$sUtf8.GetString( [IO.File]::ReadAllBytes( $sLogFile ) )

            foreach ( $script:sStream in @('stdout','stderr') )
            {
                if ( !$sText.Contains( "$sJapanese $sStream" ) )
                {
                    throw "Corrupt $sStream for initial code page $sCodePage"
                }
            }
        }
    }
    # Also restore the encoding when the logging pipeline throws.
    [Console]::OutputEncoding=[Text.Encoding]::GetEncoding( 932 )


    function Log( $message )
    {
        if ( $message -like '*stdout*' )
        {
            throw 'Injected log failure'
        }
    }


    $script:sThrown=$false

    try
    {
        Run-Worker success
    }
    catch
    {
        $script:sThrown=$true
    }
    if ( !$sThrown -or [Console]::OutputEncoding.CodePage -ne 932 )
    {
        throw 'Exception cleanup failed'
    }
}
finally
{
    [Console]::OutputEncoding=$sOriginalEncoding

    foreach ( $script:sName in $sSaved.Keys )
    {
        [Environment]::SetEnvironmentVariable( $sName,$sSaved[$sName],'Process' )
    }
}
Write-Host 'PASS: UTF-8 stdout/stderr, CP932/UTF-8 hosts, native exit codes, encoding restoration'
