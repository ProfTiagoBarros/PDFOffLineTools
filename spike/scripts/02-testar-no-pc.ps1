<#
  Roda o roteiro do spike no Windows, sem aparelho.

  Faca isto ANTES do Android. Se falhar aqui, o problema e o codigo Rust ou a
  API do pdfium-render - nao a cross-compilacao. Separar as duas causas
  economiza horas.

  Uso:  pwsh -File scripts/04-testar-no-pc.ps1
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$rust = Join-Path $raiz 'rust'

$dll = Join-Path $raiz 'vendor/pdfium/windows/pdfium.dll'
if (-not (Test-Path $dll)) { throw "pdfium.dll ausente - rode scripts/01-fetch-pdfium.ps1" }

Write-Host "== compilando o nucleo para o host ==" -ForegroundColor Cyan
Push-Location $rust
try {
  cargo build --bin pdfkit-spike-cli
  if ($LASTEXITCODE -ne 0) {
    Write-Host "`nFalhou a compilacao no host. Se o erro for de metodo inexistente" -ForegroundColor Yellow
    Write-Host "do pdfium-render, veja os comentarios 'AJUSTE:' em engine.rs -" -ForegroundColor Yellow
    Write-Host "os nomes mudaram entre versoes 0.8.x. Isso e esperado." -ForegroundColor Yellow
    exit 1
  }

  # O pdfium e carregado em tempo de execucao: a DLL precisa estar ao lado do exe.
  Copy-Item $dll (Join-Path $rust 'target/debug') -Force

  Write-Host "`n== rodando o roteiro ==" -ForegroundColor Cyan
  Push-Location (Join-Path $rust 'target/debug')
  try {
    & ./pdfkit-spike-cli.exe (Join-Path $raiz 'test-corpus') (Join-Path $raiz 'target-spike-out')
    $codigo = $LASTEXITCODE
  } finally { Pop-Location }
} finally { Pop-Location }

if ($codigo -eq 0) {
  Write-Host "`nAbra target-spike-out/interleave.pdf e confira a ordem: F1,V1,F2,V2,F3,V3,F4,V4" -ForegroundColor Green
  Write-Host "Se estiver certa, va para scripts/03-criar-app.ps1" -ForegroundColor Green
}
exit $codigo
