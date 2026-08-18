# Levar o projeto para o Claude Code

**Boa notícia: já está tudo na sua máquina.** Tudo que produzimos foi gravado em `C:\Users\ogait\OneDrive\Documentos\DEV\pdfKit\` conforme foi sendo criado. Não há nada para exportar — falta só versionar e abrir.

---

## 1. Antes de tudo: tire o repositório do OneDrive

Este é o único passo que eu recomendo **não** pular.

Compilar dentro de uma pasta sincronizada dá dor de cabeça de verdade: `target/` do Rust e `build/` do Flutter geram dezenas de milhares de arquivos que o OneDrive tenta sincronizar enquanto o compilador ainda está escrevendo neles. O resultado são erros de arquivo em uso, builds que falham sem explicação e a sua cota de nuvem consumida por artefatos descartáveis.

```powershell
# mova para fora da sincronização
Move-Item "$env:USERPROFILE\OneDrive\Documentos\DEV\pdfKit" "$env:USERPROFILE\dev\pdfKit"
```

Se preferir manter no OneDrive, marque `target/` e `build/` como "Sempre manter neste dispositivo" **desligado** e exclua-os da sincronização — mas mover é mais simples e mais confiável.

---

## 2. Versione

O `.gitignore` já está pronto na raiz e cobre Rust, Flutter, os artefatos do spike e — importante — chaves de assinatura e `.env`, que nunca podem ir para o repositório.

```powershell
cd $env:USERPROFILE\dev\pdfKit
git init
git add .
git commit -m "fundacao: pesquisa, escopo congelado, arquitetura, spike e implementacao de referencia"
```

Repositório privado no GitHub, se quiser (o `gh` faz num comando):

```powershell
gh repo create pdfKit --private --source=. --push
```

---

## 3. Abra o Claude Code

```powershell
cd $env:USERPROFILE\dev\pdfKit
claude
```

Ele lê o `CLAUDE.md` da raiz automaticamente — que já contém o escopo congelado, as regras, os princípios de interface e o mapa dos documentos. **Não rode `/init`**: ele geraria um `CLAUDE.md` genérico por cima do que já está escrito.

O `spike/CLAUDE.md` também é lido quando você trabalha dentro daquela pasta, com as regras específicas do spike.

Primeira mensagem sugerida:

> Leia ESTADO.md e me diga qual é o próximo passo. Não escreva código ainda.

Se ele responder com o spike do `pdfrx` e a decisão de stack em aberto, o contexto chegou inteiro.

---

## 4. O que existe no repositório

```
CLAUDE.md                    regras estáveis — lido automaticamente pelo Claude Code
ESTADO.md                    onde estamos, decisões, próximo passo  <- ATUALIZE A CADA SESSÃO
docs/
  pesquisa-fundacao.md            necessidades dos usuários e armadilhas do PDF
  v1-escopo-trial-arquitetura.md  escopo congelado e arquitetura
  distribuicao-licenciamento.md   canais, trial e licenciamento
  pipeline-desenvolvimento-ia.md  como conduzir e medir o trabalho com IA
  metricas-pipeline.csv           a planilha do segundo objetivo do projeto
spike/
  README.md                  o spike Rust: cinco comandos
  docs/SPIKE.md              checklist e relatório para preencher
  docs/ANALISE-LINGUAGEM.md  por que a stack pode virar Dart puro
  referencia/referencia.py   o ORÁCULO: escopo da v1 em Python, verificado
  test-corpus/               PDFs de teste + saídas esperadas + expected.json
  rust/  app_overlay/  scripts/
```

---

## 5. Como manter isso funcionando

**`ESTADO.md` é o arquivo mais importante do repositório.** O `CLAUDE.md` guarda o que não muda; o `ESTADO.md` guarda o que muda. Terminou uma sessão de trabalho — mesmo curta — atualize as decisões, os riscos e o próximo passo. É a diferença entre a próxima sessão continuar de onde parou e ter que reconstruir o raciocínio.

**Peça execução, não afirmação.** Antes de aceitar "pronto", peça a saída real dos testes. É o que o `CLAUDE.md` manda, e é a regra que mais economiza retrabalho.

**Use o oráculo.** `spike/referencia/referencia.py` já define o resultado correto de cada operação da v1, verificado página a página. Qualquer implementação nova pode ser conferida contra ele automaticamente — que é justamente o que torna este projeto um bom banco de provas para o pipeline.

**Uma observação sobre sincronização:** as cópias destes documentos que ficaram no Projeto do claude.ai são separadas das do disco. A partir de agora, **trate o repositório como fonte da verdade** — senão as duas versões divergem sem ninguém perceber.
