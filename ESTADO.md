# Estado do projeto

> Este é o documento que muda. `CLAUDE.md` guarda as regras estáveis; aqui fica onde estamos.
> **Atualize ao fim de cada sessão de trabalho.** É o que evita que a próxima sessão comece do zero.

**Última atualização:** 18/08/2026

---

## Onde estamos

Fase de fundação concluída. Pesquisa feita, escopo congelado, arquitetura desenhada, modelo de negócio definido, implementação de referência escrita e verificada.

**Nenhuma linha de código de produto foi escrita ainda** — e isso é intencional.

---

## Decisões tomadas

| # | decisão | motivo curto |
|---|---|---|
| 1 | Plataformas: **Android + Windows**. Linux fora da v1 | sem canal de venda definido; o núcleo continua portátil |
| 2 | Escopo congelado: Onda 1 + intercalar + dividir por tamanho | resistir a tudo mais até isso estar sólido nas duas plataformas |
| 3 | Fora permanentemente: edição de texto e conversão para Word/Excel | abismo de complexidade; é onde projetos independentes se afogam |
| 4 | Produto pago, preço baixo (faixa a validar: R$ 19,90–39,90) | objetivo é volume e caixa, não margem por unidade |
| 5 | Teste: **orçamento vitalício de 15 páginas exportadas**, sem prazo | limite por arquivo entregaria o produto de graça (juntar 3 documentos é o caso mais comum) |
| 6 | Tudo grátis até o botão Exportar | testa 100% da experiência; a cobrança acontece no ponto de valor |
| 7 | **Licença separada por plataforma** | cancela contas, login e servidor de identidade inteiros |
| 8 | **Sem servidor na v1** | a preço baixo, o servidor custa mais que a pirataria que evita. Contador local + Auto Backup (Android) e registro (Windows) |
| 9 | Canais: **Google Play + Microsoft Store**. Site próprio na v1.1 | ambos com custo fixo zero; o site exige certificado de ~US$ 220/ano antes da primeira venda |
| 10 | Verificação de licença acoplada ao caminho de escrita, não um `if` isolado | remover uma checagem entrelaçada dá muito mais trabalho |

---

## A decisão em aberto — a única que importa agora

**Stack: Rust + Flutter (planejado) ou Flutter + Dart puro (recomendado)?**

O plano original era um núcleo Rust chamado via FFI, com pdfium para render e possivelmente qpdf para escrita. O spike em `spike/` foi escrito para testar exatamente isso e **está pronto para rodar**, mas nunca foi executado.

Depois disso apareceu uma alternativa que muda o cálculo: o pacote **`pdfrx`** (MIT) embrulha o pdfium e **baixa e empacota os binários no momento do build** para Android, Windows e Linux. Nunca se toca no NDK. Ele também anuncia reordenação de páginas e combinação de documentos, além do render.

Se o `pdfrx` cobrir o escopo congelado, some o maior risco do projeto — e com ele o Rust, o cargo-ndk, a camada FFI e a cross-compilação. Se não cobrir, `syncfusion_flutter_pdf` (Dart puro) fecha a lacuna sob a Community License, para a qual o projeto se qualifica hoje (< US$ 1M de receita, ≤ 5 desenvolvedores) — mas é licença proprietária com condições, então prefira `pdfrx` puro se ele der conta.

Análise completa em `spike/docs/ANALISE-LINGUAGEM.md`.

**Próximo passo:** o spike barato. `flutter create`, adicionar `pdfrx`, abrir um PDF e mostrar uma miniatura num Android físico. Se rodar, verificar quais operações do escopo congelado a API do `pdfrx` cobre — e aí a decisão de stack se toma sozinha.

Se der errado, o spike Rust em `spike/` continua válido como plano B: `spike/README.md` tem os cinco comandos.

---

## Riscos conhecidos

| risco | estado |
|---|---|
| Cross-compilação sob o NDK | **em aberto** — é o que os dois spikes existem para medir |
| Miniaturas travarem em documentos de 300+ páginas | mitigação prevista: render preguiçoso, cancelável, com cache em disco |
| API do `StoreContext` do Windows a partir do Flutter | exige camada C++/WinRT; é o item menos trivial do canal Microsoft |
| Merge quebrar formulários e assinaturas | detectar e **avisar** antes; nunca alterar em silêncio |
| Preço errado | hipótese, não receita — validar com as primeiras semanas de venda |

---

## Pendências operacionais

- [ ] Decidir a stack (acima)
- [ ] Conta de desenvolvedor no Google Play (US$ 25, uma vez)
- [ ] Conta de desenvolvedor individual na Microsoft Store (gratuita)
- [ ] Definir nome público e identidade visual do app
- [ ] Primeira linha em `docs/metricas-pipeline.csv`

---

## Registro de sessões

| data | o que aconteceu |
|---|---|
| 18/08/2026 | Pesquisa de fundação; escopo congelado; arquitetura; modelo de trial e canais; spike Rust escrito (não executado); implementação de referência em Python escrita e **verificada**; alternativa Dart puro levantada |
