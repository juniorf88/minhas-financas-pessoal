<div align="center">

# 💚 Controle Financeiro

### Finanças pessoais nativas para iPhone, iPad e Mac — sem servidor, sem mensalidade, seus dados no seu aparelho.

[![Swift](https://img.shields.io/badge/Swift-5.9+-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-2FA84F?style=flat-square&logo=apple&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Plataformas](https://img.shields.io/badge/iOS%20%7C%20iPadOS%20%7C%20macOS-17%2B%20%2F%2014%2B-22201D?style=flat-square&logo=apple&logoColor=white)](#requisitos)
[![Licença](https://img.shields.io/badge/licença-MIT-4ADE80?style=flat-square)](LICENSE)
[![Versão](https://img.shields.io/badge/versão-1.0-2FA84F?style=flat-square)](#-novidades)

[Funcionalidades](#-funcionalidades) · [Novidades](#-novidades) · [Começando](#-começando) · [Arquitetura](#-arquitetura) · [Privacidade](#-privacidade-e-backup) · [Roadmap](#-roadmap)

</div>

---

## 📖 Sobre

O **Controle Financeiro** é um aplicativo multiplataforma construído com **SwiftUI** e **SwiftData** para acompanhar contas, cartões de crédito, despesas, contas fixas, investimentos e empréstimos em um único lugar.

Ele nasceu de uma necessidade real: sair das planilhas sem entregar os dados financeiros para um serviço de terceiros. Não há backend, conta obrigatória ou rastreamento — tudo fica no aparelho, com backup manual em arquivo que você guarda onde quiser (Google Drive, OneDrive ou onde preferir).

A interface segue o **Liquid Glass** da Apple, com materiais translúcidos nas barras e botões, e um sistema de cores próprio: verde vivo sobre grafite, consistente nos temas claro e escuro — o escuro usa preto profundo com cards em grafite e textos de alto contraste, e o botão de tema alterna claro/escuro com um toque (a opção de seguir o sistema fica nas Configurações).

## 🖼 Telas do app

Prints reais do app no macOS. O GIF alterna as sete telas no tema escuro, com valores ocultos; os prints mostram o tema claro, com valores de demonstração.

![GIF real do Controle Financeiro no macOS no tema escuro, com valores ocultos, alternando as sete telas do app](docs/demo-real.gif)

| Visão geral | Contas |
| --- | --- |
| ![Visão geral no tema claro](docs/print-visao-geral-claro.jpg) | ![Contas no tema claro](docs/print-contas-claro.jpg) |
| **Cartões** | **Despesas** |
| ![Cartões no tema claro](docs/print-cartoes-claro.jpg) | ![Despesas no tema claro](docs/print-despesas-claro.jpg) |
| **Contas fixas** | **Investimentos** |
| ![Contas fixas no tema claro](docs/print-fixas-claro.jpg) | ![Investimentos no tema claro](docs/print-investimentos-claro.jpg) |
| **Empréstimos** | |
| ![Empréstimos no tema claro](docs/print-dividas-claro.jpg) | |

As mesmas sete telas no tema escuro, com valores ocultos, estão em `docs/print-*-escuro.jpg`.

## ✨ Funcionalidades

| Área | O que faz |
| --- | --- |
| 🏠 **Visão geral** | Dashboard no estilo do mockup aprovado: cabeçalho com data, saudação e botão Nova transação; hero em gradiente verde profundo → grafite com saldo total dominante, variação do mês, ações Adicionar valor/Ocultar saldo e árvore do saldo grande; grade alinhada com Orçamento do mês (blocos Pago × Pendente e meta), Despesas por categoria com anel interativo 3D/plano (hover do mouse e clique/toque destacam a categoria), Contas com logo oficial e saldo, Contas a pagar com próximos vencimentos e marcação de pagamento, e Transações recentes; no iPhone a mesma composição empilhada; calendário de vencimentos e modo privacidade com blur |
| 🏦 **Contas** | Cadastro de contas correntes, poupança e dinheiro, com conta principal, saldo inicial e fluxo de entradas e saídas |
| 💳 **Cartões** | Vários cartões em cards no padrão de Contas: formato físico/digital, bandeira e 4 últimos dígitos opcionais, fatura atual, limite disponível com barra de uso, vencimento e fechamento opcional, compras parceladas por cartão, assinaturas recorrentes com cobrança mensal automática na fatura e no extrato, pagamento de fatura por cartão e exclusão do cartão com as compras dele |
| 📊 **Despesas** | Extrato do mês com receitas, despesas e transferências editáveis e excluíveis, total do mês e anel interativo por categoria com modo 3D/plano, hover e toque para destacar o valor |
| 📌 **Contas fixas** | Recorrências mensais com status (a vencer, vence hoje, paga), filtros e percentual pago do mês |
| 📈 **Investimentos** | Busca de ativos e cotação atual via **Yahoo Finance** (ações e FIIs da B3), variação do dia, resultado e participação na carteira |
| 🧾 **Empréstimos** | Saldo devedor, percentual quitado com barra de progresso, previsão de quitação e registro de parcelas |
| 🔐 **Login local** | Trava de entrada com Face ID / Touch ID e/ou PIN, guardado com hash no Keychain |
| 💾 **Backup** | Exportação e importação em JSON pelo seletor de documentos do sistema — salve no Google Drive, OneDrive ou onde quiser |

Extras: lançamento rápido pelo botão flutuante, transferência entre contas, relatório do mês, ocultar valores (R$ ••••), tema claro/escuro com um toque (ou seguir o sistema) e foto de perfil local (sem upload).

## 🆕 Novidades

### v1.0 — 30/12/2026

Primeira versão estável, aprovada em uso real no Mac.

- Dashboard recomposta: sidebar no iPad/Mac, hero com árvore do saldo, grade de cards alinhados com alturas iguais por linha
- Anel interativo de despesas 3D/plano na Visão geral e em Despesas, com hover do mouse e clique/toque destacando a categoria
- Auditoria de design system: escala de espaçamento 4/8, tokens de raio/elevação/estados, cards sólidos e tipografia fechada
- Extrato do mês com receitas editáveis e excluíveis, e lançamento de conta excluída fora dos totais
- Excluir todos os dados em Configurações, com confirmação
- Boas-vindas e login redesenhados no padrão do app (hero em gradiente com a árvore, card sólido, chip de versão), adaptados a iPhone, iPad e Mac
- Boas-vindas com nome e foto opcional; prévia segura em Configurações → Perfil → Ver tela de boas-vindas, sem alterar nome, foto, PIN ou dados
- Ícones completos para iOS, iPadOS e macOS (todos os tamanhos no catálogo, mais AppIcon.icns para o Dock do Mac)
- Correções de alinhamento da grade e de compilação
- Assinaturas no cartão: cadastro único (nome, valor, dia, categoria, início e fim opcional), cobrança do mês gerada ao abrir o app sem duplicar, pausa/reativação, total mensal e backup incluído

### 30/12/2026 — Redesign visual

- Dashboard em grade de cards alinhados, alturas iguais por linha e respiro generoso (padding interno de 24)
- Hero forte em gradiente verde profundo → grafite, com árvore do saldo maior, saldo em destaque e faixa limpa de entradas, saídas e total
- Cards de conteúdo sólidos (branco no claro, grafite sobre preto verdadeiro no escuro) com hairline e elevação sutil; vidro só nos controles flutuantes
- Cabeçalhos com título maior e ícone em tile; hierarquia valor > título > detalhe em métricas, orçamento, pendências e transações
- Barra lateral do iPad/Mac com marca e seleção em verde profundo; botão + em gradiente com elevação; estado vazio com ícone em tile e ação opcional
- Legenda do donut com valor e percentual alinhados à direita; escala de espaçamento estrita 4/8/12/16/24/32/48, sem exceções

### 30/12/2026 — Auditoria do design system

- Espaçamento normalizado para a escala estrita 4/8/12/16/24/32/48 em todo o app; valores arbitrários (3, 6, 10, 14) eliminados
- Tokens novos: raios em família única, elevação em dois níveis, estados pressed/disabled únicos, escala tipográfica e de ícones fechadas
- Subtítulos de tela que só repetiam o título removidos; totais mantidos no cabeçalho

### 30/12/2026 — Visão geral no estilo do mockup

- Dashboard recomposto: hero compacto com saldo total e árvore grande, grade de 3 cards (Orçamento do mês, Despesas por categoria, Contas) e de 2 cards (Contas a pagar, Transações recentes), alturas iguais por linha
- **Anel de despesas interativo na Visão geral e em Despesas**: passar o mouse/trackpad sobre a fatia ou a legenda destaca a categoria (fatia avança, outras cinza, centro com valor e percentual) e sair limpa; clique/toque fixa o destaque e clicar de novo ou no centro limpa
- Barra lateral com marca, seleção com barra verde, usuário e ajustes no rodapé; botão flutuante some na Visão geral, onde o cabeçalho já tem Nova transação

### 30/12/2026 — Donut 3D em Despesas

- Gráfico de categorias com alternância **3D/plano**: no 3D o anel deita com profundidade; na troca, gira e as fatias sobem em sequência
- Toque na fatia ou na legenda destaca a categoria, as demais ficam cinza e o centro mostra valor e percentual do mês; toque de novo ou no centro limpa
- Entrada das fatias uma a uma, sem som; com Reduce Motion, sem giro nem spring

### 30/12/2026 — Dashboard, design system e Cartões

**Tela inicial em dashboard**
- Hero com **árvore do saldo**: copa densa e maior com saldo positivo, galhos secos com saldo negativo — estado da conta legível sem ler o número
- **Logos oficiais dos bancos** carregadas do domínio oficial de cada instituição em tempo de execução, com cache e reserva offline
- Orçamento com gráfico mês a mês: **meta × pago × pendente**
- Contas com alternância por swipe/setas, pendências antes das últimas transações e cards alinhados, sem mudança de tamanho ao trocar de conta ou mês
- Foto no avatar e tema claro/escuro em **um toque**, com escuro preto de verdade e textos de alto contraste

**Design system único**
- Cabeçalhos, botões, tipografia e espaçamentos padronizados em todo o app
- Verde vivo só como acento fino; gradiente verde profundo → grafite como cor principal
- Textos diretos, sem gerúndio e sem repetição
- Sem menus de três pontinhos: editar e excluir em ícones visíveis

**Contas**
- Cards no padrão do dashboard, com logo, saldo, entradas e saídas
- Popup moderno de adicionar/editar, com prévia da logo ao digitar o nome, tipo visível e estrela de conta principal

**Cartões** (antes Cartão)
- **Vários cartões**, com tela vazia na primeira abertura
- Formato físico ou digital, 4 últimos dígitos e bandeira (Visa, Mastercard, Elo, Amex, Outra) com a cor padrão ao selecionar
- Fechamento de fatura **opcional**, para quem não sabe o dia
- Excluir o cartão exclui as compras dele
- Limite disponível legível, em vermelho e negrito quando negativo
- Compra parcelada em popup moderno, com parcelas digitáveis

**Datas**
- Calendário único e maior para data completa (lançamento e compra)
- Dia do mês digitável para vencimento e fechamento

### 29/12/2026 — Primeira publicação

- App nativo para iOS, iPadOS e macOS com SwiftUI, SwiftData e Liquid Glass
- Visão geral, Contas, Cartão, Despesas, Contas fixas, Investimentos com Yahoo Finance e Empréstimos
- Login local com Face ID/PIN e backup em JSON para Google Drive/OneDrive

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
git clone https://github.com/juniorf88/minhas-financas-pessoal.git
cd minhas-financas-pessoal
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
    ├── CardView.swift           # Cartões de crédito
    ├── ExpensesView.swift       # Despesas e gráfico
    ├── FixedBillsView.swift     # Contas fixas
    ├── InvestmentsView.swift    # Investimentos
    ├── LoansView.swift          # Empréstimos
    ├── Forms.swift              # Formulários de cadastro
    ├── LoginView.swift          # Boas-vindas e trava de entrada
    └── SettingsView.swift       # Configurações e backup
```

## 🔒 Privacidade e backup

- **Sem backend:** nenhum dado financeiro sai do aparelho. As únicas consultas externas são a cotação no Yahoo Finance (apenas o ticker é enviado) e a logo pública da instituição, carregada do domínio oficial do banco pelo nome da conta.
- **Sem conta:** o login é uma trava local (Face ID/PIN), não um cadastro em servidor.
- **Backup sob seu controle:** exporte um JSON e guarde no Google Drive, OneDrive ou onde preferir; importe quando trocar de aparelho ou reinstalar.
- **Sem sincronização automática** entre aparelhos, por decisão de projeto — assim o app funciona com conta Apple gratuita, sem exigir conta de desenvolvedor paga.

## 🗺 Roadmap

- [x] Screenshots e GIF de demonstração neste README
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
