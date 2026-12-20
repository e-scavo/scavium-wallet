param(
    [Parameter(Mandatory=$true)][string]$PublicCertificate,
    [string]$Package,
    [switch]$Cleanup
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
    throw 'Trust changes allowed only on GitHub-hosted CI'
}
$pin = 'AB6C34C720320DDC815A19EA427CC9D56B7ED257'
$storePath = "Cert:\LocalMachine\Root\$pin"
$marker = Join-Path (Split-Path -Parent $PublicCertificate) 'temporary-msix-ci-root.marker'

function Remove-TemporaryTrust {
    if (Test-Path -LiteralPath $marker) {
        Write-Host 'MSIX verification: remove temporary CI trust'
        if ((Get-Content -LiteralPath $marker -Raw).Trim() -ne $pin) { throw 'Unexpected trust marker' }
        if (Test-Path -LiteralPath $storePath) {
            & certutil.exe -f -delstore Root $pin
            if ($LASTEXITCODE -ne 0 -or (Test-Path -LiteralPath $storePath)) {
                throw 'Could not remove temporary CI trust'
            }
        }
        Remove-Item -LiteralPath $marker -Force
    }
}
if ($Cleanup) { Remove-TemporaryTrust; return }
if (-not $Package) { throw 'MSIX package path required' }
if (Test-Path -LiteralPath $marker) { throw 'Unexpected existing temporary trust marker' }
Write-Host 'MSIX verification: check approved public certificate before trust'
$cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new(
    [System.IO.File]::ReadAllBytes($PublicCertificate))
if ($cert.Thumbprint -ne $pin -or $cert.HasPrivateKey -or $cert.Subject -ne $cert.Issuer) {
    throw 'MSIX signing certificate differs from approved TESTNET certificate'
}
if ((Get-Date) -lt $cert.NotBefore -or (Get-Date) -gt $cert.NotAfter) { throw 'MSIX signer outside validity' }
$tool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Filter signtool.exe -Recurse -File |
    Where-Object { $_.Directory.Name -eq 'x64' } | Sort-Object FullName -Descending | Select-Object -First 1
if (!$tool) { throw 'SignTool missing' }
try {
    if (-not (Test-Path -LiteralPath $storePath)) {
        # No CurrentUser Root dialog. The machine is an ephemeral, hosted runner.
        # Write the marker before import so always() can clean up on cancellation.
        Set-Content -LiteralPath $marker -Value $pin -Encoding ascii
        Write-Host 'MSIX verification: import pinned public certificate into temporary machine trust'
        & certutil.exe -f -addstore Root $PublicCertificate
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $storePath)) {
            throw 'Temporary CI trust import failed'
        }
    }
    Write-Host 'MSIX verification: SignTool verify /pa /v'
    & $tool.FullName verify /pa /v $Package
    if ($LASTEXITCODE -ne 0) { throw 'MSIX signature verification failed' }
    Write-Host 'MSIX verification: confirm actual package signer and trust status'
    $signature = Get-AuthenticodeSignature -LiteralPath $Package
    if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate -or $signature.SignerCertificate.Thumbprint -ne $pin) {
        throw 'MSIX package signer or signature status mismatch'
    }
    Write-Host "MSIX signature PASS with pinned temporary TESTNET trust; NOT public trust"
} finally {
    Remove-TemporaryTrust
    $cert.Dispose()
}
