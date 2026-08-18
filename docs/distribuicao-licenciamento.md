# pdfKit — Distribuição e licenciamento (revisão para v1 enxuta)

**Data:** 18/08/2026 · **Substitui a versão anterior deste documento**

**Contexto que mudou tudo:** preço baixo, licença separada por plataforma, Linux fora da v1, e o objetivo real do projeto é **arrecadar fundos e validar o pipeline de desenvolvimento com IA**. Isso não é um detalhe — inverte a economia de várias decisões que eu tinha recomendado antes. Abaixo está o plano revisado, com as três mudanças explicadas.

---

## 1. Revisão 1 — elimine o servidor da v1

Eu havia proposto um servidor guardando o contador do trial, com verificação por e-mail. **Com preço baixo e num projeto cujo objetivo é gerar caixa, isso está economicamente invertido:**

- Servidor é custo recorrente, superfície de manutenção e ponto de falha — num app cuja proposta de valor é justamente funcionar offline.
- Pedir e-mail antes de testar é matador de conversão. Para um app de R$ 25, a fricção espanta mais compradores do que os contornos que evita.
- Faça a conta: se o app custa R$ 25 e o servidor custa R$ 30/mês, você precisa de mais de uma venda por mês só para financiar a defesa contra gente que não ia comprar.

**No lugar, use o que cada plataforma já te dá de graça:**

| Plataforma | Contador do trial | Custo |
|---|---|---|
| Android | `SharedPreferences` + **Auto Backup** da conta Google (ligado por padrão). Reinstalar não zera, porque o backup restaura. Reset de fábrica zera — tudo bem | zero |
| Windows (Store) | Registro em `HKCU\Software\<nome>` + arquivo em `%LOCALAPPDATA%`, fora da pasta do app. Desinstalação normal não remove | zero |

E assuma a postura certa em voz alta: **a preço baixo, o trial não é uma fechadura — é um pedágio.** Quem contorna um pedágio de R$ 25 nunca ia pagar de qualquer forma. O trial existe para deixar o comprador honesto confortável, não para deter o determinado.

O modelo do trial em si permanece igual e continua bom: tudo livre até o botão Exportar, orçamento vitalício de 15 páginas exportadas, contador sempre visível, sem prazo de validade, sem marca d'água, e "exportar amostra" (primeira e última página, com marca d'água) depois de esgotado.

---

## 2. Revisão 2 — adie a venda direta no site para a v1.1

Você quer vender no seu site para Windows. Vale a pena, mas **não como custo fixo anterior à primeira venda**:

- Certificado OV: ~US$ 220/ano, com token de hardware obrigatório desde 2023. O Azure Artifact Signing (~US$ 10/mês) **não atende pessoa física fora de EUA e Canadá** — Brasil está fora.
- Somam-se: Merchant of Record para configurar, página de vendas, servidor de licença Ed25519, fluxo de ativação.
- Sem isso, o instalador dispara o SmartScreen ("O Windows protegeu o seu PC") e a taxa de abandono é altíssima.

**A Microsoft Store, em contraste, tem custo fixo zero:** registro gratuito para desenvolvedor individual, ela **assina o seu pacote MSIX de graça** (SmartScreen resolvido), o comércio já existe, e fica com 15%.

Então: **v1 = Google Play + Microsoft Store.** Mantenha a porta `EntitlementSource` com o adaptador `KeyEntitlementSource` **desenhado mas não implementado**. Quando as vendas na Store justificarem os US$ 220, você escreve um adaptador e liga o canal — que é exatamente o retorno que essa arquitetura foi feita para dar.

---

## 3. Revisão 3 — licença por plataforma elimina a infraestrutura de identidade

Sua decisão de licenciar por plataforma é a certa para este projeto, e ela cancela de uma vez: contas de usuário, login, "restaurar compra em outro dispositivo" e servidor de identidade. O direito de uso passa a ser simplesmente **o que a loja diz que é**:

- **Play:** `queryPurchases()` na conta Google
- **Store:** `GetAppLicenseAsync()` na conta Microsoft

Nos dois casos a compra segue a conta, não o aparelho — reinstalar e trocar de máquina funcionam sozinhos. **Zero infraestrutura sua.**

Consequência importante: com licença por plataforma, o app **nunca precisa de rede** depois de comprado, em nenhum dos dois canais. A promessa "seus documentos jamais saem do seu aparelho" fica tecnicamente limpa, sem asterisco.

---

## 4. A arquitetura de entitlement (inalterada, e é ela que barateia tudo)

```rust
struct Entitlement {
    plano: Plano,          // Trial { paginas_restantes } | Completo
    origem: Canal,
}

trait EntitlementSource {
    fn atual(&self) -> Result<Entitlement>;
    fn comprar(&self, sku: Sku) -> Result<Entitlement>;
    fn restaurar(&self) -> Result<Entitlement>;
}
```

Adaptadores da v1: `PlayEntitlementSource`, `MsStoreEntitlementSource`. Adaptador previsto e adiado: `KeyEntitlementSource`.

O caminho de exportação do PDF só conhece `Entitlement`, e a verificação fica **acoplada ao caminho de escrita, dentro do Rust** — não um `if` isolado no Dart.

**Flavors de build:** `--dart-define=CANAL=play|msstore`. Não é conveniência, é exigência de política: a build da Store não pode conter link de compra externa, e vice-versa.

---

## 5. Preço (hipótese a testar, não receita)

- Preço muito baixo (R$ 5) sinaliza "brinquedo" e não sustenta nem o suporte. Para utilitário de nicho, a faixa que costuma funcionar é a de um almoço: **R$ 19,90 a R$ 39,90**.
- Como as licenças são separadas, faz sentido o **desktop custar um pouco mais que o Android** — quem manipula PDF no computador costuma estar trabalhando, e a disposição a pagar acompanha.
- Deixe Play e Store fazerem o preço regional automaticamente. Não tente gerenciar isso à mão.
- Como o preço é baixo e a licença é vitalícia, o volume é o que importa: invista o tempo que sobrou (por não ter servidor nem certificado) na **página da loja** — capturas de tela boas, o vídeo de 15 segundos mostrando o arrastar de páginas, e a frase de privacidade em destaque. Numa loja, a ficha do produto é o vendedor.

---

## 6. Escopo revisado da v1

Inalterado (Onda 1 + intercalar + dividir por tamanho), com um ajuste:

**Linux sai da v1 como produto.** Mas **mantenha o núcleo Rust compilando e testando no Linux na CI** — é o runner mais barato e rápido que existe, e obriga o núcleo a permanecer honestamente portátil. Quando você quiser lançar Linux (Flathub, por exemplo), o trabalho será só a camada de empacotamento.

---

## 7. Ordem de lançamento

1. **Google Play** — Play Billing resolve o direito de uso, o anti-abuso vem de graça pela conta Google, e é onde está a base de usuários de utilitário. Menor esforço, primeiro sinal de mercado.
2. **Microsoft Store** — assinatura de pacote gratuita, comércio pronto. O trabalho extra é a camada C++/WinRT para o `StoreContext`, que é o item de integração menos trivial do Windows.
3. **Site próprio (v1.1)** — quando a receita justificar o certificado.
4. **Linux (v1.2)** — quando houver motivo.

---

## Fontes

- [Understanding Google Play's Payments policy](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)
- [Service fees — Play Console Help](https://support.google.com/googleplay/android-developer/answer/112622?hl=en)
- [A new era for choice and openness (Android Developers Blog, mar/2026)](https://android-developers.googleblog.com/2026/03/a-new-era-for-choice-and-openness.html)
- [Changes to Device Identifiers in Android O](https://android-developers.googleblog.com/2017/04/changes-to-device-identifiers-in.html)
- [Get started with Microsoft Store — FAQ (taxas e registro)](https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store)
- [In-app purchases and trials — StoreContext](https://learn.microsoft.com/en-us/windows/uwp/monetize/in-app-purchases-and-trials)
- [Get license info for your app and add-ons](https://learn.microsoft.com/en-us/windows/uwp/monetize/get-license-info-for-apps-and-add-ons)
- [Code signing options for Windows app developers](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options)
- [CA/Browser Forum Code Signing Requirements — 2023](https://garantir.io/new-2023-ca-browser-forum-code-signing-requirements/)
- [Pacote `msix` para Flutter](https://pub.dev/packages/msix)
