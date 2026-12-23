# Vardiya Defteri imza anahtarını oluşturur ve android/key.properties dosyasını yazar.
# Yalnızca BİR KEZ çalıştırılır.
$ErrorActionPreference = 'Stop'

$proje    = Split-Path -Parent $PSScriptRoot
$ayar     = Join-Path $proje 'android\key.properties'
$klasor   = Join-Path $env:USERPROFILE 'VardiyaDefteriAnahtar'
$anahtar  = Join-Path $klasor 'vardiya-defteri.jks'

if ((Test-Path $anahtar) -or (Test-Path $ayar)) {
    Write-Host 'Anahtar ya da key.properties zaten var. Üzerine yazılmadı.' -ForegroundColor Red
    Write-Host "Anahtar: $anahtar"
    Write-Host "Ayar:    $ayar"
    exit 1
}

$keytool = @(
    'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe',
    "$env:JAVA_HOME\bin\keytool.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) { throw 'keytool bulunamadı. Android Studio kurulu mu?' }

function Read-Parola([string]$Soru) {
    $gizli = Read-Host $Soru -AsSecureString
    $isaretci = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($gizli)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($isaretci) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($isaretci) }
}

while ($true) {
    $parola = Read-Parola 'Yeni parola (en az 8 karakter, yalnızca İngilizce harf ve rakam)'
    if ($parola -cnotmatch '^[A-Za-z0-9]{8,}$') {
        Write-Host 'Uygun değil: en az 8 karakter, Türkçe harf ve simge olmadan.' -ForegroundColor Yellow
        continue
    }
    if ($parola -cne (Read-Parola 'Parolayı tekrar yaz')) {
        Write-Host 'Parolalar aynı değil.' -ForegroundColor Yellow
        continue
    }
    break
}

New-Item -ItemType Directory -Force $klasor | Out-Null
$env:VD_PAROLA = $parola
try {
    & $keytool -genkeypair -keystore $anahtar -storetype PKCS12 -alias vardiya `
        -keyalg RSA -keysize 2048 -validity 36500 -dname 'CN=Vardiya Defteri' `
        -storepass:env VD_PAROLA -keypass:env VD_PAROLA
    if ($LASTEXITCODE -ne 0) { throw 'Anahtar oluşturulamadı.' }
} finally {
    Remove-Item Env:VD_PAROLA
}

$satirlar = @(
    "storeFile=$($anahtar -replace '\\', '/')",
    "storePassword=$parola",
    'keyAlias=vardiya',
    "keyPassword=$parola"
)
[IO.File]::WriteAllLines($ayar, $satirlar, (New-Object Text.UTF8Encoding($false)))

Write-Host ''
Write-Host 'Hazır.' -ForegroundColor Green
Write-Host "Anahtar: $anahtar"
Write-Host 'ŞİMDİ YEDEKLE: bu .jks dosyasını ve parolasını bilgisayar dışında bir yere kaydet.' -ForegroundColor Yellow
Write-Host 'Kaybolursa yeni sürüm, telefondaki uygulamanın üzerine kurulamaz.' -ForegroundColor Yellow
