# Spike — checklist e relatório

Preencha enquanto roda. Este documento é o entregável do spike, não o código.

---

## 1. Pontos prováveis de ajuste no primeiro build

O código foi escrito sem poder ser compilado. Estes são os lugares onde o `pdfium-render` mudou de nome entre versões 0.8.x. Se o `cargo build` reclamar, é quase certo que seja um destes — e a correção costuma ser trocar um nome de método.

| arquivo | linha aproximada | o que pode mudar |
|---|---|---|
| `engine.rs` | `render_thumbnail` | `bitmap.as_raw_bytes()` pode se chamar `as_rgba_bytes()` ou `as_bytes()` |
| `engine.rs` | `merge` / `interleave` | `out.pages_mut()` pode ser só `out.pages()` |
| `engine.rs` | `interleave` | assinatura de `copy_page_from_document` (ordem e tipo dos índices) |
| `engine.rs` | `pdfium()` | `bind_to_library` / `pdfium_platform_library_name_at_path` |
| `engine.rs` | `render_thumbnail` | `pages.get(i)` pode esperar `u16` ou `PdfPageIndex` |
| `lopdf_engine.rs` | `match object.type_name()` | `Result<&[u8]>` (recente) vs `Result<&str>` (antigo) — troque `b"Catalog"` por `"Catalog"` |

Consulte `cargo doc --open -p pdfium-render` para a versão que o Cargo resolveu — é mais rápido que procurar na internet.

---

## 2. Checklist

### Toolchain
- [ ] `00-setup.ps1` passou sem pendências
- [ ] NDK instalado, versão: ______________
- [ ] `cargo-ndk` instalado
- [ ] `01-fetch-pdfium.ps1` baixou os três alvos

### Host (Windows) — antes do Android
- [ ] `cargo build` compilou (nº de ajustes necessários: ____)
- [ ] `02-testar-no-pc.ps1` imprimiu SPIKE VERDE
- [ ] `target-spike-out/merge.pdf` abre e tem 8 páginas
- [ ] `target-spike-out/interleave.pdf` está na ordem **F1,V1,F2,V2,F3,V3,F4,V4**
- [ ] os PDFs gerados abrem em **outro** leitor (Acrobat, Edge, Chrome) sem aviso

### Android — a pergunta de verdade
- [ ] `cargo ndk` cross-compilou para `aarch64-linux-android`
- [ ] tamanho do `libpdfkit_spike.so`: ________ MB
- [ ] APK instalou no aparelho
- [ ] passo 1 (pdfium carregou) — o `dlopen` funcionou dentro do APK
- [ ] passos 2 a 6 todos verdes
- [ ] aparelho testado: ______________ (Android ____)

### Números que interessam (do log do app)
| operação | tempo no aparelho |
|---|---|
| carregar pdfium | ______ ms |
| contar páginas (4 pág.) | ______ ms |
| miniatura 320 px | ______ ms |
| merge (8 pág.) | ______ ms |
| interleave (8 pág.) | ______ ms |
| abrir `grande.pdf` (300 pág.) | ______ ms |
| miniatura da página 300 | ______ ms |

> Referência para interpretar: se a miniatura passa de ~150 ms, a grade da v1 **precisa** de cache em disco e renderização cancelável desde o primeiro dia — não dá para deixar para depois.

---

## 3. A decisão de motor (o segundo resultado do spike)

Rode também o caminho alternativo:

```powershell
cd rust
cargo test --features lopdf-engine -- --nocapture
```

| critério | pdfium | lopdf |
|---|---|---|
| compilou sob o NDK? | | |
| páginas corretas na saída | | |
| tamanho do arquivo de saída | ______ bytes | ______ bytes |
| saída abre em outros leitores | | |
| tamanho que soma ao APK | | (zero — Rust puro) |

**Como decidir.** Se o `lopdf` der conta do escopo congelado da v1 — mesclar, reordenar, girar, remover, extrair, intercalar, dividir por tamanho — adote-o para escrita e deixe o pdfium só para renderizar miniaturas. Você elimina uma dependência C++ do caminho de escrita e o `qpdf` nunca entra no projeto.

O que você perde ao dispensar o `qpdf`: deduplicação de objetos, reparo de xref quebrado, linearização e criptografia. Para o escopo da v1 (que não tem senha nem compressão), isso é aceitável. Reavalie na Onda 2.

Decisão tomada: ______________________  Motivo: ______________________

---

## 4. Veredito

- [ ] **VERDE** — a toolchain fecha. Seguir para `pdfkit-domain`.
- [ ] **AMARELO** — fecha com ressalvas. Quais: ______________________
- [ ] **VERMELHO** — não fecha. Causa raiz: ______________________

Se vermelho, os planos B em ordem de custo:
1. trocar `pdfium-render` por FFI direto ao pdfium (menos açúcar, menos coisa para quebrar)
2. usar o `PdfRenderer` nativo do Android para miniaturas (via method channel) e Rust só para manipulação
3. rever a stack — mas só depois de esgotar 1 e 2

---

## 5. Métricas do pipeline (a linha que interessa a longo prazo)

Anote em `docs/metricas-pipeline.csv`:

```csv
data,categoria,tarefa,minutos_ate_verde,idas_e_voltas,linhas_aceitas,linhas_reescritas,observacao
2026-__-__,toolchain-nativa,spike android,,,,,
2026-__-__,nucleo-rust,ajustes de API do pdfium-render,,,,,
```

A previsão registrada antes de rodar foi: *toolchain nativa é onde a IA rende menos, e é onde deve haver mais atrito manual*. Anote se isso se confirmou — é exatamente o tipo de dado que se transfere para os próximos projetos.
