# pdfKit — spike de viabilidade

Este projeto existe para responder **uma** pergunta, antes de qualquer linha de código de produto:

> A toolchain nativa — Rust + pdfium compilados sob o Android NDK, chamados de um app Flutter — fecha num aparelho arm64 real?

Se a resposta for sim, o resto da v1 é trabalho previsível. Se for não, você descobriu no dia 5 e não no mês 4.

**Nada deste código vai para a v1.** É descartável de propósito.

---

## Duas decisões que tornam este um teste limpo

**Sem `flutter_rust_bridge`.** O spike testa a toolchain nativa. Somar geração de código e compatibilidade de versão da ponte adicionaria causas de falha que não têm nada a ver com a pergunta — se quebrasse, você não saberia qual variável quebrou. A ligação é `dart:ffi` puro, seis funções `extern "C"`. O FRB entra na v1, depois que a toolchain estiver provada.

**Sem `qpdf`.** O pdfium faz o render **e** a manipulação de páginas aqui. Uma dependência nativa em vez de duas. E isso alimenta a decisão de motor que ficou em aberto: **se o pdfium der conta do escopo congelado da v1, o qpdf sai do projeto** — junto com todo o custo de cross-compilar C++ com CMake, zlib e libjpeg sob o NDK. Há um caminho alternativo com `lopdf` (Rust puro) atrás de uma feature, só para comparação.

---

## O que o spike faz

Seis passos, em ordem crescente de risco:

| # | passo | o que prova |
|---|---|---|
| 1 | carregar `libpdfium.so` | o empacotamento das bibliotecas nativas está certo |
| 2 | contar páginas de `frente.pdf` | parsing funciona |
| 3 | renderizar miniatura de `misto.pdf` | render funciona — a operação mais pesada |
| 4 | mesclar `frente` + `verso` | escrita de PDF funciona |
| 5 | **intercalar** frente/verso com verso invertido | o diferencial da v1 é viável, e exige montar documento página a página |
| 6 | abrir `grande.pdf` (300 páginas) e renderizar a última | o custo real no aparelho, longe do início do arquivo |

O passo 5 é o mais informativo: é a operação que nenhuma ferramenta gratuita faz bem e que a pesquisa apontou como diferencial. Se ela é barata de implementar, a v1 tem um argumento de venda de graça.

---

## Como rodar

Pré-requisitos: **Rust**, **Flutter**, **Android Studio** (para o SDK e o NDK) e um aparelho Android com depuração USB ligada.

```powershell
pwsh -File scripts/00-setup.ps1          # verifica a toolchain, instala alvos e cargo-ndk
pwsh -File scripts/01-fetch-pdfium.ps1   # baixa os binários pdfium (BSD, pré-compilados)
pwsh -File scripts/02-testar-no-pc.ps1   # roda o roteiro no Windows, sem aparelho
pwsh -File scripts/03-criar-app.ps1      # flutter create + overlay do spike
pwsh -File scripts/04-build-android.ps1  # cross-compila, empacota e roda no aparelho
```

**Rode o passo 02 antes do 04.** Se o roteiro falhar no PC, o problema é o código Rust ou a API do `pdfium-render` — não a cross-compilação. Separar essas duas causas economiza horas de diagnóstico.

Para isolar só a parte arriscada, sem envolver o Flutter:

```powershell
pwsh -File scripts/04-build-android.ps1 -SoASO
```

---

## Estrutura

```
rust/pdfkit_spike/
  src/engine.rs        operações em cima do pdfium
  src/ffi.rs           superfície C ABI (nenhum panic atravessa)
  src/errors.rs        último erro por thread
  src/lopdf_engine.rs  caminho alternativo, feature `lopdf-engine`
  src/lib.rs           o roteiro + testes
  src/bin/…-cli.rs     segundo cliente do núcleo — o teste de fogo do desacoplamento

app_overlay/           o que é do spike; copiado por cima do `flutter create`
  lib/pdfkit_ffi.dart  ligação dart:ffi
  lib/main.dart        uma tela, um botão, VERDE ou VERMELHO

test-corpus/           PDFs de teste (gerados por scripts/gen_corpus.py)
vendor/pdfium/         binários baixados pelo passo 01 (fora do git)
docs/SPIKE.md          checklist e relatório para preencher
```

O `app/` não vem no repositório: o esqueleto do Flutter muda a cada versão e é melhor gerado pela sua instalação do que copiado de fora. O passo 03 cria e aplica o overlay.

---

## Aviso honesto sobre o primeiro build

Este código foi escrito sem poder ser compilado (o ambiente onde foi gerado não alcança o crates.io nem o NDK). O `pdfium-render` mudou nomes de método entre versões 0.8.x — os pontos prováveis de ajuste estão marcados com `// AJUSTE:` no código e listados em `docs/SPIKE.md`.

Isso é esperado, e é a primeira linha da planilha de métricas do pipeline: categoria *toolchain nativa*, que é justamente onde eu previa mais atrito.

---

## Depois do verde

O spike terminou seu trabalho. O que ele **não** é: base para a v1. A v1 começa pelo `pdfkit-domain`, com `Sessao`, `PageRef` e comandos — puro, sem I/O, testável headless — conforme `../docs/v1-escopo-trial-arquitetura.md`.

O que sobrevive do spike: os PDFs de teste, os scripts de toolchain, e a resposta.
