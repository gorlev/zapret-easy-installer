<#
    End-to-end test of install_zapret.ps1 on a real Windows machine (Windows PowerShell 5.1, administrator).
    It installs and removes services and C:\zapret-test, so run it only on a throwaway machine.
#>
param([ValidateSet('1', '2')][string]$Flavor = '1')

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$dir = 'C:\zapret-test'
$service = @{ '1' = 'zapret'; '2' = 'zapret2' }[$Flavor]
$exe = @{ '1' = 'winws.exe'; '2' = 'winws2.exe' }[$Flavor]
$script:failed = 0

function Check([string]$name, [bool]$passed) {
    if ($passed) { Write-Host "PASS $name" -ForegroundColor Green }
    else { Write-Host "FAIL $name" -ForegroundColor Red; $script:failed++ }
}

# Runs the installer and answers its questions from stdin.
function Invoke-Installer([string[]]$answers, [string]$installDir = $dir, [string[]]$extra = @(), [string]$launcher = 'ps1') {
    Write-Host "`n--- installer: $installDir $extra (answers: $($answers -join ', '))"
    $options = @('-Flavor', $Flavor, '-InstallDir', $installDir) + $extra
    $ErrorActionPreference = 'Continue'
    if ($launcher -eq 'bat') {
        $answers | & cmd.exe /c "$repo\install_zapret.bat" @options 2>&1 | Out-Host
    } else {
        $answers | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$repo\install_zapret.ps1" @options 2>&1 | Out-Host
    }
    $script:code = $LASTEXITCODE
}

function Get-ServicePid { (Get-CimInstance Win32_Service -Filter "Name='$service'").ProcessId }
function Test-Running { (Get-Service -Name $service -ErrorAction SilentlyContinue).Status -eq 'Running' }

# A folder with other files must be left alone.
$foreign = 'C:\zapret-foreign'
New-Item -ItemType Directory -Path "$foreign\sub" -Force | Out-Null
Set-Content -Path "$foreign\sub\a.txt" -Value 'precious'
Invoke-Installer @('') $foreign
Check 'foreign folder is refused' ($script:code -eq 1)
Check 'foreign folder is unchanged' ((Test-Path "$foreign\sub\a.txt") -and @(Get-ChildItem $foreign).Count -eq 1)

# Fresh install.
Invoke-Installer @('0')
Check 'fresh install' (($script:code -eq 0) -and (Test-Path "$dir\zapret-winws\$exe"))
Check 'example strategy is created' (Test-Path "$dir\strategy-$service.txt")

# Service. The strategy only touches port 81, so the machine keeps its connection.
$strategy = if ($Flavor -eq '1') {
    '--wf-tcp=81', '--filter-tcp=81 --dpi-desync=fake --dpi-desync-ttl=1'
} else {
    '--wf-tcp-out=81',
    "--lua-init=@`"$dir\zapret-winws\lua\zapret-lib.lua`" --lua-init=@`"$dir\zapret-winws\lua\zapret-antidpi.lua`"",
    '--filter-tcp=81 --lua-desync=fake:blob=fake_default_tls:ip_ttl=1'
}
Set-Content -Path "$dir\strategy-$service.txt" -Value $strategy -Encoding ASCII
Invoke-Installer @('3', 'y', '5', '0') -extra '-SkipDownload'
Check 'service is running' (Test-Running)
if (-not (Test-Running)) {
    Write-Host '--- winws output'
    $ErrorActionPreference = 'Continue'
    & cmd.exe /c "`"$dir\zapret-winws\$exe`" --version 2>&1"
    Write-Host "exit code $LASTEXITCODE"
    $ErrorActionPreference = 'Stop'
}

# Update: user files stay, stale bundle files go, the service comes back.
Set-Content -Path "$dir\zapret-winws\files\my-list.txt" -Value 'example.com'
Set-Content -Path "$dir\zapret-winws\files\list-youtube.txt" -Value 'edited'
Set-Content -Path "$dir\note.md" -Value 'note'
Set-Content -Path "$dir\stale.txt" -Value 'stale'
Add-Content -Path "$dir\BUNDLE_FILES.txt" -Value 'stale.txt'
Set-Content -Path "$dir\readme.md" -Value 'old'
$before = Get-ServicePid
Invoke-Installer @('y', '0')
Check 'update succeeds' ($script:code -eq 0)
Check 'bundle files are updated' ((Get-Content "$dir\readme.md" -TotalCount 1) -ne 'old')
Check 'stale bundle files are removed' (-not (Test-Path "$dir\stale.txt"))
Check 'user files are kept' ((Test-Path "$dir\zapret-winws\files\my-list.txt") -and (Test-Path "$dir\note.md") -and
    (Get-Content "$dir\zapret-winws\files\list-youtube.txt") -eq 'edited' -and
    (Get-Content "$dir\strategy-$service.txt" -TotalCount 1) -eq $strategy[0])
Start-Sleep -Seconds 3
Check 'service is running again after the update' ((Test-Running) -and (Get-ServicePid) -ne $before)

# -SkipDownload through the .bat launcher.
Set-Content -Path "$dir\readme.md" -Value 'old'
Invoke-Installer @('0') -extra '-SkipDownload' -launcher 'bat'
Check '-SkipDownload keeps the installation as it is' (($script:code -eq 0) -and (Get-Content "$dir\readme.md" -TotalCount 1) -eq 'old')

# Uninstall.
Invoke-Installer @('7', 'y', '') -extra '-SkipDownload'
Check 'uninstall removes the service' (-not (Get-Service -Name $service -ErrorAction SilentlyContinue))
Check 'uninstall removes the folder' (-not (Test-Path $dir))

Write-Host "`nFailed checks: $script:failed"
exit $script:failed
