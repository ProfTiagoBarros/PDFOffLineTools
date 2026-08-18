# pdfKit — Pipeline de desenvolvimento assistido por IA

**Data:** 18/08/2026 · Objetivo declarado do projeto: além de arrecadar fundos, **validar o pipeline de desenvolvimento com IA**. Este documento trata disso como entregável de primeira classe, não como efeito colateral.

---

## 1. Por que este projeto é um bom banco de provas

Três propriedades tornam um projeto bom para desenvolvimento assistido por IA, e o pdfKit tem as três:

**Verificabilidade automática.** O agente precisa poder descobrir sozinho se acertou, sem você olhar. Núcleo Rust puro + CLI + corpus de PDFs difíceis dá exatamente isso: `cargo test` responde sim ou não. Um projeto onde só o olho humano diz se está certo desperdiça a maior parte da alavancagem.

**Determinismo.** Mesclar PDF é determinístico — mesma entrada, mesma saída, mesmo hash. Golden files funcionam de verdade aqui, o que é raro.

**Fronteiras estreitas.** A arquitetura de portas e adaptadores que já definimos produz módulos com interface pequena e responsabilidade única. Isso cabe no contexto e reduz a invenção de API.

E vale registrar onde a IA **não** vai brilhar, para você não interpretar isso como falha do pipeline:

- **Julgamento visual da UI.** Espaçamento, ritmo, o que "parece certo" num gesto de arrastar. O agente escreve o widget; você decide se ficou bom. Reserve seu tempo aqui — é onde ele é insubstituível.
- **Toolchain nativa.** NDK, cross-compilação de pdfium e qpdf, erros de linker. Problemas com pouca representação em texto e muito específicos do seu ambiente. Espere trabalho manual e não se assuste.
- **Decisões de produto.** Nesta conversa mesmo, o que mais mudou o projeto foi escopo, modelo de trial e canal de venda. Nenhuma delas é código.

---

## 2. Estrutura de repositório que ajuda o agente

- **`CLAUDE.md` na raiz**: comandos de build e teste, convenções e — o mais importante — o que **não** fazer. Exemplos reais para este projeto:
  - "Nunca adicione dependência de UI, Flutter ou I/O ao crate `pdfkit-domain`."
  - "Não use `unwrap()` nem `expect()` fora de testes."
  - "Toda operação nova sobre páginas entra como `Comando`, com teste de undo/redo."
  - "Não altere arquivos em `test-corpus/expected/` para fazer um teste passar."
- **`CLAUDE.md` por crate** quando a crate tiver regra própria (o `pdfkit-ffi`, por exemplo, tem regras de ownership que o domínio não tem).
- **Corpus versionado**: `test-corpus/` com os PDFs difíceis (scanner, xref quebrado, criptografado, com formulários, com assinatura, 1000+ páginas, nome acentuado) e `test-corpus/expected/` com hashes ou saídas de referência.
- **Um comando único que roda tudo**: `just check` → `fmt` + `clippy` + testes + corpus. O agente roda isso antes de dizer "pronto". Se existem quatro comandos, ele roda dois.
- **CI no Linux** para o núcleo (grátis e rápido); matriz Windows/Android só nas tags.

---

## 3. Ritmo de trabalho

- **Uma unidade de trabalho = um comportamento verificável**, não um módulo. Ruim: "implemente a exportação". Bom: "intercalar com o segundo arquivo em ordem inversa, com teste comparando contra `expected/interleave_rev.pdf`".
- **Peça o teste antes da implementação** quando o comportamento for sutil. Força a especificação a ficar explícita — e é aí que você descobre que não tinha decidido o que acontece com número ímpar de páginas.
- **Exija execução, não afirmação.** Faça o agente rodar o CLI contra o corpus e colar a saída real. Aceitar "implementei e deve funcionar" sem execução é a fonte número um de retrabalho.
- **Commits pequenos.** Revisar 80 linhas é revisão; revisar 800 é teatro de revisão.
- **Comece pelo núcleo, não pela UI.** O núcleo é onde a verificação automática existe, então é onde o pipeline rende mais. Chegar na UI com o domínio já sólido também torna a UI mais fácil.

---

## 4. Meça o pipeline — esse é o entregável que se transfere

Se validar o pipeline é objetivo declarado, meça de verdade. Um CSV por tarefa, cinco colunas, trinta segundos de preenchimento:

| campo | por que importa |
|---|---|
| categoria | núcleo Rust / ponte FFI / UI Flutter / toolchain nativa / licenciamento |
| tempo de relógio até "verde" | o número que interessa, não linhas de código |
| idas e voltas até passar nos testes | mede a qualidade da sua especificação tanto quanto a do agente |
| linhas aceitas vs. reescritas por você | onde a alavancagem é real |
| observação livre | onde as causas aparecem |

Depois de ~30 tarefas você terá a resposta que importa: **em quais categorias o pipeline te dá alavancagem real, e em quais você gasta mais tempo revisando do que gastaria escrevendo.**

Esse dado se transfere para os próximos projetos. O pdfKit pode vender bem ou mal — a planilha vale de qualquer jeito, e é provavelmente o retorno mais duradouro deste projeto.

---

## 5. Primeiro marco

Antes de qualquer código de produto, o spike de viabilidade Android, que também é o primeiro teste do pipeline:

> App Flutter vazio → botão → função Rust que abre um PDF com pdfium e mescla duas páginas com qpdf → rodando em Android físico, arm64.

É a tarefa de categoria "toolchain nativa", que é justamente onde eu espero mais atrito. Se ela sair rápido, ótimo sinal. Se travar, você descobriu no dia 5 e não no mês 4 — e já tem a primeira linha da planilha.
