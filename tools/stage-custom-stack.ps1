param(
    [Parameter(Mandatory)][ValidateSet('x64','arm64')][string]$Architecture,
    [Parameter(Mandatory)][string]$KernelDirectory,
    [Parameter(Mandatory)][string]$WslgDirectory,
    [Parameter(Mandatory)][string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
function Read-VerifiedArtifact($Directory, $RequiredFiles) {
    $verified = @{}
    foreach ($line in Get-Content -LiteralPath (Join-Path $Directory 'SHA256SUMS')) {
        if ($line -notmatch '^([0-9a-fA-F]{64}) [ *]([a-zA-Z0-9_.-]+)$') { throw "Invalid checksum entry: $line" }
        $hash = $Matches[1]
        $name = $Matches[2]
        if ($name -in @('.', '..') -or $verified.ContainsKey($name)) { throw "Invalid artifact name: $name" }
        if ((Get-FileHash -LiteralPath (Join-Path $Directory $name) -Algorithm SHA256).Hash -ne $hash) { throw "Checksum mismatch: $name" }
        $verified[$name] = $true
    }
    foreach ($name in $RequiredFiles) {
        if (-not $verified.ContainsKey($name)) { throw "Missing verified artifact: $name" }
    }
    $metadata = @{}
    foreach ($line in Get-Content -LiteralPath (Join-Path $Directory 'build-info.txt')) {
        if ($line -match '^([^:]+): (.+)$') { $metadata[$Matches[1]] = $Matches[2] }
    }
    if ($metadata['Git commit'] -notmatch '^[0-9a-f]{40}$') { throw 'Invalid source commit' }
    return $metadata
}
$kernelImage = if ($Architecture -eq 'x64') { 'bzImage' } else { 'Image' }
$kernelArch = if ($Architecture -eq 'x64') { 'x86_64' } else { 'arm64' }
$systemImage = "system_${Architecture}_azl4.vhd"
$kernel = Read-VerifiedArtifact $KernelDirectory @($kernelImage,'modules.vhdx','build-info.txt')
$wslg = Read-VerifiedArtifact $WslgDirectory @($systemImage,'build-info.txt','vendor-versions.txt')
if ($kernel['Architecture'] -ne $kernelArch -or $kernel['Kernel image'] -ne $kernelImage) { throw 'Kernel architecture mismatch' }
if ($wslg['Architecture'] -ne $Architecture -or $wslg['Azure Linux'] -ne '4' -or $wslg['System image'] -ne $systemImage) { throw 'WSLg architecture mismatch' }
if ($kernel['Kernel release'] -notmatch '^[a-zA-Z0-9.+_-]+$') { throw 'Invalid kernel release' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Output directory already exists' }
$stage = New-Item -ItemType Directory -Path $OutputDirectory
$null = New-Item -ItemType Directory -Path (Join-Path $stage.FullName 'kernel')
Copy-Item -LiteralPath (Join-Path $KernelDirectory $kernelImage) -Destination (Join-Path $stage.FullName 'kernel/kernel')
Copy-Item -LiteralPath (Join-Path $KernelDirectory 'modules.vhdx') -Destination (Join-Path $stage.FullName 'kernel/artifacts.vhd')
Copy-Item -LiteralPath (Join-Path $WslgDirectory $systemImage) -Destination (Join-Path $stage.FullName 'system.vhd')
$provenance = [ordered]@{
    architecture = $Architecture
    kernelRelease = $kernel['Kernel release']
    kernelCommit = $kernel['Git commit']
    wslgCommit = $wslg['Git commit']
    wslgVersion = "dev-$($wslg['Git commit'].Substring(0,12))"
    hashes = [ordered]@{}
}
foreach ($name in @('kernel/kernel','kernel/artifacts.vhd','system.vhd')) {
    $provenance.hashes[$name] = (Get-FileHash -LiteralPath (Join-Path $stage.FullName $name) -Algorithm SHA256).Hash
}
$provenance | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $stage.FullName 'provenance.json')
