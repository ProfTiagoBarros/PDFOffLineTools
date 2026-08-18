# pdfKit

Conjunto de ferramentas de manipulação de PDF para Android e Windows. Produto pago, de preço baixo, com teste gratuito. Funciona **inteiramente offline** — nenhum documento sai do aparelho, e isso é a proposta de valor, não um detalhe técnico.

Objetivo duplo do projeto: arrecadar fundos para projetos seguintes **e** validar o pipeline de desenvolvimento assistido por IA. O segundo objetivo é tão real quanto o primeiro — veja `docs/pipeline-desenvolvimento-ia.md`.

---

## Leia antes de propor qualquer coisa

Em ordem. São curtos e cada um responde uma pergunta diferente:

1. `ESTADO.md` — **comece aqui.** Onde o projeto está agora, o que já foi decidido e qual é o próximo passo.
2. `docs/pesquisa-fundacao.md` — necessidades reais dos usuários e as armadilhas do formato PDF
3. `docs/v1-escopo-trial-arquitetura.md` — escopo **congelado** da v1 e a arquitetura
4. `docs/distribuicao-licenciamento.md` — canais de venda, teste gratuito e licenciamento
5. `docs/pipeline-desenvolvimento-ia.md` — como este projeto é conduzido e medido
6. `spike/docs/ANALISE-LINGUAGEM.md` — por que a stack pode mudar de Rust para Dart puro

Não reabra decisões que estão nesses documentos sem um motivo novo. Se houver motivo novo, registre em `ESTADO.md` antes de mudar código.

---

## Escopo congelado da v1

Abrir N PDFs numa mesa única · miniaturas com origem visível · selecionar · reordenar arrastando entre documentos · remover · extrair · girar · duplicar · desfazer/refazer ilimitado · **intercalar (frente/verso, com verso invertido)** · **dividir por tamanho máximo em MB** · exportar.

Fora da v1: OCR, compressão, marca d'água, redação, deskew, numeração, receitas em lote, comparação, assinatura, formulários, sumário automático.

**Fora do produto, permanentemente:** edição de texto do conteúdo e conversão para Word/Excel. É um abismo de complexidade onde projetos independentes se afogam.

O escopo está congelado. Se algo parecer que deveria entrar, a resposta padrão é **não** — registre em "Onda 2" e siga.

---

## O oráculo

`spike/referencia/referencia.py` é a implementação de referência do escopo da v1, escrita em Python com pikepdf (qpdf por baixo), **executada e conferida página a página**. Ela define qual é o resultado correto de cada operação.

`spike/test-corpus/expected/expected.json` guarda a impressão digital de cada página de cada saída esperada — do **conteúdo**, não do arquivo, porque dois PDFs corretos podem ter bytes diferentes (ordem de objetos, compressão, data) e ainda assim estarem certos.

**A implementação real tem que reproduzir esses resultados.** É isso que permite verificar o trabalho automaticamente em vez de conferir no olho. Use.

Regras de comportamento que a referência já fixou:

- Intercalar com contagens diferentes **não** dá erro: o excedente vai para o fim. Perder página seria pior que uma ordem imperfeita.
- Dividir por tamanho não tem fórmula — só serializar e medir. Acumula até estourar e volta uma página.
- Uma página que sozinha estoura o limite vira uma parte própria, maior que o pedido. Falhar seria pior.

---

## Regras

1. O núcleo de domínio é **puro**: sem UI, sem I/O, sem dependência de plataforma. Testável headless. É a regra que sustenta a arquitetura inteira — se ela cair, o resto não importa.
2. A mesa de trabalho é uma **lista imutável de referências de página**. Nada é escrito em PDF até a exportação. É daí que vêm o desfazer de graça e o desempenho.
3. Toda operação sobre páginas entra como **comando**, com teste de desfazer/refazer.
4. Não editar arquivos em `spike/test-corpus/` para fazer um teste passar. Se o esperado mudou, mude o teste explicitamente e diga por quê.
5. Mensagens de erro em português, voltadas a quem está diagnosticando: dizer o que falhou **e** o que verificar.
6. **Executar, não afirmar.** Antes de dizer que uma tarefa está pronta, rodar os testes e colar a saída real. "Implementei e deve funcionar" não conta — é a fonte número um de retrabalho.
7. Commits pequenos. Revisar 80 linhas é revisão; revisar 800 é teatro de revisão.
8. Uma unidade de trabalho = um comportamento verificável, não um módulo. Ruim: "implemente a exportação". Bom: "intercalar com o segundo arquivo invertido, batendo com `expected/interleave_rev.pdf`".

---

## Princípios de interface

Não são preferências estéticas — saíram da pesquisa e explicam por que as ferramentas existentes frustram.

- **Objeto primeiro, verbo depois.** "Abra os arquivos → veja as páginas → aja sobre elas", nunca "escolha a ferramenta → escolha o arquivo". O usuário reconhece, não recorda.
- **Um único modo.** Não há telas de "mesclar" e "dividir". Há a mesa de páginas. Dividir é selecionar e extrair.
- **Manipulação direta acima de formulários.** Nada de `1-3,5,8-10` como caminho principal.
- **Desfazer ilimitado e originais intocados.** Medo é o maior gerador de carga cognitiva numa ferramenta destrutiva.
- **Estado sempre visível.** "12 páginas selecionadas · resultado terá 34 · ~2,3 MB".
- Alvos de toque ≥ 48 dp; a mesma grade responde a mouse e teclado no desktop.
- pt-BR primeiro, com as strings extraídas desde o primeiro commit.

---

## Onde a IA rende, e onde não

Registrado antes de começar, para ser conferido depois:

- **Rende:** lógica de domínio com verificação automática, testes, operações determinísticas sobre PDF, scripts.
- **Não rende:** julgamento visual da interface (espaçamento, ritmo, o que "parece certo" num gesto), toolchain nativa (NDK, linker, cross-compilação), e decisões de produto.

Nas categorias que não rendem, esperar trabalho manual é o comportamento correto — não é falha do pipeline.

Anote cada tarefa em `docs/metricas-pipeline.csv`. Depois de ~30 linhas o dado que interessa aparece: onde há alavancagem real e onde revisar custa mais que escrever.
