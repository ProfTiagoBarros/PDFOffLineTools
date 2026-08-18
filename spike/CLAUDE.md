# pdfKit — instruções para o agente

## O que é este repositório

Neste momento, **apenas o spike de viabilidade**: provar que Rust + pdfium sob o Android NDK, chamados de um app Flutter, funcionam num aparelho arm64 real. O código do spike é descartável.

A v1 de verdade começa depois, em `pdfkit-domain`, seguindo `../docs/v1-escopo-trial-arquitetura.md`.

Caminho deste diretório no repositório: `pdfKit/spike/`. Os documentos de produto ficam um nível acima, em `pdfKit/docs/`.

## Comandos

```bash
cd rust
cargo build                                      # host
cargo test -- --nocapture                        # roteiro do spike
cargo test --features lopdf-engine -- --nocapture # comparativo de motores
cargo clippy --all-targets -- -D warnings
cargo fmt --all
cargo run --bin pdfkit-spike-cli -- ../test-corpus ../target-spike-out
```

Android (Windows, PowerShell): `scripts/00-setup.ps1` → `01` → `02` → `03` → `04`.

Antes de dizer que uma tarefa está pronta: rodar `cargo fmt && cargo clippy --all-targets -- -D warnings && cargo test` e **colar a saída real**. "Implementei e deve funcionar" não conta.

## Regras

1. **Nunca** adicionar dependência de UI, Flutter ou I/O ao futuro crate `pdfkit-domain`. Ele é puro e testável headless. Esta é a regra que sustenta a arquitetura inteira.
2. Nada de `unwrap()` ou `expect()` fora de `#[cfg(test)]`.
3. Todo ponteiro devolvido ao Dart tem uma função de liberação correspondente, e o Dart a chama. Vazamento no limite FFI é bug, não detalhe.
4. Nenhum `panic` atravessa o limite FFI — use o `guard()` de `ffi.rs`.
5. Não editar arquivos em `test-corpus/` para fazer um teste passar. Se o esperado mudou, mude o teste explicitamente e diga por quê.
6. Mensagens de erro em português, voltadas a quem está diagnosticando: dizer o que falhou **e** o que verificar.
7. Não introduzir `flutter_rust_bridge` nem `qpdf` no spike. As duas ausências são deliberadas e estão justificadas no README.
8. Toda operação nova sobre páginas, na v1, entra como `Comando` com teste de desfazer/refazer.

## Contexto de produto

Está em `../docs/`. Antes de sugerir funcionalidade, escopo ou modelo de cobrança, leia:

- `pesquisa-fundacao.md` — necessidades reais dos usuários e armadilhas do formato PDF
- `v1-escopo-trial-arquitetura.md` — escopo **congelado** da v1 e a arquitetura
- `distribuicao-licenciamento.md` — canais, trial e licenciamento
- `pipeline-desenvolvimento-ia.md` — como este projeto é conduzido e medido

O escopo da v1 está congelado. Se algo parecer que deveria entrar, a resposta padrão é não — registre em "Onda 2" e siga.
