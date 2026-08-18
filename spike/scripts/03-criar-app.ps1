<#
  Cria o esqueleto Flutter com `flutter create` e aplica o overlay do spike.

  Por que nao entrego o projeto Flutter inteiro pronto: o esqueleto
  (gradle wrapper, manifest, icones, .gitignore) muda a cada versao do Flutter
  e e melhor gerado pela sua propria instalacao do que copiado de fora.
  O que e realmente do spike vive em app_overlay/ e e copiado por cima.

  Uso:  pwsh -File scripts/02-criar-app.ps1
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$app = Join-Path $raiz 'app'

if (-not (Test-Path $app)) {
  Write-Host "criando esqueleto Flutter..." -ForegroundColor Cyan
  Push-Location $raiz
  flutter create --platforms=android,windows --org br.com.pdfkit --project-name pdfkit_spike_app app
  Pop-Location
} else {
  Write-Host "  [ok] app/ ja existe - so aplicando o overlay" -ForegroundColor Green
}

Write-Host "aplicando overlay..." -ForegroundColor Cyan
Copy-Item (Join-Path $raiz 'app_overlay/lib/*') (Join-Path $app 'lib') -Recurse -Force
Copy-Item (Join-Path $raiz 'app_overlay/pubspec.yaml') (Join-Path $app 'pubspec.yaml') -Force

# Corpus de teste vira asset do app: o Rust precisa de caminhos reais, entao o
# app copia esses arquivos para o diretorio de documentos antes de chamar o nucleo.
$assets = Join-Path $app 'assets/corpus'
New-Item -ItemType Directory -Force -Path $assets | Out-Null
Copy-Item (Join-Path $raiz 'test-corpus/*.pdf') $assets -Force
Write-Host "  [ok] corpus copiado para assets/corpus" -ForegroundColor Green

Push-Location $app
flutter pub get
Pop-Location

Write-Host "`nApp pronto. Proximo: scripts/04-build-android.ps1" -ForegroundColor Green
