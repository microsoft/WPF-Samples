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
        'net8.0-windows',
        'net9.0-windows',
        'net10.0-windows',
        'net11.0-windows'
    )

    if ($SdkVersion -notmatch '^\s*(\d+)\.(\d+)') {
        return ""
    }

    $tfm = "net$($Matches[1]).$($Matches[2])-windows"
    if ($WellKnownTFMs -icontains $tfm) {
        return $tfm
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

Function Get-VsWhere {
    $RepoRoot = Split-Path $PSScriptRoot -Parent
    $vsWhereVersion = '3.1.7'
    $globalJsonPath = Join-Path $RepoRoot 'global.json'
    if (Test-Path $globalJsonPath) {
        $vsWhereFromJson = (Get-Content $globalJsonPath -Raw | ConvertFrom-Json).tools.vswhere
        if ($vsWhereFromJson) {
            $vsWhereVersion = $vsWhereFromJson
        }
    }
    $vsWhereDir = Join-Path (Join-Path (Join-Path $RepoRoot 'artifacts') 'tools') "vswhere\$vsWhereVersion"
    $VsWhere = Join-Path $vsWhereDir 'vswhere.exe'

    if (-not (Test-Path $VsWhere)) {
        New-Item -ItemType Directory -Path $vsWhereDir -Force | Out-Null
        Write-Host "Downloading vswhere $vsWhereVersion"
        $ProgressPreference = 'SilentlyContinue'
        try {
            Invoke-WebRequest "https://netcorenativeassets.blob.core.windows.net/resource-packages/external/windows/vswhere/$vsWhereVersion/vswhere.exe" -UseBasicParsing -OutFile $VsWhere
        } catch {
            Write-Warning "Failed to download vswhere: $($_.Exception.Message)"
            Remove-Item $VsWhere -Force -ErrorAction SilentlyContinue
        }
    }

    if (Test-Path $VsWhere) {
        return $VsWhere
    }

    Write-Warning "Cannot find vswhere"
    return $null
}

Function Start-VsDevCmd {
    $VsWhere = Get-VsWhere
    if (-not $VsWhere) {
        Write-Error "vswhere is required to locate Visual Studio for -UseMsBuild" -ErrorAction Stop
    }
    $installationPath = & $VsWhere -prerelease -latest -property installationPath
    if ($installationPath -and (test-path "$installationPath\Common7\Tools\vsdevcmd.bat")) {
        & "${env:COMSPEC}" /s /c "`"$installationPath\Common7\Tools\vsdevcmd.bat`" -no_logo && set" | foreach-object {
            $name, $value = $_ -split '=', 2
            Write-Verbose "Setting env:$name=$value"
            if ($name -and $value) {
                set-content env:\"$name" "$value"
            }
        }
    }
}
