# Run locally in PowerShell. Never paste passwords into chat or command arguments.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Set-PSDebug -Off

$repoPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$signingDirectory = Join-Path $env:USERPROFILE 'YiSigning'
$keystorePath = Join-Path $signingDirectory 'yi-upload.jks'
$propertiesPath = Join-Path $repoPath 'android\key.properties'
$certificatePath = Join-Path $signingDirectory 'yi-upload-certificate.pem'
$keytool = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr\bin\keytool.exe'
if (!(Test-Path -LiteralPath $keytool)) { throw 'Android Studio keytool was not found. Update the keytool path in this script.' }
if ([IO.Path]::GetFullPath($signingDirectory).StartsWith($repoPath + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The keystore must be outside the repository.'
}
if ((Test-Path -LiteralPath $keystorePath) -or (Test-Path -LiteralPath $propertiesPath)) {
    throw 'An upload keystore or key.properties already exists. Stop and reuse/inspect it; this script will not overwrite it.'
}

function Protect-LocalPath([string]$Path, [bool]$IsDirectory) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $rights = if ($IsDirectory) { "*${sid}:(OI)(CI)F" } else { "*${sid}:F" }
    & icacls.exe $Path /inheritance:r /grant:r $rights | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not restrict signing file permissions.' }
}

function ConvertTo-PropertyValue([string]$Value) {
    # Unicode escaping handles spaces, backslashes and Java-properties delimiters.
    return (($Value.ToCharArray() | ForEach-Object { '\u{0:x4}' -f [int]$_ }) -join '')
}

Write-Host 'Use a unique password of at least 20 characters from your password manager.'
Write-Host 'Save it securely. The keystore and key entry will use the same password.'
Write-Host 'Certificate identity details entered below become public certificate metadata.'
$securePassword = Read-Host 'Upload keystore password' -AsSecureString
$secureConfirmation = Read-Host 'Confirm password' -AsSecureString
$passwordPointer = [IntPtr]::Zero
$confirmationPointer = [IntPtr]::Zero
try {
    $passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
    $confirmationPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureConfirmation)
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
    $confirmation = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($confirmationPointer)
    if ($password.Length -lt 20 -or $password -cne $confirmation) {
        throw 'Passwords must match and contain at least 20 characters.'
    }
    New-Item -ItemType Directory -Path $signingDirectory -Force | Out-Null
    Protect-LocalPath $signingDirectory $true
    # keytool receives only an environment-variable name in its command line.
    $env:YI_UPLOAD_PASSWORD = $password
    & $keytool -genkeypair -keystore $keystorePath -storetype JKS -alias upload -keyalg RSA -keysize 3072 -validity 10000 -storepass:env YI_UPLOAD_PASSWORD -keypass:env YI_UPLOAD_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'Key generation failed. Inspect any existing keystore before retrying.' }

    New-Item -ItemType File -Path $propertiesPath | Out-Null
    Protect-LocalPath $propertiesPath $false
    $lines = @(
        'storeFile=' + (ConvertTo-PropertyValue $keystorePath)
        'storePassword=' + (ConvertTo-PropertyValue $password)
        'keyAlias=upload'
        'keyPassword=' + (ConvertTo-PropertyValue $password)
    )
    [IO.File]::WriteAllLines($propertiesPath, $lines, [Text.Encoding]::ASCII)
    & $keytool -exportcert -rfc -keystore $keystorePath -storepass:env YI_UPLOAD_PASSWORD -alias upload -file $certificatePath
    if ($LASTEXITCODE -ne 0) { throw 'Signing files were created, but public certificate export failed. Do not regenerate the key.' }
    Write-Host 'Created upload keystore, protected android/key.properties, and public certificate.'
    Write-Host 'Back up the keystore securely and keep the password in your password manager.'
    Write-Host 'key.properties contains recoverable credentials: do not share or commit it.'
} finally {
    Remove-Item Env:\YI_UPLOAD_PASSWORD -ErrorAction SilentlyContinue
    if ($passwordPointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer) }
    if ($confirmationPointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($confirmationPointer) }
    $password = $null
    $confirmation = $null
    $lines = $null
    $securePassword.Dispose()
    $secureConfirmation.Dispose()
}
