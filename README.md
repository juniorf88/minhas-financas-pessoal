<div align="center">

# 💚 Controle Financeiro

### Finanças pessoais nativas para iPhone, iPad e Mac — sem servidor, sem mensalidade, seus dados no seu aparelho.

[![Swift](https://img.shields.io/badge/Swift-5.9+-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-2FA84F?style=flat-square&logo=apple&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Plataformas](https://img.shields.io/badge/iOS%20%7C%20iPadOS%20%7C%20macOS-17%2B%20%2F%2014%2B-22201D?style=flat-square&logo=apple&logoColor=white)](#requisitos)
[![Licença](https://img.shields.io/badge/licença-MIT-4ADE80?style=flat-square)](LICENSE)
[![Status](https://img.shields.io/badge/status-em%20desenvolvimento-yellow?style=flat-square)](#roadmap)

[Funcionalidades](#-funcionalidades) · [Começando](#-começando) · [Arquitetura](#-arquitetura) · [Privacidade](#-privacidade-e-backup) · [Roadmap](#-roadmap)

</div>

---

## 📖 Sobre

O **Controle Financeiro** é um aplicativo multiplataforma construído com **SwiftUI** e **SwiftData** para acompanhar contas, cartão de crédito, despesas, contas fixas, investimentos e empréstimos em um único lugar.

Ele nasceu de uma necessidade real: sair das planilhas sem entregar os dados financeiros para um serviço de terceiros. Não há backend, conta obrigatória ou rastreamento — tudo fica no aparelho, com backup manual em arquivo que você guarda onde quiser (Google Drive, OneDrive ou onde preferir).

A interface segue o **Liquid Glass** da Apple, com materiais translúcidos nas barras e botões, e um sistema de cores próprio: verde vivo sobre grafite, consistente nos temas claro e escuro.

## ✨ Funcionalidades

| Área | O que faz |
| --- | --- |
| 🏠 **Visão geral** | Conta principal em destaque, total em contas e carteira, pendências do mês (falta pagar / falta receber) e calendário mensal com marcadores de vencimento |
| 🏦 **Contas** | Cadastro de contas correntes, poupança e dinheiro, com conta principal, saldo inicial e fluxo de entradas e saídas |
| 💳 **Cartão** | Fatura atual, limite disponível com barra de uso, dias de fechamento e vencimento, compras parceladas e pagamento de fatura |
| 📊 **Despesas** | Total do mês, gráfico de rosca por categoria (Swift Charts) e lançamentos recentes |
| 📌 **Contas fixas** | Recorrências mensais com status (a vencer, vence hoje, paga), filtros e percentual pago do mês |
| 📈 **Investimentos** | Busca de ativos e cotação atual via **Yahoo Finance** (ações e FIIs da B3), variação do dia, resultado e participação na carteira |
| 🧾 **Empréstimos** | Saldo devedor, percentual quitado com barra de progresso, previsão de quitação e registro de parcelas |
| 🔐 **Login local** | Trava de entrada com Face ID / Touch ID e/ou PIN, guardado com hash no Keychain |
| 💾 **Backup** | Exportação e importação em JSON pelo seletor de documentos do sistema — salve no Google Drive, OneDrive ou onde quiser |

Extras: lançamento rápido pelo botão flutuante, transferência entre contas, relatório do mês, ocultar valores (R$ ••••) e tema claro/escuro/sistema.

## 🛠 Tecnologias

- **SwiftUI** — interface declarativa multiplataforma, com Liquid Glass (`glassEffect`, `GlassEffectContainer`) nos sistemas novos e fallback translúcido nos anteriores
- **SwiftData** — persistência local dos modelos
- **Swift Charts** — gráfico de despesas por categoria
- **LocalAuthentication + Keychain** — Face ID/Touch ID e PIN local
- **Yahoo Finance API** — busca de tickers e cotações (endpoint público, sem chave)
- **NavigationSplitView / TabView** — layout adaptativo: abas no iPhone, barra lateral no iPad e no Mac

## 🚀 Começando

### Requisitos

- macOS com **Xcode 16+** (recomendado Xcode 26 para o Liquid Glass completo)
- iOS / iPadOS **17+** ou macOS **14+**
- Conta Apple gratuita já é suficiente para rodar nos seus aparelhos

### Rodando o projeto

```bash
git clone https://github.com/juniorf88/controle-financeiro-apple.git
cd controle-financeiro-apple
open ControleFinanceiro.xcodeproj
```

1. No Xcode, selecione o projeto e, em **Signing & Capabilities**, escolha seu **Team** pessoal.
2. Escolha o destino: **My Mac**, seu iPhone ou seu iPad.
3. Pressione **▶ (Cmd+R)**.

> **Conta gratuita:** o app instalado no iPhone/iPad expira em 7 dias; basta rodar de novo pelo Xcode. Faça backup em JSON antes, por segurança.
>
> **Usar no Mac como app:** `Product → Archive → Distribute App → Copy App` e salve em **Aplicativos**.

## 🏗 Arquitetura

```
ControleFinanceiro/
├── ControleFinanceiroApp.swift   # Ponto de entrada e container SwiftData
├── Models.swift                 # Modelos persistidos (contas, lançamentos, ativos…)
├── Helpers.swift                # Formatação, cálculos e tema
├── Glass.swift                  # Liquid Glass com fallback
├── YahooFinance.swift           # Busca de tickers e cotações
├── Auth.swift                   # Face ID / PIN (Keychain)
├── Backup.swift                 # Exportação e importação JSON
└── Views/
    ├── ContentView.swift        # Navegação adaptativa
    ├── OverviewView.swift       # Visão geral + calendário
    ├── AccountsView.swift       # Contas
    ├── CardView.swift           # Cartão de crédito
    ├── ExpensesView.swift       # Despesas e gráfico
    ├── FixedBillsView.swift     # Contas fixas
    ├── InvestmentsView.swift    # Investimentos
    ├── LoansView.swift          # Empréstimos
    ├── Forms.swift              # Formulários de cadastro
    ├── LoginView.swift          # Boas-vindas e trava de entrada
    └── SettingsView.swift       # Configurações e backup
```

## 🔒 Privacidade e backup

- **Sem backend:** nenhum dado sai do aparelho, exceto as consultas de cotação ao Yahoo Finance (apenas o ticker é enviado).
- **Sem conta:** o login é uma trava local (Face ID/PIN), não um cadastro em servidor.
- **Backup sob seu controle:** exporte um JSON e guarde no Google Drive, OneDrive ou onde preferir; importe quando trocar de aparelho ou reinstalar.
- **Sem sincronização automática** entre aparelhos, por decisão de projeto — assim o app funciona com conta Apple gratuita, sem exigir conta de desenvolvedor paga.

## 🗺 Roadmap

- [ ] Screenshots e GIF de demonstração neste README
- [ ] Testes unitários dos cálculos financeiros
- [ ] Widget de pendências do mês
- [ ] Notificações de vencimento
- [ ] Importação de extrato (OFX/CSV)
- [ ] Sincronização opcional via iCloud

## 🤝 Contribuindo

Issues e pull requests são bem-vindos. Para mudanças grandes, abra uma issue antes para discutirmos a direção.

## 📄 Licença

Distribuído sob a licença [MIT](LICENSE).

## 👤 Autor

**Junior Ferreira** — desenvolvedor backend, dados e mobile, de Curitiba/PR.

[![Site](https://img.shields.io/badge/juniorferreira.dev.br-2FA84F?style=flat-square&logo=googlechrome&logoColor=white)](https://juniorferreira.dev.br)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-juniorf-0A66C2?style=flat-square&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/juniorf)
[![GitHub](https://img.shields.io/badge/GitHub-juniorf88-22201D?style=flat-square&logo=github&logoColor=white)](https://github.com/juniorf88)

<div align="center">
<sub>Feito com SwiftUI, café e a vontade de sair das planilhas. ☕</sub>
</div>
