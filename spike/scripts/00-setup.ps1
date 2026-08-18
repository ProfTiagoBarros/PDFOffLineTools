<#
  pdfKit - spike: verificacao e preparo da toolchain (Windows).

  Nao instala Android Studio nem Flutter por voce - so diz o que falta e
  configura o que da para configurar sozinho.

  Uso:  pwsh -File scripts/00-setup.ps1
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot

function Ok($m)    { Write-Host "  [ok]    $m" -ForegroundColor Green }
function Falta($m) { Write-Host "  [falta] $m" -ForegroundColor Red }
function Info($m)  { Write-Host "  [info]  $m" -ForegroundColor DarkGray }

$problemas = @()

Write-Host "`n== ferramentas ==" -ForegroundColor Cyan

if (Get-Command rustc -ErrorAction SilentlyContinue) {
  Ok "rust $(rustc --version)"
} else {
  Falta "rustup/rust - instale em https://rustup.rs"
  $problemas += 'rust'
}

if (Get-Command flutter -ErrorAction SilentlyContinue) {
  Ok "flutter $((flutter --version | Select-Object -First 1))"
} else {
  Falta "flutter - instale em https://docs.flutter.dev/get-started/install/windows"
  $problemas += 'flutter'
}

if (Get-Command tar -ErrorAction SilentlyContinue) { Ok "tar" } else { Falta "tar"; $problemas += 'tar' }

Write-Host "`n== android sdk / ndk ==" -ForegroundColor Cyan

$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }

if (Test-Path $sdk) {
  Ok "sdk em $sdk"
  $ndkDir = Join-Path $sdk 'ndk'
  if (Test-Path $ndkDir) {
    $ndk = Get-ChildItem $ndkDir -Directory | Sort-Object Name -Descending | Select-Object -First 1
    if ($ndk) {
      Ok "ndk $($ndk.Name)"
      Info "exporte ANDROID_NDK_HOME=$($ndk.FullName) se o cargo-ndk reclamar"
      [Environment]::SetEnvironmentVariable('ANDROID_NDK_HOME', $ndk.FullName, 'User')
    } else {
      Falta "nenhuma versao de NDK instalada"
      $problemas += 'ndk'
    }
  } else {
    Falta "NDK ausente - Android Studio > SDK Manager > SDK Tools > 'NDK (Side by side)'"
    $problemas += 'ndk'
  }
} else {
  Falta "Android SDK nao encontrado - instale o Android Studio"
  $problemas += 'sdk'
}

if ($problemas -contains 'rust') {
  Write-Host "`nInstale o Rust e rode este script de novo." -ForegroundColor Yellow
  exit 1
}

Write-Host "`n== alvos rust para android ==" -ForegroundColor Cyan
foreach ($t in @('aarch64-linux-android','armv7-linux-androideabi','x86_64-linux-android')) {
  rustup target add $t | Out-Null
  Ok $t
}

Write-Host "`n== cargo-ndk ==" -ForegroundColor Cyan
if (Get-Command cargo-ndk -ErrorAction SilentlyContinue) {
  Ok "ja instalado"
} else {
  Info "instalando (leva alguns minutos)..."
  cargo install cargo-ndk
  Ok "instalado"
}

Write-Host ""
if ($problemas.Count -gt 0) {
  Write-Host "Pendencias: $($problemas -join ', ')" -ForegroundColor Yellow
  Write-Host "Resolva e rode de novo antes do passo 01." -ForegroundColor Yellow
  exit 1
}
Write-Host "Toolchain pronta. Proximo: scripts/01-fetch-pdfium.ps1" -ForegroundColor Green
