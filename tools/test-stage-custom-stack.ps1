$ErrorActionPreference = 'Stop'
$root = Join-Path ([System.IO.Path]::GetTempPath()) ("wsl-stage-test-" + [guid]::NewGuid())
$null = New-Item -ItemType Directory -Path $root
function Write-Manifest($dir) {
    Get-ChildItem -LiteralPath $dir -File | Where-Object Name -ne 'SHA256SUMS' | ForEach-Object {
        "$((Get-FileHash -LiteralPath $_.FullName).Hash.ToLowerInvariant())  $($_.Name)"
    } | Set-Content -LiteralPath (Join-Path $dir 'SHA256SUMS')
}
function Assert-Rejected([scriptblock]$action) {
    $rejected = $false
    try { & $action } catch { $rejected = $true }
    if (-not $rejected) { throw 'Invalid artifact was accepted' }
}
try {
    foreach ($arch in @('x64','arm64')) {
        $base = Join-Path $root $arch
        $k = Join-Path $base 'kernel'
        $g = Join-Path $base 'wslg'
        $null = New-Item -ItemType Directory -Path $k,$g -Force
        $image = if ($arch -eq 'x64') { 'bzImage' } else { 'Image' }
        $karch = if ($arch -eq 'x64') { 'x86_64' } else { 'arm64' }
        $system = "system_${arch}_azl4.vhd"
        $commit = '0123456789abcdef0123456789abcdef01234567'
        Set-Content (Join-Path $k $image) 'test kernel'
        Set-Content (Join-Path $k 'modules.vhdx') 'test modules'
        Set-Content (Join-Path $k 'build-info.txt') @("Architecture: $karch","Kernel image: $image","Kernel release: 7.3.11-test","Git commit: $commit")
        Set-Content (Join-Path $g $system) 'test system'
        Set-Content (Join-Path $g 'vendor-versions.txt') 'test versions'
        Set-Content (Join-Path $g 'build-info.txt') @("Architecture: $arch","Azure Linux: 4","System image: $system","Git commit: $commit")
        Write-Manifest $k
        Write-Manifest $g
        $stage = Join-Path $base 'stage'
        & "$PSScriptRoot/stage-custom-stack.ps1" -Architecture $arch -KernelDirectory $k -WslgDirectory $g -OutputDirectory $stage
        $p = Get-Content (Join-Path $stage 'provenance.json') -Raw | ConvertFrom-Json
        if ($p.architecture -ne $arch -or $p.kernelRelease -ne '7.3.11-test' -or $p.kernelCommit -ne $commit) { throw 'Incorrect provenance' }
        foreach ($file in @('kernel/kernel','kernel/artifacts.vhd','system.vhd')) {
            if ((Get-FileHash (Join-Path $stage $file)).Hash -ne $p.hashes.$file) { throw 'Incorrect staged hash' }
        }
        Add-Content (Join-Path $k $image) 'corruption'
        Assert-Rejected { & "$PSScriptRoot/stage-custom-stack.ps1" -Architecture $arch -KernelDirectory $k -WslgDirectory $g -OutputDirectory (Join-Path $base 'bad-hash') }
        Write-Manifest $k
        (Get-Content (Join-Path $k 'build-info.txt')) -replace '^Architecture: .*','Architecture: invalid' | Set-Content (Join-Path $k 'build-info.txt')
        Write-Manifest $k
        Assert-Rejected { & "$PSScriptRoot/stage-custom-stack.ps1" -Architecture $arch -KernelDirectory $k -WslgDirectory $g -OutputDirectory (Join-Path $base 'bad-arch') }
        Write-Host "Passed staging tests: $arch"
    }
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
