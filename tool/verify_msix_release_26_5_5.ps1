param([Parameter(Mandatory=$true)][string]$Package)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'Trust change allowed only on GitHub-hosted CI' }
# Operator-approved, self-issued TESTNET signer. Never import trust on user devices.
$pin = 'AB6C34C720320DDC815A19EA427CC9D56B7ED257'
$cert = (Get-AuthenticodeSignature -LiteralPath $Package).SignerCertificate
if ($null -eq $cert -or $cert.Thumbprint -ne $pin -or $cert.Subject -ne $cert.Issuer) {
    throw 'MSIX signer does not match approved TESTNET certificate'
}
if ((Get-Date) -lt $cert.NotBefore -or (Get-Date) -gt $cert.NotAfter) { throw 'MSIX signer outside validity' }
$tool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Filter signtool.exe -Recurse -File |
    Where-Object { $_.Directory.Name -eq 'x64' } | Sort-Object FullName -Descending | Select-Object -First 1
if (!$tool) { throw 'SignTool missing' }
$store = [System.Security.Cryptography.X509Certificates.X509Store]::new('Root','CurrentUser')
$added = $false
try {
    $store.Open('ReadWrite')
    if (-not ($store.Certificates | Where-Object Thumbprint -eq $pin)) {
        $public = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($cert.RawData)
        $store.Add($public)
        $added = $true
    }
    & $tool.FullName verify /pa /v $Package
    if ($LASTEXITCODE -ne 0) { throw 'MSIX signature verification failed' }
    Write-Host "MSIX signature PASS with pinned temporary TESTNET trust; NOT public trust"
} finally {
    if ($added) { $store.Remove($public) }
    $store.Close()
}
