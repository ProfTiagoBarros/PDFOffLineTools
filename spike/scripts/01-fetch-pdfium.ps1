<#
  Baixa os binarios pre-compilados do pdfium (projeto bblanchon/pdfium-binaries,
  licenca BSD, mesmo do pdfium do Chromium).

  Nao compilamos pdfium do zero: sao horas de build e nao e o risco que o
  spike existe para medir.

  Uso:  pwsh -File scripts/01-fetch-pdfium.ps1
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$vendor = Join-Path $raiz 'vendor/pdfium'
New-Item -ItemType Directory -Force -Path $vendor | Out-Null

$base = 'https://github.com/bblanchon/pdfium-binaries/releases/latest/download'

$alvos = @(
  @{ nome = 'android-arm64'; arquivo = 'pdfium-android-arm64.tgz'; de = 'lib/libpdfium.so';  para = 'android/arm64-v8a/libpdfium.so' }
  @{ nome = 'android-arm';   arquivo = 'pdfium-android-arm.tgz';   de = 'lib/libpdfium.so';  para = 'android/armeabi-v7a/libpdfium.so' }
  @{ nome = 'windows-x64';   arquivo = 'pdfium-win-x64.tgz';       de = 'bin/pdfium.dll';    para = 'windows/pdfium.dll' }
)

foreach ($alvo in $alvos) {
  $destino = Join-Path $vendor $alvo.para
  if (Test-Path $destino) {
    Write-Host "  [ok] $($alvo.nome) ja presente" -ForegroundColor Green
    continue
  }

  $tmp = Join-Path $env:TEMP "pdfium-$($alvo.nome)"
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null

  $url = "$base/$($alvo.arquivo)"
  Write-Host "  baixando $($alvo.nome)..." -ForegroundColor DarkGray
  Invoke-WebRequest -Uri $url -OutFile (Join-Path $tmp $alvo.arquivo)

  tar -xzf (Join-Path $tmp $alvo.arquivo) -C $tmp
  $origem = Join-Path $tmp $alvo.de
  if (-not (Test-Path $origem)) {
    throw "nao achei '$($alvo.de)' dentro de $($alvo.arquivo). O layout do release pode ter mudado - confira em https://github.com/bblanchon/pdfium-binaries/releases"
  }

  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destino) | Out-Null
  Copy-Item $origem $destino -Force
  Remove-Item $tmp -Recurse -Force
  Write-Host "  [ok] $($alvo.nome) -> $destino" -ForegroundColor Green
}

Write-Host "`npdfium pronto em vendor/pdfium." -ForegroundColor Green
Write-Host "Proximo: scripts/02-testar-no-pc.ps1" -ForegroundColor Green
