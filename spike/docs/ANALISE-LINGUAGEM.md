# A troca de linguagem — o que eu testei e o que concluí

**Data:** 18/08/2026 · Pergunta: *trocar Rust por uma linguagem que o ambiente consiga compilar tornaria as iterações mais viáveis?*

---

## 1. O que está bloqueado, de fato

Testei em vez de supor:

| recurso | resultado |
|---|---|
| `crates.io` (Rust) | **bloqueado** (403) |
| `registry.npmjs.org` (Node) | **bloqueado** (403) |
| `proxy.golang.org` (Go) | **bloqueado** (403) |
| `dl.google.com` — Android NDK | **bloqueado** |
| SDK do Flutter | ausente, e os hosts de download estão bloqueados |
| PyPI (Python) | **funciona** |
| `git clone` do GitHub | **funciona** |

**Trocar Rust por Go ou por JavaScript não resolveria nada** — os registros dessas linguagens estão igualmente bloqueados. Só Python passa.

E há um bloqueio maior que nenhuma linguagem contorna: **sem o NDK e sem um aparelho físico, eu não consigo gerar nem executar um APK, em linguagem nenhuma.** A verificação final do spike sempre foi, e continua sendo, na sua máquina. Uma linguagem "compilável aqui" encurtaria só a checagem de sintaxe — não fecharia o ciclo.

Ou seja: a premissa da pergunta não se sustenta. Mas a intuição por trás dela está certa, e aponta para uma decisão melhor.

---

## 2. A pergunta melhor: por que existe uma camada nativa?

O atrito real não é a linguagem — é o **FFI + cross-compilação sob o NDK**. Isso é caro em qualquer linguagem nativa, é a parte onde o desenvolvimento assistido por IA rende menos, e é o único risco sério do projeto.

E há uma saída que eu não tinha considerado com peso suficiente: **não ter camada nativa.**

### Flutter + Dart puro

| necessidade | pacote | licença | observação |
|---|---|---|---|
| renderizar miniaturas | `pdfrx` | **MIT** | embrulha o pdfium e **baixa e empacota os binários no momento do build**, para Android, Windows, Linux, macOS e Web. Você nunca toca no NDK |
| manipular páginas | `pdfrx` | MIT | anuncia reordenação de páginas, combinação de documentos e importação de imagem |
| manipular páginas (alternativa) | `syncfusion_flutter_pdf` | proprietária, **Community License gratuita** | Dart puro. Grátis para empresas com receita < US$ 1M, ≤ 5 desenvolvedores e ≤ 10 funcionários. Aplicativos comerciais pagos são explicitamente permitidos |

O `pdfrx` é o achado importante: ele resolve exatamente o problema que o spike existia para medir. O pdfium continua lá — mas empacotado por quem já resolveu o build.

### O que se perde ao tirar o Rust

**Desempenho bruto.** Dart é rápido o suficiente para o escopo da v1 (manipular a árvore de páginas é barato; o caro é renderizar, e isso continua sendo pdfium em C++ nos dois cenários). Só reavalie se documentos de milhares de páginas travarem.

**A proteção da licença.** Eu tinha recomendado enterrar a verificação no Rust por ser mais chato de patchear. Nuance que vale registrar: em release, o Flutter compila Dart em **código nativo AOT**, não bytecode — não é o alvo fácil que costuma-se imaginar. E, mais importante, com licença por plataforma quem valida é a Play e a Microsoft Store, não o seu código. O argumento perdeu quase toda a força depois das decisões que você tomou.

**Nada de desacoplamento.** Um domínio em Dart puro continua puro: sem `import 'package:flutter/...'`, testado com `dart test`, headless. O princípio sobrevive inteiro — só muda a linguagem em que ele é escrito.

### O que se ganha

Sem NDK, sem cargo-ndk, sem FFI, sem gerenciar ponteiros através de um limite, sem `// AJUSTE:` adivinhado, uma linguagem em vez de duas, e um ciclo de iteração de segundos em vez de minutos. Para um utilitário de preço baixo cujo objetivo é **entregar rápido e validar um pipeline**, é provavelmente a decisão de maior alavancagem disponível.

---

## 3. Recomendação

**Flutter + Dart puro, com `pdfrx` para render e manipulação.** Verifique primeiro se as APIs de manipulação do `pdfrx` (MIT) cobrem o escopo congelado da v1; se não cobrirem, o `syncfusion_flutter_pdf` fecha a lacuna sob a Community License, para a qual você se qualifica hoje.

O ponto de atenção da Syncfusion é honesto: é licença proprietária com condições de elegibilidade. Se o pdfKit crescer além de US$ 1M de receita, você paga — o que seria um bom problema. Mas prefira o `pdfrx` puro se ele der conta, porque MIT não tem condição nenhuma.

**Mantenha o Rust como plano B**, não descartado. Se um gargalo real de desempenho aparecer, a arquitetura de portas permite trocar o adaptador de motor sem mexer no domínio — que é exatamente o retorno que ela foi feita para dar.

O spike em `spike/` continua válido como plano B. Mas o spike **novo** e mais barato passa a ser: `flutter create`, adicionar `pdfrx`, abrir um PDF e mostrar uma miniatura num aparelho. Se isso rodar, o maior risco do projeto evaporou.

---

## 4. O que eu posso fazer daqui, em qualquer cenário

Python funciona neste ambiente, e o `pikepdf` (que é o **qpdf 12.3.2** por baixo) está instalado. Isso me permite fazer a coisa mais útil possível à distância: **escrever e executar a implementação de referência.**

Está em `spike/referencia/referencia.py` e cobre o escopo congelado da v1 — mesclar, intercalar (com verso invertido), extrair, remover, girar, dividir por tamanho. Rodei contra o corpus e conferi o resultado página a página:

```
interleave_rev.pdf       F1, V1, F2, V2, F3, V3, F4, V4     <- o caso do scanner
interleave_dir.pdf       F1, V4, F2, V3, F3, V2, F4, V1
interleave_desigual.pdf  F1, M1, F2, M2, F3, M3, F4, M4, M5, M6
extrair [3,1,2,0]        M4, M2, M3, M1
remover {1,3,5}          M1, M3, M5
girar {0:90, 2:180}      rotações [90, 0, 180, 0]
dividir em 60 KB         3 partes: 117, 116 e 67 páginas (61357, 60930, 35288 bytes)
```

O `expected.json` guarda a impressão digital de cada página — do **conteúdo**, não do arquivo, porque dois PDFs corretos podem ter bytes diferentes (ordem de objetos, compressão, data de criação) e ainda assim estarem certos.

Isso vale independentemente da linguagem que você escolher: a implementação real só precisa reproduzir esses resultados. É o oráculo que permite ao agente verificar a si mesmo — que é, segundo `pipeline-desenvolvimento-ia.md`, a propriedade que faz o pipeline render.

Três decisões de comportamento que só apareceram por eu ter escrito o código, e que valem registrar:

1. **Intercalar com contagens diferentes** não dá erro: as páginas que sobram vão para o fim. Perder página seria pior que uma ordem imperfeita.
2. **Dividir por tamanho** só sabe o tamanho depois de serializar — não há fórmula. O algoritmo acumula até estourar e volta uma página.
3. **Uma página que sozinha estoura o limite** vira uma parte própria, maior que o pedido. Falhar seria pior.

Nenhuma das três estava especificada. É o tipo de coisa que a implementação de referência força você a decidir antes, em vez de descobrir num relato de bug.

---

## Fontes

- [pdfrx no pub.dev (MIT)](https://pub.dev/packages/pdfrx)
- [pdfrx — repositório e README](https://github.com/espresso3389/pdfrx)
- [syncfusion_flutter_pdf no pub.dev](https://pub.dev/packages/syncfusion_flutter_pdf)
- [Syncfusion Community License — elegibilidade](https://www.syncfusion.com/products/communitylicense)
- [pikepdf / qpdf](https://qpdf.readthedocs.io/en/stable/license.html)
