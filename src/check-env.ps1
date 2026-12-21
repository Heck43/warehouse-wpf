<#
.SYNOPSIS
    Проверка и минимальная настройка окружения для разработки и сборки WPF-приложения (.NET 8) на новом ПК.

.DESCRIPTION
    По умолчанию работает в режиме только чтения: проверяет ОС, PowerShell, .NET SDK,
    рантайм WindowsDesktop (для WPF), Git, winget и Visual Studio.
    Ключ -Json выводит структурированный JSON, удобный для разбора ИИ-агентом.
    Ключ -InstallMinimal скачивает и устанавливает минимальный .NET 8 SDK в папку пользователя
    (%LOCALAPPDATA%\Microsoft\dotnet) через официальный скрипт Microsoft (без прав администратора).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1
    powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1 -Json
    powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1 -InstallMinimal
#>
[CmdletBinding()]
param(
    [int]$RequiredMajor = 8,
    [switch]$Json,
    [switch]$InstallMinimal,
    [switch]$AddToUserPath
)

$ErrorActionPreference = 'Stop'

function Get-DotNetCandidates {
    $candidates = @()
    $cmd = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) {
        $candidates += $cmd.Source
    }
    $localDotnet = Join-Path $env:LOCALAPPDATA 'Microsoft\dotnet\dotnet.exe'
    if ((Test-Path $localDotnet) -and ($candidates -notcontains $localDotnet)) {
        $candidates += $localDotnet
    }
    $programFilesDotnet = Join-Path $env:ProgramFiles 'dotnet\dotnet.exe'
    if ((Test-Path $programFilesDotnet) -and ($candidates -notcontains $programFilesDotnet)) {
        $candidates += $programFilesDotnet
    }
    return $candidates
}

function Inspect-Environment {
    $osCaption = (Get-CimInstance Win32_OperatingSystem).Caption
    $isWindowsOs = $env:OS -eq 'Windows_NT'
    $arch = $env:PROCESSOR_ARCHITECTURE
    $psVersion = $PSVersionTable.PSVersion.ToString()

    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    $wingetCmd = Get-Command winget -ErrorAction SilentlyContinue
    $vswherePath = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    $hasVisualStudio = $false
    if (Test-Path $vswherePath) {
        $vsInstall = & $vswherePath -latest -property installationPath 2>$null
        if ($vsInstall) { $hasVisualStudio = $true }
    }

    $dotnetCandidates = @(Get-DotNetCandidates)
    $sdks = @()
    $desktopRuntimes = @()
    $selectedDotnet = $null

    foreach ($exe in $dotnetCandidates) {
        $sdkLines = @(& $exe --list-sdks 2>$null)
        foreach ($line in $sdkLines) {
            if ($line -match '^(\d+\.\d+\.\d+\S*)\s+\[(.+)\]$') {
                $sdks += [PSCustomObject]@{
                    version = $Matches[1]
                    path    = $Matches[2]
                    dotnet  = $exe
                }
            }
        }
        $rtLines = @(& $exe --list-runtimes 2>$null)
        foreach ($line in $rtLines) {
            if ($line -match '^Microsoft\.WindowsDesktop\.App\s+(\d+\.\d+\.\d+\S*)\s+\[(.+)\]$') {
                $desktopRuntimes += [PSCustomObject]@{
                    version = $Matches[1]
                    path    = $Matches[2]
                    dotnet  = $exe
                }
            }
        }
    }

    $requiredSdk = $sdks | Where-Object { $_.version -like "$RequiredMajor.*" } | Select-Object -First 1
    if ($requiredSdk) {
        $selectedDotnet = $requiredSdk.dotnet
    } elseif ($sdks.Count -gt 0) {
        $selectedDotnet = $sdks[0].dotnet
    } elseif ($dotnetCandidates.Count -gt 0) {
        $selectedDotnet = $dotnetCandidates[0]
    }

    $requiredDesktopRt = $desktopRuntimes | Where-Object { $_.version -like "$RequiredMajor.*" } | Select-Object -First 1

    # Для компиляции WPF нужен targeting pack Microsoft.WindowsDesktop.App.Ref
    $hasWpfTargetingPack = $false
    if ($requiredSdk) {
        $sdkRoot = Split-Path -Parent $requiredSdk.dotnet
        $refPath = Join-Path $sdkRoot 'packs\Microsoft.WindowsDesktop.App.Ref'
        if (Test-Path $refPath) {
            $matchingRef = Get-ChildItem -Path $refPath -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like "$RequiredMajor.*" } |
                Select-Object -First 1
            if ($matchingRef) { $hasWpfTargetingPack = $true }
        }
    }

    $missing = @()
    if (-not $isWindowsOs) { $missing += 'Windows OS (WPF поддерживается только на Windows)' }
    if (-not $requiredSdk) { $missing += ".NET $RequiredMajor SDK" }
    if (-not $hasWpfTargetingPack) { $missing += "Microsoft.WindowsDesktop.App.Ref ($RequiredMajor.x) для сборки WPF" }
    if (-not $requiredDesktopRt) { $missing += "Microsoft.WindowsDesktop.App Runtime ($RequiredMajor.x) для запуска WPF" }

    $actions = @()
    if (-not $requiredSdk -or -not $hasWpfTargetingPack -or -not $requiredDesktopRt) {
        if ($wingetCmd) {
            $actions += "winget install Microsoft.DotNet.SDK.$RequiredMajor --exact --source winget"
        }
        $actions += "powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1 -InstallMinimal -AddToUserPath"
    }

    $isReady = ($missing.Count -eq 0)

    return [PSCustomObject]@{
        ready               = $isReady
        requiredMajor       = $RequiredMajor
        os                  = $osCaption
        isWindows           = $isWindowsOs
        architecture        = $arch
        powerShell          = $psVersion
        selectedDotnet      = $selectedDotnet
        sdks                = $sdks
        windowsDesktopRts   = $desktopRuntimes
        hasWpfTargetingPack = $hasWpfTargetingPack
        hasGit              = [bool]$gitCmd
        hasWinget           = [bool]$wingetCmd
        hasVisualStudio     = $hasVisualStudio
        missing             = $missing
        recommendedCommands = $actions
    }
}

if ($InstallMinimal) {
    $installDir = Join-Path $env:LOCALAPPDATA 'Microsoft\dotnet'
    $installerScript = Join-Path $env:TEMP 'dotnet-install.ps1'

    Write-Host "Скачивание официального скрипта установки Microsoft dotnet-install.ps1..." -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri 'https://dot.net/v1/dotnet-install.ps1' -OutFile $installerScript -UseBasicParsing

    Write-Host "Установка минимального .NET $RequiredMajor SDK в $installDir ..." -ForegroundColor Cyan
    & $installerScript -Channel "$RequiredMajor.0" -InstallDir $installDir -NoPath:$false

    if ($AddToUserPath) {
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $parts = @()
        if ($userPath) { $parts = $userPath -split ';' | Where-Object { $_ -ne '' } }
        if ($parts -notcontains $installDir) {
            $newUserPath = (@($installDir) + $parts) -join ';'
            [Environment]::SetEnvironmentVariable('Path', $newUserPath, 'User')
            Write-Host "Путь $installDir добавлен в пользовательский PATH (перезапустите терминал)." -ForegroundColor Green
        }
        [Environment]::SetEnvironmentVariable('DOTNET_ROOT', $installDir, 'User')
        Write-Host "Переменная DOTNET_ROOT установлена: $installDir" -ForegroundColor Green
    }

    $env:DOTNET_ROOT = $installDir
    if (($env:Path -split ';') -notcontains $installDir) {
        $env:Path = "$installDir;$env:Path"
    }
}

$result = Inspect-Environment

if ($Json) {
    $result | ConvertTo-Json -Depth 5
} else {
    Write-Host '=== Проверка окружения WPF (.NET) ===' -ForegroundColor Cyan
    Write-Host "ОС:                 $($result.os) ($($result.architecture))"
    Write-Host "PowerShell:         $($result.powerShell)"
    Write-Host "Git:                $(if ($result.hasGit) { 'OK' } else { 'Не найден' })"
    Write-Host "winget:             $(if ($result.hasWinget) { 'OK' } else { 'Не найден' })"
    Write-Host "Visual Studio:      $(if ($result.hasVisualStudio) { 'Установлена' } else { 'Не найдена (не обязательна для CLI-сборки)' })"
    Write-Host "dotnet:             $(if ($result.selectedDotnet) { $result.selectedDotnet } else { 'Не найден' })"
    Write-Host "WPF Targeting Pack: $(if ($result.hasWpfTargetingPack) { 'OK' } else { 'Отсутствует' })"
    Write-Host ''

    if ($result.sdks.Count -gt 0) {
        Write-Host 'Найденные SDK:'
        foreach ($s in $result.sdks) {
            Write-Host "  - $($s.version) [$($s.path)]"
        }
    } else {
        Write-Host 'Найденные SDK:      Нет' -ForegroundColor Yellow
    }

    if ($result.windowsDesktopRts.Count -gt 0) {
        Write-Host 'Найденные WindowsDesktop Runtime:'
        foreach ($r in $result.windowsDesktopRts) {
            Write-Host "  - $($r.version) [$($r.path)]"
        }
    } else {
        Write-Host 'WindowsDesktop RT:  Нет' -ForegroundColor Yellow
    }

    Write-Host ''
    if ($result.ready) {
        Write-Host "СТАТУС: ГОТОВО к сборке и запуску WPF-приложений на .NET $($result.requiredMajor)." -ForegroundColor Green
    } else {
        Write-Host 'СТАТУС: НЕ ХВАТАЕТ КОМПОНЕНТОВ:' -ForegroundColor Red
        foreach ($m in $result.missing) {
            Write-Host "  - $m" -ForegroundColor Red
        }
        Write-Host ''
        Write-Host 'Рекомендуемые команды для установки:'
        foreach ($cmd in $result.recommendedCommands) {
            Write-Host "  $cmd" -ForegroundColor Yellow
        }
    }
}

if ($result.ready) {
    exit 0
} else {
    exit 1
}
