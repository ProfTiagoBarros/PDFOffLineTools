# pdfKit v1 — Escopo, monetização e arquitetura Flutter + Rust

**Data:** 18/08/2026 · **Decisões travadas:** Flutter + Rust · produto pago com trial · uso pessoal e profissional · escopo = Onda 1 + intercalar + dividir por tamanho

---

## 1. Escopo congelado da v1

**Dentro:**

- Abrir N PDFs simultaneamente (arrastar, seletor de arquivos, "abrir com" do sistema)
- Mesa de miniaturas unificada, com origem visível por documento
- Seleção: clique, Shift, Ctrl, retângulo, toque longo (Android)
- Reordenar arrastando, inclusive entre documentos
- Remover páginas
- Extrair seleção para novo documento
- Girar 90° / 180° / 270°
- Duplicar página
- Desfazer/refazer ilimitado
- **Intercalar (zip merge)**, com opção "segundo arquivo em ordem inversa"
- **Dividir por tamanho máximo em MB**
- Exportar: arquivo único, um por documento, ou por seleção
- Nunca sobrescrever o original sem confirmação explícita
- Detecção e aviso de: PDF criptografado, formulários com campos colidentes, assinatura digital que será invalidada

**Fora da v1 (registrado para não voltar como discussão):** OCR, compressão por qualidade, marca d'água, redação, deskew, numeração de páginas, receitas em lote, comparação, assinatura, preenchimento de formulário, sumário automático.

**Critério de "pronto":** o mesmo binário de núcleo passa a mesma suíte de testes nos três sistemas, sobre um corpus de PDFs difíceis (gerados por scanner, com xref quebrado, criptografados, com formulários, com 1000+ páginas, com nomes de arquivo acentuados).

---

## 2. Estratégia de trial

### 2.1 O princípio

**Cobre a saída, não a experiência.** Tudo antes do botão Exportar é ilimitado e gratuito: abrir quantos PDFs quiser, ver todas as miniaturas, reordenar, girar, remover, intercalar, dividir, desfazer. O usuário monta o trabalho inteiro e *vê o resultado na tela*. A cobrança acontece exatamente no ponto de valor — o arquivo saindo.

Isso resolve os dois objetivos ao mesmo tempo: ele testa 100% das funcionalidades sem atrito, e não consegue usar para nada que importe.

### 2.2 O modelo: orçamento vitalício de 15 páginas exportadas

- Na primeira execução o usuário recebe **15 páginas de exportação**, para gastar como quiser: uma exportação de 15, ou cinco de 3.
- **Contador sempre visível**, discreto, desde o primeiro segundo: *"Teste — restam 15 páginas de exportação"*. Nada de descobrir o limite só ao clicar em Exportar; isso gera raiva, não conversão.
- Cada exportação mostra o custo antes de confirmar: *"Isso vai usar 8 das suas 12 páginas restantes."*
- **Sem prazo de validade.** Prazo (7/14/30 dias) gera abandono: o usuário instala, não tem trabalho para fazer naquela semana, o teste expira e ele nunca volta. Sem prazo, o app fica instalado e a barreira aparece no momento exato em que ele precisa — que é quando ele está disposto a pagar.
- Exportações no trial **não levam marca d'água**. O objetivo é provar qualidade. A escassez é a barreira, não a degradação.

**Por que orçamento vitalício e não "15 páginas por arquivo, ilimitado"**: a segunda opção parece generosa, mas entrega o produto de graça. Juntar RG + CPF + comprovante são 3 páginas — o caso de uso mais comum do mundo caberia para sempre no limite. O orçamento fecha esse vazamento.

### 2.3 Depois do orçamento esgotado

Não bloqueie o app inteiro. Mantenha:

- Toda a mesa de trabalho funcionando (ele continua podendo montar e ver)
- **"Exportar amostra"**: só a primeira e a última página do resultado, com marca d'água. Prova que funciona, não entrega o trabalho.
- Um caminho de compra de um clique, na tela, sem sair do app

### 2.4 Anti-abuso — sendo honesto sobre o que é possível

**Não existe proteção à prova de bala em software que roda na máquina do usuário e precisa funcionar offline.** Quem tiver disposição e ferramenta vai contornar. O objetivo realista é: **tornar o contorno mais caro e chato do que pagar, para o usuário mediano.** Otimize para o usuário comum, não para quem patcheia binário — este último nunca ia pagar de qualquer forma.

As camadas, em ordem de custo-benefício:

#### Camada 1 — o saldo mora no servidor, não no disco (a que realmente resolve)

Reinstalar não devolve nada porque **o saldo nunca esteve no dispositivo**. Na primeira execução o app calcula uma impressão digital estável, registra no seu servidor e o servidor é dono do contador. Cada exportação de trial pede um token de consumo.

Impressão digital por plataforma:

| Sistema | Fonte | Estabilidade |
|---|---|---|
| Windows | `MachineGuid` (HKLM\SOFTWARE\Microsoft\Cryptography) + UUID da placa-mãe via WMI + serial do volume | Sobrevive a reinstalação; muda em formatação/troca de hardware |
| Linux | `/etc/machine-id` (ou `/var/lib/dbus/machine-id`) + `product_uuid` do DMI | Sobrevive a reinstalação do app; muda em reinstalação do SO |
| Android | `Settings.Secure.ANDROID_ID` | **Persiste através de desinstalar/reinstalar** desde o Android 8, desde que o nome do pacote e a chave de assinatura sejam os mesmos. Só reseta em factory reset ou rotação de chave |

O caso do Android é o melhor dos três — o comportamento que você quer é o padrão da plataforma. Combine 2–3 fontes por sistema, faça hash (nunca envie os valores crus) e envie só o hash.

#### Camada 2 — e-mail para ativar o trial

O app abre e funciona sem cadastro. O e-mail é pedido apenas para **ativar as 15 páginas**. Um e-mail = um trial. Combinado com a impressão digital, cobre os dois vetores comuns: reinstalar (pega o fingerprint) e trocar de máquina (pega o e-mail). Use verificação por link/código para bloquear e-mail descartável em massa, e uma lista de domínios temporários.

#### Camada 3 — a inversão elegante: **offline é benefício da versão paga**

O trial precisa de internet para consumir saldo. A versão paga funciona **100% offline, para sempre**. Isso é honesto, é fácil de comunicar e transforma a restrição técnica em argumento de venda:

> *"No teste, contamos as páginas no nosso servidor. Ao comprar, o pdfKit nunca mais precisa de internet — seus documentos jamais saem do seu aparelho."*

Combina perfeitamente com a proposta de valor de privacidade que a pesquisa apontou como o maior diferencial não atendido.

#### Camada 4 — rastros locais redundantes (atrito barato)

Além do servidor, deixe marcas fora do diretório do app, que uma desinstalação normal não remove:

- **Windows:** chave em `HKCU\Software\<nome neutro>` + arquivo em `%LOCALAPPDATA%`
- **Linux:** `~/.config/` e `~/.local/share/` com nome distinto do binário
- **Android:** o **Auto Backup** da conta Google restaura os `SharedPreferences` do app após reinstalação — mecanismo pronto, custo zero. Está ligado por padrão

Nenhum deles é confiável isoladamente. São camadas de atrito, e é assim que devem ser tratados: se o servidor e o rastro local discordarem, o servidor manda.

#### Camada 5 — licença paga assinada, verificada offline

- Você gera um arquivo de licença assinado com **Ed25519** (chave privada só no seu servidor) contendo e-mail, impressão digital, plano e data.
- O app verifica com a chave pública **embutida no binário Rust**.
- Ativação exige internet uma vez; depois disso, verificação local para sempre.
- O servidor limita ativações por chave (sugestão: 3 dispositivos — cobre desktop de casa, trabalho e celular, que é exatamente o caso de uso "pessoal e profissional").

#### Camada 6 — onde colocar a verificação

**No núcleo Rust, acoplada ao caminho de escrita do PDF** — nunca um `if (isPago)` isolado no Dart. Duas razões: código Rust compilado é bem mais chato de patchear que Dart, e uma checagem entrelaçada com a geração do arquivo não pode ser removida com um `nop`. Faça a função de exportação *depender* de dados derivados da licença, não apenas consultá-la.

#### O que **não** fazer

Ofuscação pesada, anti-debug, checagens espalhadas pelo binário, packers. Custo alto, retorno baixo, e o preço é pago pelo **cliente pagante**: falsos positivos, antivírus reclamando, travamentos difíceis de diagnosticar. É o caminho clássico de piorar o produto para os 95% honestos a fim de irritar os 5% que não iam pagar.

### 2.5 Embalagem e preço (hipótese a validar)

- **Licença perpétua** com 1 ano de atualizações, em vez de assinatura. Para app de utilidade offline, a rejeição a "mais uma assinatura" é alta, e a proposta "compra uma vez, funciona para sempre, sem internet" é coerente com o resto do posicionamento.
- **Uma licença cobre os três sistemas.** É um argumento de venda forte e praticamente ninguém oferece.
- Nível "Profissional" fica reservado para a Onda 2 (receitas em lote, carimbo Bates, OCR) — dá para onde crescer sem precisar acertar o preço agora.

**Atenção no Android:** o Google Play exige o Play Billing para bens digitais. As exceções de billing alternativo valem hoje para EEE, EUA, Índia e Coreia do Sul — **o Brasil não está na lista**. Na prática: ou você vende Android via Play Billing (pagando a taxa) e desktop pelo seu site, ou distribui o APK fora da Play. Vale decidir isso antes de modelar o servidor de licenças, porque muda o fluxo de ativação.

---

## 3. Arquitetura Flutter + Rust

### 3.1 Estrutura

```
pdfkit/
├── core/                       # workspace Rust
│   ├── pdfkit-domain/          # Sessao, PageRef, Comando. Zero I/O, zero FFI.
│   ├── pdfkit-engine/          # leitura/escrita PDF, render de miniatura
│   ├── pdfkit-license/         # Ed25519, fingerprint, contador de trial
│   ├── pdfkit-ffi/             # superfície exposta ao Dart (flutter_rust_bridge)
│   └── pdfkit-cli/             # SEGUNDO CLIENTE — o teste de fogo
└── app/                        # Flutter
    ├── lib/bridge/             # gerado pelo flutter_rust_bridge
    ├── lib/state/              # projeção do UiState + intents
    └── lib/ui/                 # widgets. Nenhuma regra de domínio aqui.
```

### 3.2 Quem é dono do estado

**O Rust.** A `Sessao` (lista de `PageRef`, seleção, pilha de undo) vive inteira no núcleo. O Dart recebe um `UiState` imutável projetado e envia intents. Consequência: o Dart não tem lógica de domínio nenhuma — o desacoplamento que você pediu vira estrutural, não uma convenção que se degrada com o tempo.

Uma exceção pragmática: durante o *arrastar*, o Flutter aplica a reordenação otimisticamente na sua lista local para o gesto ficar a 60 fps, e confirma no Rust ao soltar. Sem isso, cada quadro do gesto atravessa a ponte.

### 3.3 Bibliotecas

| Função | Escolha | Licença |
|---|---|---|
| Ponte Dart ↔ Rust | `flutter_rust_bridge` v2 (suporta async e streams — essencial para progresso de exportação e miniaturas) | MIT/Apache |
| Escrita e transformação de PDF | **qpdf** via FFI (crate `qpdf-rs`) | Apache 2.0 |
| Renderização de miniaturas | **pdfium** via crate `pdfium-render` | BSD |
| Manipulação leve / fallback | `lopdf` | MIT |
| Assinatura de licença | `ed25519-dalek` | BSD/Apache |

Por que qpdf como motor de escrita: ele já resolve deduplicação de objetos, reparo de xref quebrado, linearização e criptografia — exatamente as armadilhas listadas na pesquisa. Reimplementar isso em `lopdf` puro é meses de trabalho e é onde o projeto morreria.

### 3.4 Os dois riscos técnicos reais

**Risco 1 — cross-compilação para Android.** pdfium e qpdf são C/C++ e precisam ser compilados para `arm64-v8a`, `armeabi-v7a` e `x86_64` via NDK (`cargo-ndk`). Este é, de longe, o maior risco do projeto.

> **Faça um spike na primeira semana**, antes de qualquer UI: um app Flutter vazio, com um botão que chama uma função Rust que abre um PDF com pdfium, mescla duas páginas com qpdf e salva. Rodando num Android físico. Se isso funcionar, o resto é trabalho previsível. Se não funcionar, você descobriu no dia 5 e não no mês 4.

**Risco 2 — acesso a arquivos no Android (SAF).** O Rust não recebe caminhos utilizáveis no Android moderno. O padrão correto: o Dart abre o seletor via SAF, obtém um **file descriptor**, e passa o FD (não o caminho) para o Rust. Tanto pdfium quanto qpdf aceitam leitura por FD ou por memória. Desenhe a porta `FileStore` com isso em mente desde o começo — se ela assumir `String path`, vai ter que ser refeita.

### 3.5 Miniaturas

Ponto de vida ou morte da experiência com documentos grandes:

- Renderização **preguiçosa** — só o que está na viewport, com margem
- **Cancelável** ao rolar rápido
- Cache em disco indexado por `(hash do documento, índice, rotação, largura)`
- Entregues ao Dart por **stream**, não por chamada síncrona
- Placeholder imediato com proporção correta, para o layout não pular

### 3.6 O teste de fogo

O `pdfkit-cli` não é um brinde: é o que impede o núcleo de absorver suposições da interface.

```
pdfkit merge frente.pdf verso.pdf --interleave --reverse-second -o final.pdf
pdfkit split entrada.pdf --max-size 5MB -o saida/
```

Um núcleo com um só consumidor sempre vaza. Com dois, o vazamento quebra a compilação. E o CLI vira a base dos testes de regressão automatizados sobre o corpus de PDFs difíceis.

---

## 4. Ordem sugerida de execução

1. **Spike de viabilidade Android** (pdfium + qpdf + Flutter num aparelho real) — antes de tudo
2. `pdfkit-domain` com testes: `Sessao`, `PageRef`, comandos, undo/redo. Cem por cento headless
3. `pdfkit-cli` com merge, intercalar, dividir por tamanho — validando o desacoplamento
4. `pdfkit-engine`: exportação com qpdf, avisos de formulário/assinatura/criptografia
5. Ponte + mesa de miniaturas no Flutter (desktop primeiro, é o ciclo de iteração mais rápido)
6. Gestos, seleção, drag & drop; depois adaptação para toque
7. Android: SAF, FDs, empacotamento
8. Licenciamento e trial por último — mas com a porta `License` desenhada desde o passo 2

---

## Fontes

- [Changes to Device Identifiers in Android O (Android Developers Blog)](https://android-developers.googleblog.com/2017/04/changes-to-device-identifiers-in.html)
- [Android 8.0 Behavior Changes](https://developer.android.com/about/versions/oreo/android-8.0-changes)
- [Understanding Google Play's Payments policy](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)
- [Offering an alternative billing system (Play Console Help)](https://support.google.com/googleplay/android-developer/answer/16497028?hl=en)
- [Licença do qpdf (Apache 2.0)](https://qpdf.readthedocs.io/en/stable/license.html)
- [Licença do pdfium (BSD)](https://pdfium.googlesource.com/pdfium/+/main/LICENSE)
- [Access documents from shared storage — Android SAF](https://developer.android.com/training/data-storage/shared/documents-files)
