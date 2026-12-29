# One-use HTTPS fixture. No OS trust store changes or certificate files.
# Run only as a child of host-roundtrip.mjs. The Node test keeps the test
# private key in memory and gives only the public cert to the host process.
$ErrorActionPreference='Stop'
$key=[System.Security.Cryptography.RSA]::Create(2048)
try {
    $request=[System.Security.Cryptography.X509Certificates.CertificateRequest]::new(
        'CN=Campfire loopback QA',$key,
        [System.Security.Cryptography.HashAlgorithmName]::SHA256,
        [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $names=[System.Security.Cryptography.X509Certificates.SubjectAlternativeNameBuilder]::new()
    $names.AddIpAddress([System.Net.IPAddress]::Loopback)
    $request.CertificateExtensions.Add($names.Build())
    $now=[DateTimeOffset]::UtcNow
    $certificate=$request.CreateSelfSigned($now.AddMinutes(-2),$now.AddHours(1))
    try{
        [pscustomobject]@{cert=$certificate.ExportCertificatePem();key=$key.ExportRSAPrivateKeyPem()} | ConvertTo-Json -Compress
    } finally {$certificate.Dispose()}
} finally {$key.Dispose()}
