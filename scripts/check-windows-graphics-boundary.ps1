# Read-only host transport and binary identity report.
param([string]$InstallDir = "$env:ProgramFiles\WSL")
$ErrorActionPreference = 'Stop'
wsl --version
Write-Host '=== WSL/RDP binary identities ==='
$names = @('wslservice.exe','msrdc.exe','rdclientax.dll','rdpnanoTransport.dll','RdpWinStlHelper.dll','WSLDVCPlugin.dll','wsldevicehost.dll','lib\libdxcore.so','lib\libd3d12.so','lib\libd3d12core.so')
foreach ($name in $names) {
    $file = Join-Path $InstallDir $name
    if (Test-Path -LiteralPath $file -PathType Leaf) {
        $item = Get-Item -LiteralPath $file
        [pscustomobject]@{ File=$name; Version=$item.VersionInfo.FileVersion; SHA256=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash }
    } else { Write-Warning "Missing $file" }
}
Write-Host '=== RDP DVC registration ==='
$key = 'HKLM:\SOFTWARE\Microsoft\Terminal Server Client\Default\OptionalAddIns\WSLDVC_PACKAGE'
if (Test-Path $key) { Get-ItemProperty -Path $key -Name Name | Select-Object Name } else { Write-Warning "WSLDVC_PACKAGE registration absent" }
Write-Host '=== Running RDP clients ==='
Get-CimInstance Win32_Process | Where-Object { $_.Name -in @('mstsc.exe','msrdc.exe') } | Select-Object Name,ExecutablePath,CommandLine
Write-Host '=== RDP settings ==='
foreach ($name in @('wslg.rdp','wslg_desktop.rdp')) {
    $file = Join-Path $InstallDir $name
    if (Test-Path -LiteralPath $file) { Write-Host $name; Get-Content -LiteralPath $file }
}
Write-Host '=== Host display adapters ==='
Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,Status
Write-Host '=== Recent RDP client events ==='
try { Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-TerminalServices-RDPClient/Operational'; StartTime=(Get-Date).AddMinutes(-10)} -MaxEvents 30 | Select-Object TimeCreated,Id,LevelDisplayName,Message } catch { Write-Warning $_.Exception.Message }
