<#
.SYNOPSIS
    Helper functions shared by build.ps1 and EnsureGlobalJsonSdk.ps1.
.DESCRIPTION
    This file is meant to be dot-sourced:  . (Join-Path $PSScriptRoot 'common.ps1')
#>

Function Get-Tfm {
    param(
        [string]$SdkVersion
    )

    $WellKnownTFMs = @(
        'netcoreapp1.0',
        'netcoreapp1.1',
        'netcoreapp2.0',
        'netcoreapp2.1',
        'netcoreapp2.2',
        'netcoreapp3.0',
        'netcoreapp3.1',
        'net6.0-windows',
        'net7.0-windows',
        'net8.0-windows',
        'net9.0-windows',
        'net10.0-windows'
    )

    if ($SdkVersion -notmatch '^\s*(\d+)\.(\d+)') {
        return ""
    }
    $majorMinor = "$($Matches[1]).$($Matches[2])"

    foreach ($tfm in @("netcoreapp$majorMinor", "net$majorMinor-windows")) {
        if ($WellKnownTFMs -icontains $tfm) {
            return $tfm
        }
    }

    return ""
}

function Add-EnvPath {
    param(
        [string]$path, 
        [switch]$prepend = $false,
        [switch]$emitAzPipelineLogCommand = $false 
    )

    [string]$envPath = $env:Path.ToLowerInvariant()
    if (-not $path.EndsWith('\')) {
        $path += '\'
    }
    $lowerPath = $path.ToLowerInvariant()

    <# 
        Remove any previous instance of $path from 
        $env:Path 

        Try from longest to shortest possible combination
    #>
    if ($envPath.Contains("$lowerPath;")) {                                      <# path\to\dir\; #>
        $envPath = $envPath.Replace("$lowerPath;", '')
    } elseif ($envPath.Contains($lowerPath)) {                                   <# path\to\dir\  #>
        $envPath = $envPath.Replace($lowerPath, '')
    } elseif ($envPath.Contains($lowerPath.TrimEnd('\') + ";")) {                <# path\to\dir;  #>
        $envPath = $envPath.Replace($lowerPath.TrimEnd('\') + ";", '')
    } elseif ($envPath.Contains($lowerPath.TrimEnd('\'))) {                      <# path\to\dir   #>
        $envPath = $envPath.Replace($lowerPath.TrimEnd('\'), '')
    }

    if ($prepend) {
        $envPath = "$path;" + $envPath
    } else {
        $envPath += ";$path"
    }

    $env:Path = $envPath

    if ($emitAzPipelineLogCommand) {
        if ($prepend) {
            Write-Host "##vso[task.prependpath]$path"
        } else {
            Write-Host "##vso[task.setvariable variable=PATH]$envPath"
        }
    }

    Write-Verbose "Added $path to PATH variable"
}
