# pdfKit — Pesquisa de necessidades, funcionalidades e arquitetura

**Data:** 18/08/2026 · **Status:** documento de fundação, anterior à implementação

---

## 1. O que a pesquisa mostrou

Cruzei reviews de usuários das ferramentas livres mais usadas (PDFsam, PDF Arranger, Stirling PDF), análises comparativas de mercado e a literatura sobre riscos de privacidade em conversores online. Três achados dominam tudo:

**a) O problema não é falta de recurso — é o modelo de interação.** A crítica mais repetida ao PDFsam Basic não é que falte função: é que a interface "exige que o usuário leia o que cada campo está pedindo" e que iniciantes se sentem "sobrecarregados pelas opções de configuração". Ou seja, a ferramenta obriga o usuário a *traduzir* uma intenção visual ("quero essas três páginas antes daquela") para uma linguagem de formulário (`1-3,5,8-10`). Esse é exatamente o tipo de carga cognitiva que você quer eliminar.

**b) Privacidade é o maior motivador não atendido.** Existe um corpo consistente de alertas sobre subir contrato, holerite, laudo médico ou documento de identidade para sites gratuitos de PDF — retenção de arquivos, termos de uso permissivos, servidores em jurisdições desconhecidas. E, no entanto, é o que as pessoas fazem, porque é o caminho mais curto. **Um app offline por construção não é um detalhe técnico do pdfKit — é a proposta de valor.** Ele precisa ser dito na interface, não só no README.

**c) O que os usuários chamam de "juntar PDF" quase nunca é só juntar.** É juntar *e* reordenar, *e* jogar fora as páginas em branco do scanner, *e* girar as que saíram deitadas, *e* fazer caber no limite de upload do portal. Ferramentas que tratam cada uma dessas como uma "ferramenta" separada obrigam o usuário a salvar, reabrir e recomeçar a cada passo. É aí que mora a frustração real.

---

## 2. As tarefas reais (jobs to be done), por frequência

| # | O que o usuário diz | O que ele realmente precisa |
|---|---|---|
| 1 | "Preciso juntar tudo num arquivo só" | Merge com **reordenação livre** entre documentos. Casos típicos: documentos pessoais (RG + CPF + comprovante de residência), prestação de contas com recibos, anexos de processo, capítulos de trabalho acadêmico |
| 2 | "Preciso mandar só uma parte" | Extrair páginas para um novo arquivo, sem alterar o original |
| 3 | "Preciso tirar essa página daqui" | Remover páginas — muitas vezes por privacidade (a página com o salário, com o CPF) |
| 4 | "O scanner bagunçou" | Girar, remover páginas em branco, corrigir a ordem. **Caso especialíssimo: scanner sem duplex gera um arquivo com as frentes e outro com os versos (em ordem inversa) — o usuário precisa intercalar.** Quase nenhuma ferramenta gratuita faz isso bem |
| 5 | "Não consegui anexar, passa do limite" | Comprimir ou dividir para caber em limite de e-mail/portal (2 MB, 5 MB, 10 MB). Motivo nº 1 de recorrer a sites online no Brasil |
| 6 | "Não pode ser alterado / precisa de senha" | Achatar (flatten), proteger com senha, remover senha que ele mesmo conhece, limpar metadados |

Note que **1 a 4 são todos a mesma operação mental**: "mexer nas páginas". Isso é a chave do design. Não são seis ferramentas — é uma mesa de trabalho onde páginas são objetos manipuláveis.

---

## 3. Armadilhas técnicas do formato PDF

Isso é o que separa um brinquedo de uma ferramenta em que as pessoas confiam. São problemas reais e bem documentados:

- **Campos de formulário colidem no merge.** Se dois PDFs têm um campo chamado `nome`, depois de mesclados eles passam a compartilhar valor — digitar em um preenche o outro. Solução: renomear campos com prefixo por documento de origem, ou oferecer achatar antes de mesclar. Precisa ser detectado e avisado.
- **Assinaturas digitais são invalidadas** por qualquer alteração no arquivo. Não há como evitar — o que dá para fazer é **detectar antes e avisar de forma clara**, oferecendo alternativas (manter o assinado como anexo, ou achatar a aparência visual da assinatura sabendo que perde a validade criptográfica). Ferramentas que fazem isso silenciosamente geram enorme frustração.
- **Bookmarks / índice** precisam ser remapeados para os novos números de página, não descartados. Usuários do PDFsam elogiam justamente a geração de índice ao mesclar.
- **Links internos e destinos nomeados** quebram ao reordenar/remover páginas.
- **Estrutura de tags (acessibilidade / PDF/UA)** e idioma do documento se perdem em bibliotecas descuidadas.
- **Inchaço de arquivo:** merge ingênuo duplica fontes e imagens embutidas. Precisa de deduplicação de objetos/streams — é a diferença entre sair com 4 MB ou 40 MB.
- **PDFs quebrados** (xref corrompido, gerados por impressoras baratas) são comuns. Precisa de modo de reparo tolerante, não de um stack trace.
- **PDFs criptografados** precisam ser detectados na abertura, com pedido de senha, e não falhar de forma obscura.
- **Documentos grandes** (500+ páginas): renderizar todas as miniaturas de uma vez trava o app — especialmente no Android. Miniaturas precisam ser preguiçosas, canceláveis e cacheadas em disco.

Sugiro tratar esses itens como **requisitos, não como polimento futuro**. Cada um deles é uma resenha de 1 estrela.

---

## 4. Funcionalidades recomendadas

### Onda 1 — o núcleo (é o que faz o produto existir)

Tudo isso opera sobre uma única mesa de trabalho, sem salvar/reabrir entre passos:

- Abrir N PDFs simultaneamente (arrastar, escolher, ou "abrir com" do sistema)
- Grade de miniaturas unificada, com **origem visível** (cor/borda/rótulo por documento de origem)
- Selecionar (clique, shift, ctrl, retângulo, toque longo no Android)
- **Reordenar arrastando**, inclusive entre documentos diferentes
- Remover páginas
- Extrair seleção para novo documento
- Girar 90° / 180° / 270°
- Duplicar página
- **Desfazer/refazer ilimitado**
- Exportar: um arquivo único, ou um arquivo por documento, ou por seleção
- **Nunca sobrescrever o original sem confirmação explícita**

### Onda 2 — os diferenciais de alto valor e baixo custo

Estes são baratos de implementar sobre a arquitetura certa e são exatamente o que falta nos concorrentes gratuitos:

- **Intercalar (zip merge)** — resolve o caso do scanner frente/verso, incluindo a opção "o segundo arquivo está em ordem inversa". Poucos fazem; quem precisa, precisa muito.
- **Dividir por tamanho máximo em MB** — "quebre isso em partes de até 5 MB". É como o usuário pensa; "dividir a cada N páginas" não é.
- **Comprimir com meta de tamanho** — o campo é "quero abaixo de ___ MB", e o app busca a qualidade que atende. Muito superior a "baixa/média/alta", que obriga o usuário a tentar e errar.
- **Detecção de páginas em branco**, com sugestão de remoção e revisão antes de aplicar
- **Seleção inteligente**: só ímpares, só pares, intervalo, "todas em paisagem", "todas em branco"
- Inserir imagens (JPG/PNG) como páginas e exportar páginas como imagem
- Numeração de páginas / carimbo Bates
- **Remover metadados** (autor, software, datas) — é privacidade concreta e barata
- Adicionar/remover senha; achatar formulários e anotações
- **Receitas** — salvar uma sequência de operações e reaplicá-la em lote em outros arquivos. É o recurso que transforma o app em ferramenta de trabalho, e sai quase de graça se você adotar a arquitetura de comandos da seção 6.

### Onda 3 — depois que o núcleo estiver sólido

- OCR (Tesseract) — pesado no Android; tratar como módulo baixável sob demanda
- Correção de scan: deskew, auto-crop, tons de cinza, limpeza de fundo
- Marca d'água, cabeçalho/rodapé
- **Redação de verdade** (remover o conteúdo, não desenhar um retângulo preto por cima) — é muito pedida e quase sempre implementada errada, inclusive por ferramentas pagas
- Comparação de duas versões do mesmo documento
- Assinatura visual (desenhar / imagem)
- Preenchimento de formulários
- Sumário automático ao mesclar (um bookmark por arquivo de origem)

### Fora de escopo — recomendação explícita

**Não faça edição de texto do conteúdo nem conversão para Word/Excel.** É um abismo de complexidade (reconstrução de layout, fontes embutidas, fluxo de texto) onde projetos independentes se afogam e nunca entregam o básico bem feito. Todo mundo que reclama de PDFsam por não converter para Word está pedindo um produto diferente. Deixe claro na comunicação o que o pdfKit é: **manipulação de páginas, offline, sem medo.**

---

## 5. UX de baixa carga cognitiva — decisões concretas

Princípios são baratos; abaixo estão as decisões de interface que os materializam.

**1. Objeto primeiro, verbo depois.** iLovePDF e PDFsam usam "escolha a ferramenta → escolha o arquivo". Isso exige que o usuário saiba o *nome* da operação antes de começar — carga cognitiva pura. O pdfKit deve usar "abra os arquivos → veja as páginas → aja sobre elas". O usuário reconhece, não recorda.

**2. Um único modo.** Não há telas separadas de "mesclar", "dividir", "girar". Há a mesa de páginas. Dividir é "selecionar e extrair". Mesclar é "abrir dois e exportar como um". Isso elimina o mapa mental de navegação inteiro.

**3. Manipulação direta acima de formulários.** Nada de `1-3,5,8-10` como entrada principal. Esse campo pode existir como acelerador para usuário avançado, escondido atrás de um "selecionar por intervalo", nunca como caminho obrigatório.

**4. Barra de ação contextual.** Quando há seleção, aparece uma barra com as ações possíveis sobre ela. O usuário descobre o que pode fazer olhando, não procurando em menus. Máximo de 5–6 ações primárias visíveis; o resto atrás de "Mais".

**5. Desfazer ilimitado + originais intocados = eliminação do medo.** Medo é o maior gerador de carga cognitiva em ferramenta destrutiva. Se o usuário sabe que nada é perdido, ele explora em vez de ler manual. Isso vale mais que qualquer tooltip.

**6. Estado sempre visível.** "12 páginas selecionadas · resultado terá 34 páginas · ~2,3 MB estimado". Elimina a necessidade de simular mentalmente o efeito da ação.

**7. Zero configuração antes do primeiro sucesso.** Abriu, viu as páginas. Sem assistente, sem escolha de perfil, sem cadastro.

**8. Exportação com pré-visualização.** Uma tela só de saída, mostrando exatamente quais arquivos vão ser criados e onde.

**9. Toque e mouse na mesma malha.** Alvos ≥ 48 dp, seleção por toque longo, arrastar com auto-scroll nas bordas. No desktop, a mesma grade responde a mouse (arrastar, retângulo) e teclado (setas, Shift, Ctrl+A, Delete). Não faça duas UIs — faça uma que respeita ambos os apontadores.

**10. Acessibilidade desde o começo.** Navegação completa por teclado; leitor de tela anuncia "Página 3 de 12, documento contrato.pdf, girada 90°". Contraste adequado; não use *só* cor para indicar documento de origem (adicione rótulo).

**11. Privacidade dita em voz alta.** Um indicador permanente e discreto: "Processado no seu dispositivo — nada é enviado". É o principal diferencial; precisa ser visível.

**12. pt-BR primeiro, i18n desde o dia 1.** Extrair strings desde o primeiro commit custa nada; retrofitar custa caro.

---

## 6. Arquitetura — desacoplamento do visual

### O modelo central: a mesa é uma lista, não um arquivo

A decisão arquitetural mais importante: **nenhuma escrita em PDF acontece até a exportação.** O estado da sessão é uma lista imutável de referências:

```
PageRef {
  sourceDocId: DocId      // qual PDF de origem
  sourceIndex: Int        // índice da página no original
  rotation: Int           // 0/90/180/270, acumulado
  // futuro: crop, escala
}

Sessao {
  documentos: Map<DocId, DocumentoFonte>   // só metadados + handle
  paginas: List<PageRef>                   // a mesa
  selecao: Set<Int>
}
```

Consequências diretas dessa escolha:

- Reordenar 800 páginas é reordenar uma lista — instantâneo, mesmo no Android
- Desfazer/refazer sai de graça
- Miniaturas viram cache indexado por `(sourceDocId, sourceIndex, rotation)`
- A exportação é uma única operação de escrita, otimizável (dedup de fontes, remapeamento de bookmarks) num só lugar

### Camadas

```
core-domain      → modelo puro, zero I/O, zero UI, 100% testável
core-commands    → Comando: Sessao -> Sessao (Mover, Remover, Inserir,
                   Girar, Intercalar, Dividir). Pilha de undo = lista de comandos.
                   Serializável ⇒ vira "receita" e vira linha de comando.
ports            → interfaces: PdfReader, PdfWriter, ThumbnailRenderer,
                   FileStore, JobRunner, Logger
adapters         → implementações: biblioteca PDF escolhida; SAF no Android,
                   filesystem no desktop
presentation     → store/ViewModel: expõe um UiState imutável + recebe intents.
                   Sem tipos de UI aqui.
ui               → Compose/Flutter/o que for. Função pura do UiState.
```

### O teste de fogo do desacoplamento

**Construa um CLI de verdade** (`pdfkit merge a.pdf b.pdf --interleave -o saida.pdf`) usando só `core` + `adapters`. Não como brinde: como *segundo cliente*. Um núcleo que só tem um consumidor sempre vaza suposições de UI. Com dois consumidores, o vazamento aparece na hora da compilação. Bônus: o CLI serve para testes de regressão automatizados sobre um corpus de PDFs difíceis.

### Opções de stack

| | Stack | A favor | Contra |
|---|---|---|---|
| **A** | **Kotlin Multiplatform + Compose Multiplatform** | Um núcleo Kotlin roda em Android nativo e em JVM (Windows/Linux). Android é cidadão de primeira classe, não porte. Apache PDFBox / PdfBox-Android (Apache 2.0) cobre manipulação | Desktop precisa de JVM empacotada (jpackage) → instalador maior. Ecossistema desktop menos maduro que o mobile |
| **B** | **Flutter + núcleo em Dart ou Rust** | UI uniforme e fluida nas três plataformas; rolagem de miniaturas excelente; binários nativos leves. `pdfrx`/pdfium via FFI para renderizar | Manipulação de PDF exige FFI (qpdf ou lopdf em Rust) — mais atrito na camada de adapters |
| **C** | **Núcleo Rust + UI nativa por plataforma** | Desacoplamento e desempenho máximos; núcleo verdadeiramente independente | Custo de desenvolvimento bem maior; três UIs para manter |

Para um projeto que precisa entregar Windows + Linux + Android com um time pequeno, **A ou B**. A escolha depende mais de qual linguagem você quer manter por anos do que de capacidade técnica — as duas dão conta.

### Licenças das bibliotecas PDF — atenção

Isso define o que você pode fazer com o produto depois:

- **pdfium** — BSD (Google/Chromium). Renderização excelente. Livre inclusive para uso comercial fechado
- **Apache PDFBox / PdfBox-Android** — Apache 2.0. Manipulação (merge, split, formulários, criptografia). Sem restrição
- **qpdf** — Apache 2.0 (era Artistic 2.0 em versões antigas). Transformação preservando conteúdo, reparo, linearização. Excelente para o motor de escrita
- **MuPDF / PyMuPDF** — **AGPL**. Uso fechado exige licença comercial da Artifex. Evite se houver qualquer chance de versão proprietária
- **iText** — AGPL/comercial. Mesma ressalva
- **PDFtk** — GPL

Combinação recomendada e segura: **pdfium para renderizar miniaturas + PDFBox ou qpdf para manipular e escrever.**

---

## 7. O que definir antes da primeira linha de código

1. **Licenciamento do pdfKit** — aberto ou fechado? Muda a escolha de biblioteca (elimina ou não MuPDF/iText).
2. **Stack** (A, B ou C acima).
3. **Público** — uso pessoal/doméstico ou escritório/profissional? Muda a prioridade de lote, receitas e carimbo Bates.
4. **Escopo da v1** — sugiro fechar exatamente na Onda 1 + intercalar + dividir por tamanho, e resistir a tudo mais até isso estar sólido nas três plataformas.

---

## Fontes

- [PDFsam Basic — reviews de usuários (Capterra)](https://www.capterra.com/p/182728/PDFsam-Basic/reviews/)
- [PDFsam vs PDF Arranger — comparação (SaaSHub)](https://www.saashub.com/compare-pdfsam-vs-pdf-arranger)
- [Why You Should Never Use Free Online PDF Converters (How-To Geek)](https://www.howtogeek.com/why-i-never-use-free-online-pdf-converters/)
- [Think Before You Upload: Why Offline PDF Tools Are the Safer Choice](https://pdfblog.com/2025/05/08/think-before-you-upload-why-offline-pdf-tools-are-the-safer-choice/)
- [Free Online PDF Converters — riscos de privacidade](https://onlinedocumentviewer.com/en/blog/free-online-pdf-converters-data-privacy-risks)
- [Merging Digitally Signed Documents (Datalogics KB)](https://kb.datalogics.com/article/merging-digitally-signed-documents-flattening-digital-signatures-to-page-content-164.html)
- [STOP Merge Form Fields when combining PDFs (Adobe Community)](https://community.adobe.com/questions-9/stop-merge-form-fields-when-combining-pdfs-1304142)
- [Merge PDFs keeping forms and bookmarks intact (VeryPDF KB)](https://www.verypdf.com/wordpress/202504/how-to-merge-pdf-documents-and-keep-original-forms-and-bookmarks-intact-48863.html)
- [Survey of Open-Source PDF Solutions (PDF Association)](https://pdfa.org/wp-content/uploads/2021/06/Survey-of-OpenSource-Solutions.pdf)
- [Licença do qpdf](https://qpdf.readthedocs.io/en/stable/license.html)
- [Licença do MuPDF](https://mupdf.readthedocs.io/en/1.27.0/license.html)
- [Licença do pdfium](https://pdfium.googlesource.com/pdfium/+/main/LICENSE)
- [Access documents from shared storage — Android SAF](https://developer.android.com/training/data-storage/shared/documents-files)
- [Compose Multiplatform vs Flutter em 2026](https://medium.com/@androidlab/compose-multiplatform-vs-flutter-in-2026-the-cross-platform-battle-that-actually-matters-ec29a06df464)
- [Stirling-PDF — alternativas e conjunto de recursos (AlternativeTo)](https://www.alternativeto.net/software/stirling-pdf/)
