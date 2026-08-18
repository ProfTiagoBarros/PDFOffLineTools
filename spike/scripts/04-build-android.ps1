<#
  O passo que o spike existe para testar: cross-compilar o nucleo Rust para
  Android arm64 sob o NDK, empacotar junto com o libpdfium.so e rodar no
  aparelho.

  Uso:
    pwsh -File scripts/03-build-android.ps1              # debug, roda no aparelho
    pwsh -File scripts/03-build-android.ps1 -Release     # release
    pwsh -File scripts/03-build-android.ps1 -SoASO       # so compila o Rust
#>
param(
  [switch]$Release,
  [switch]$SoASO,
  [string]$Abi = 'arm64-v8a'
)
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$rust = Join-Path $raiz 'rust'
$app = Join-Path $raiz 'app'
$jni = Join-Path $app "android/app/src/main/jniLibs/$Abi"

$perfil = if ($Release) { 'release' } else { 'debug' }
$alvoRust = switch ($Abi) {
  'arm64-v8a'   { 'aarch64-linux-android' }
  'armeabi-v7a' { 'armv7-linux-androideabi' }
  'x86_64'      { 'x86_64-linux-android' }
  default       { throw "ABI desconhecida: $Abi" }
}

Write-Host "== cross-compilando o nucleo Rust ($Abi / $perfil) ==" -ForegroundColor Cyan
Push-Location $rust
try {
  $args = @('ndk', '-t', $Abi, '--platform', '21', 'build')
  if ($Release) { $args += '--release' }
  & cargo @args
  if ($LASTEXITCODE -ne 0) {
    Write-Host "`nSPIKE VERMELHO no passo mais arriscado: a cross-compilacao." -ForegroundColor Red
    Write-Host "Anote o erro - essa e a primeira linha da planilha de metricas." -ForegroundColor Yellow
    exit 1
  }
} finally { Pop-Location }

$so = Join-Path $rust "target/$alvoRust/$perfil/libpdfkit_spike.so"
if (-not (Test-Path $so)) { throw "nao encontrei $so" }
Write-Host "  [ok] $([math]::Round((Get-Item $so).Length/1MB,2)) MB" -ForegroundColor Green

if ($SoASO) {
  Write-Host "`nSo o Rust foi compilado (-SoASO). A parte dificil passou." -ForegroundColor Green
  exit 0
}

Write-Host "`n== empacotando as bibliotecas nativas ==" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $jni | Out-Null
Copy-Item $so $jni -Force

$pdfium = Join-Path $raiz "vendor/pdfium/android/$Abi/libpdfium.so"
if (-not (Test-Path $pdfium)) { throw "libpdfium.so ausente para $Abi - rode scripts/01-fetch-pdfium.ps1" }
Copy-Item $pdfium $jni -Force
Write-Host "  [ok] libpdfkit_spike.so + libpdfium.so em jniLibs/$Abi" -ForegroundColor Green

Write-Host "`n== aparelhos ==" -ForegroundColor Cyan
flutter devices

Write-Host "`n== rodando ==" -ForegroundColor Cyan
Push-Location $app
try {
  if ($Release) { flutter run --release } else { flutter run }
} finally { Pop-Location }
