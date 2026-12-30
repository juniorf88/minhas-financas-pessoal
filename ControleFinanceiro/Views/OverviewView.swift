import SwiftUI
import SwiftData
import Charts
#if os(iOS)
import UIKit
#endif

// Visão geral em formato de dashboard (hero com árvore do saldo,
// orçamento, contas, pendências e transações), mantendo a identidade
// verde vivo + grafite e Liquid Glass.

struct OverviewView: View {
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("userName") private var userName = ""
    @AppStorage("monthlyBudget") private var monthlyBudget = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var purchases: [CardPurchase]
    @Query private var loans: [Loan]

    @State private var monthOffset = 0
    @State private var showingCalendar = false
    @State private var showingTransfer = false
    @State private var showingReport = false
    @State private var showingBudgetEditor = false
    @State private var selectedAccountID: UUID?

    private var displayedDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var year: Int { Calendar.current.component(.year, from: displayedDate) }
    private var month: Int { Calendar.current.component(.month, from: displayedDate) }
    private var mainAccount: Account? { accounts.first(where: \.isMain) ?? accounts.first }
    private var selectedAccount: Account? {
        accounts.first(where: { $0.id == selectedAccountID }) ?? mainAccount
    }
    private var selectedIndex: Int {
        guard let selectedAccount,
              let index = accounts.firstIndex(where: { $0.id == selectedAccount.id })
        else { return 0 }
        return index
    }
    private var totalBalance: Double {
        accounts.reduce(0) { $0 + Calc.balance(of: $1, transactions: transactions) }
    }
    private var pendingPay: Double {
        Calc.pendingToPay(bills: bills, payments: payments, purchases: purchases,
                          loans: loans, year: year, month: month)
    }
    private var pendingReceive: Double {
        transactions
            .filter { $0.kind == .receita && Calc.isSameMonth($0.date, year: year, month: month) }
            .reduce(0) { $0 + $1.amount }
    }
    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 6..<12: return "Bom dia"
        case 12..<18: return "Boa tarde"
        default: return "Boa noite"
        }
    }

    // Receitas/despesas do mês na conta selecionada.
    private func monthFlow(kind: TransactionKind) -> Double {
        guard let account = selectedAccount else { return 0 }
        return transactions
            .filter { $0.kind == kind && $0.accountID == account.id
                      && Calc.isSameMonth($0.date, year: year, month: month) }
            .reduce(0) { $0 + $1.amount }
    }

    /// Saúde da árvore do hero (0 = seca, 1 = copa cheia), normalizada
    /// para não depender do saldo absoluto cru: combina uma escala
    /// saturante (R$ 100 é broto, R$ 10 mil é copa cheia), a cobertura
    /// da meta de orçamento (3 meses de meta = cheia) e um empurrão
    /// modesto da posição relativa entre as contas. Saldo <= 0 é seca.
    private func treeHealth(for account: Account) -> Double {
        let balance = Calc.balance(of: account, transactions: transactions)
        guard balance > 0 else { return 0 }
        let saturating = balance / (balance + 2_500)
        let budgetCoverage = monthlyBudget > 0
            ? min(balance / (monthlyBudget * 3), 1) : 0
        let maxBalance = accounts
            .map { Calc.balance(of: $0, transactions: transactions) }
            .max() ?? balance
        let relative = maxBalance > 0 ? min(balance / maxBalance, 1) * 0.85 : 0
        return min(max(saturating, budgetCoverage, min(relative, saturating + 0.35)), 1)
    }

    /// Estado da árvore em palavras — sinal gentil, sem julgamento.
    private func treeStateLabel(health: Double) -> String {
        switch health {
        case ..<0.02: return "Precisa de água"
        case ..<0.25: return "Broto"
        case ..<0.55: return "Crescimento"
        case ..<0.80: return "Florescimento"
        default: return "Copa cheia"
        }
    }

    private var monthExpensesTotal: Double {
        Calc.expenses(transactions: transactions, year: year, month: month)
            .reduce(0) { $0 + $1.amount }
    }

    private var expensesByCategory: [(category: String, total: Double)] {
        Dictionary(grouping: Calc.expenses(transactions: transactions, year: year, month: month),
                   by: \.category)
            .map { (category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    private var recentTransactions: [FinanceTransaction] {
        Array(transactions.sorted { $0.date > $1.date }.prefix(6))
    }

    /// Últimos 6 meses (receitas x despesas) da conta selecionada.
    private var lastMonthsFlow: [(label: String, income: Double, expenses: Double)] {
        guard let account = selectedAccount else { return [] }
        let cal = Calendar.current
        return (0..<6).reversed().compactMap { back -> (String, Double, Double)? in
            guard let date = cal.date(byAdding: .month, value: -back, to: displayedDate) else { return nil }
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            let label = date.formatted(.dateTime.month(.abbreviated)
                .locale(Locale(identifier: "pt_BR")))
                .replacingOccurrences(of: ".", with: "")
                .capitalized
            let income = transactions
                .filter { $0.kind == .receita && $0.accountID == account.id
                          && Calc.isSameMonth($0.date, year: y, month: m) }
                .reduce(0) { $0 + $1.amount }
            let expenses = transactions
                .filter { $0.kind == .despesa && $0.accountID == account.id
                          && Calc.isSameMonth($0.date, year: y, month: m) }
                .reduce(0) { $0 + $1.amount }
            return (label, income, expenses)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if accounts.isEmpty {
                        EmptyStateView(icon: "building.columns",
                                       title: "Cadastre suas contas",
                                       message: "Na aba Contas, cadastre cada conta e o saldo inicial.")
                        pendingsCard
                    } else {
                        dashboard(width: geo.size.width)
                    }
                    if showingCalendar {
                        MonthCalendarView(year: year, month: month)
                    }
                }
                .padding(DS.cardPadding)
                .frame(maxWidth: 1120)
                .frame(maxWidth: .infinity)
            }
        }
        .appBackground()
        .navigationTitle("Visão geral")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingTransfer) { TransferFormView() }
        .sheet(isPresented: $showingReport) { MonthReportView(year: year, month: month) }
        .sheet(isPresented: $showingBudgetEditor) {
            BudgetEditorView(budget: $monthlyBudget)
        }
        .onAppear {
            if selectedAccountID == nil { selectedAccountID = mainAccount?.id }
        }
    }

    private func select(_ account: Account) {
        guard account.id != selectedAccountID else { return }
        #if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
        // Sem withAnimation global: ele animava qualquer mudança de
        // frame e o hero "morfava" de tamanho ao trocar de conta.
        // As animações são locais (árvore, contagem do saldo, fade
        // do cartão), dentro de frames fixos.
        selectedAccountID = account.id
    }

    /// Dashboard: em telas largas (iPad/Mac) grade de 2 colunas com o
    /// hero em largura total; no iPhone empilhado. Ordem de leitura
    /// (visual e VoiceOver): hero → orçamento/categorias → contas →
    /// pendências → últimas transações.
    /// Altura única de todos os cards abaixo do hero: nenhum card
    /// muda de tamanho por conteúdo, conta ou mês (layout shift zero).
    private let dashboardCardHeight: CGFloat = 500

    @ViewBuilder
    private func dashboard(width: CGFloat) -> some View {
        // Largura do conteúdo: janela (limitada a 1120) menos o
        // padding da página. Só muda ao redimensionar a janela.
        heroCard(width: max(0, min(width, 1120) - 32))
        if width >= 680 {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16, alignment: .top),
                                GridItem(.flexible(), spacing: 16, alignment: .top)],
                      spacing: 16) {
                budgetChartCard.frame(height: dashboardCardHeight)
                accountsPager.frame(height: dashboardCardHeight)
                pendingsCard.frame(height: dashboardCardHeight)
                recentCard.frame(height: dashboardCardHeight)
            }
        } else {
            budgetChartCard.frame(height: dashboardCardHeight)
            accountsPager.frame(height: dashboardCardHeight)
            pendingsCard.frame(height: dashboardCardHeight)
            recentCard.frame(height: dashboardCardHeight)
        }
    }

    // MARK: Cabeçalho

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(userName.isEmpty ? greeting : "\(greeting), \(userName)")
                    .screenTitleStyle()
                Button {
                    withAnimation(.snappy) { showingCalendar.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                        Text(displayedDate.monthYearText)
                        Image(systemName: showingCalendar ? "chevron.up" : "chevron.down")
                            .font(.caption)
                    }
                    .font(.subheadline.weight(.medium))
                }
                .secondaryButton()
                .accessibilityLabel("Abrir calendário do mês")
            }
            Spacer()
            ProfileAvatarView(size: 48)
        }
    }

    // MARK: Hero com árvore do saldo

    /// Altura fixa do hero: soma das seções internas de altura
    /// reservada (abas 48 + linha principal 160 + barras 88 +
    /// divisor 1 + total 24 + botões 44 + espaçamentos 60 +
    /// padding 40 = 465). Trocar de conta NUNCA muda o tamanho do
    /// box; ele só responde ao redimensionamento da janela.
    private let heroHeight: CGFloat = 466

    private func heroCard(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            accountTabs
            if let account = selectedAccount {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            InstitutionBadge(account: account, size: 28)
                            Text("\(account.name) · \(account.type.rawValue)\(account.isMain ? " · principal" : "")")
                                .font(.caption.weight(.semibold))
                                .textCase(.uppercase)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        Text("Saldo da conta")
                            .secondaryStyle()
                        MoneyText(value: Calc.balance(of: account, transactions: transactions),
                                  hidden: hideValues)
                            .valueStyle(large: true)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(height: 44, alignment: .leading)
                        HStack(spacing: 14) {
                            Label {
                                MoneyText(value: monthFlow(kind: .receita), hidden: hideValues)
                            } icon: {
                                Image(systemName: "arrow.down.circle.fill")
                            }
                            .foregroundStyle(Theme.accentText)
                            Label {
                                MoneyText(value: monthFlow(kind: .despesa), hidden: hideValues)
                            } icon: {
                                Image(systemName: "arrow.up.circle.fill")
                            }
                            .foregroundStyle(Theme.dangerText)
                        }
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(height: 22, alignment: .leading)
                        Text("Receitas e despesas de \(displayedDate.monthYearText.lowercased()) nesta conta")
                            .captionStyle()
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    // Coluna esquerda ocupa o espaço restante e trunca;
                    // a árvore tem largura fixa e nunca é comprimida.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Árvore do saldo: copa densa com saldo positivo,
                    // seca no negativo. No modo privacidade ela fica
                    // neutra e borrada, para não revelar o sinal.
                    let health = treeHealth(for: account)
                    VStack(spacing: 2) {
                        TreeView(seed: selectedIndex,
                                 health: hideValues ? 0.5 : health,
                                 animated: !reduceMotion)
                            .frame(width: 124, height: 124)
                            .blur(radius: hideValues ? 6 : 0)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.8),
                                       value: health)
                        Text(hideValues ? "Valores ocultos" : treeStateLabel(health: health))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                            .frame(width: 124, height: 18)
                    }
                    .frame(width: 124)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(hideValues
                        ? "Árvore do saldo, valores ocultos"
                        : "Árvore do saldo da conta \(account.name): \(treeStateLabel(health: health).lowercased()), saldo \(money(Calc.balance(of: account, transactions: transactions), hidden: false))")
                }
                .frame(height: 160)
                monthlyBars
                Divider()
                HStack {
                    Text("Total geral")
                        .secondaryStyle()
                        .lineLimit(1)
                    Spacer()
                    MoneyText(value: totalBalance, hidden: hideValues)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                }
                .frame(height: 24)
                GlassGroup(spacing: 12) {
                    HStack(spacing: 12) {
                        Button { showingTransfer = true } label: {
                            Label("Transferir", systemImage: "arrow.left.arrow.right")
                                .frame(maxWidth: .infinity)
                        }
                        .secondaryButton()
                        Button { showingReport = true } label: {
                            Label("Relatório", systemImage: "doc.text")
                                .frame(maxWidth: .infinity)
                        }
                        .secondaryButton()
                    }
                    .frame(height: 44)
                }
            }
        }
        .padding(20)
        // Tamanho determinado só pela janela: largura do container
        // e altura fixa. Conteúdo da conta não mede o box.
        .frame(width: width, height: heroHeight, alignment: .topLeading)
        .glassCard(cornerRadius: 28)
        // Animação local e segura: frames fixos, só cores/barras/
        // contagem animam ao trocar de conta — nunca o tamanho.
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25),
                   value: selectedAccountID)
    }

    /// Abas de contas por identidade visual: badge da instituição
    /// (cor + monograma; carteira = ícone) e nome só na selecionada,
    /// para não confundir. Alvo de toque mínimo de 44pt.
    private var accountTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(accounts) { account in
                    let isSelected = account.id == selectedAccount?.id
                    Button {
                        select(account)
                    } label: {
                        HStack(spacing: 8) {
                            InstitutionBadge(account: account, size: 32)
                            Text(account.name)
                                .font(.subheadline.weight(isSelected ? .bold : .medium))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .padding(.horizontal, 12)
                        // Largura fixa: selecionar (negrito) ou nome
                        // longo não empurra o layout das abas.
                        .frame(width: 156, height: 44)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(isSelected ? Theme.accentText : Color.primary.opacity(0.08),
                                    in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Theme.accentText : Color.clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Conta \(account.name), \(account.type.rawValue)\(isSelected ? ", selecionada" : "")")
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(.vertical, 2)
        }
        .frame(height: 48)
    }

    private var monthlyBars: some View {
        let flow = lastMonthsFlow
        let maxValue = max(flow.map { max($0.income, $0.expenses) }.max() ?? 0, 1)
        let hasData = flow.contains { $0.income > 0 || $0.expenses > 0 }
        return VStack(alignment: .leading, spacing: 8) {
            if hasData {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(flow.enumerated()), id: \.offset) { _, item in
                        VStack(spacing: 4) {
                            HStack(alignment: .bottom, spacing: 3) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Theme.vividGreen)
                                    .frame(width: 9, height: max(3, 40 * item.income / maxValue))
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Theme.secondaryText.opacity(0.65))
                                    .frame(width: 9, height: max(3, 40 * item.expenses / maxValue))
                            }
                            Text(item.label)
                                .font(.caption2).foregroundStyle(Theme.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(item.label): receitas \(money(item.income, hidden: hideValues)), despesas \(money(item.expenses, hidden: hideValues))")
                    }
                }
                HStack(spacing: 14) {
                    Label("Receitas", systemImage: "square.fill")
                        .foregroundStyle(Theme.vividGreen)
                    Label("Despesas", systemImage: "square.fill")
                        .foregroundStyle(Theme.secondaryText)
                }
                .font(.caption)
                .labelStyle(.titleAndIcon)
            } else {
                Label("Sem lançamentos recentes nesta conta.",
                      systemImage: "chart.bar")
                    .secondaryStyle()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // Altura reservada idêntica com/sem lançamentos: trocar para
        // uma conta sem movimento não encolhe o hero.
        .frame(height: 88, alignment: .topLeading)
        .blur(radius: hideValues && hasData ? 5 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: hideValues)
    }

    // MARK: Orçamento e gastos (gráfico mês a mês: meta x pago x pendente)

    private struct BudgetMonth: Identifiable {
        let id: Int
        let label: String
        let paid: Double
        let pending: Double
        let isDisplayed: Bool
    }

    /// Últimos 6 meses até o mês exibido: pago = despesas realizadas;
    /// pendente = fixas não pagas do mês e, no mês atual/futuro,
    /// fatura vigente + parcelas de empréstimos (mesma lógica das
    /// pendências). Meses passados não repetem fatura/parcelas atuais.
    private var budgetMonths: [BudgetMonth] {
        let cal = Calendar.current
        let now = cal.dateComponents([.year, .month], from: Date())
        let nowKey = (now.year ?? 0) * 12 + (now.month ?? 0)
        return (0..<6).reversed().compactMap { back -> BudgetMonth? in
            guard let date = cal.date(byAdding: .month, value: -back, to: displayedDate)
            else { return nil }
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            let label = date.formatted(.dateTime.month(.abbreviated)
                .locale(Locale(identifier: "pt_BR")))
                .replacingOccurrences(of: ".", with: "")
                .capitalized
            let paid = Calc.expenses(transactions: transactions, year: y, month: m)
                .reduce(0) { $0 + $1.amount }
            var pending = bills
                .filter { !Calc.isFixedPaid($0, payments: payments, year: y, month: m) }
                .reduce(0) { $0 + $1.amount }
            if y * 12 + m >= nowKey {
                pending += Calc.currentInvoice(purchases: purchases)
                pending += loans.filter { !$0.isFinished }
                    .reduce(0) { $0 + $1.installmentAmount }
            }
            return BudgetMonth(id: y * 12 + m, label: label, paid: paid,
                               pending: pending, isDisplayed: back == 0)
        }
    }

    private var budgetChartCard: some View {
        let months = budgetMonths
        let current = months.last
        return VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Orçamento", icon: "chart.bar.fill") {
                Button(monthlyBudget > 0 ? "Editar meta" : "Definir meta") {
                    showingBudgetEditor = true
                }
                .tertiaryButton()
            }
            // Resumo do mês exibido: orçamento, pago e pendente.
                // Estrutura sempre presente (mesmo sem dados) para o
                // card nunca mudar de altura ao trocar conta/mês.
                HStack(alignment: .top, spacing: 16) {
                    budgetSummaryItem("Orçamento", monthlyBudget, color: Theme.accentText)
                    budgetSummaryItem("Pago", current?.paid ?? 0, color: Theme.accentText)
                    budgetSummaryItem("Pendente", current?.pending ?? 0, color: Theme.dangerText)
                    Spacer(minLength: 0)
                }
                budgetChart(months: months)
                Text(monthlyBudget > 0
                     ? "Verde: pago. Vermelho: pendente. Linha tracejada: meta mensal."
                     : "Verde: pago. Vermelho: pendente. Defina uma meta para ver a linha.")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(height: 36, alignment: .topLeading)
            Divider()
                Text("Categorias")
                    .font(.subheadline.weight(.semibold))
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(0..<4, id: \.self) { index in
                        if index < expensesByCategory.count {
                        let item = expensesByCategory[index]
                        HStack(spacing: 8) {
                            Circle().fill(Theme.categoryColor(item.category))
                                .frame(width: 10, height: 10)
                            Text(item.category)
                            Spacer()
                            MoneyText(value: item.total, hidden: hideValues)
                                .foregroundStyle(Theme.secondaryText)
                            Text(monthExpensesTotal > 0
                                 ? "\(Int((item.total / monthExpensesTotal * 100).rounded()))%"
                                 : "0%")
                                .foregroundStyle(Theme.secondaryText)
                                .frame(width: 44, alignment: .trailing)
                        }
                        .font(.subheadline)
                        .frame(height: 22)
                        .accessibilityElement(children: .combine)
                        } else {
                            Text(index == 0 ? "Sem categorias neste mês" : " ")
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                                .frame(height: 22, alignment: .leading)
                                .accessibilityHidden(index != 0)
                        }
                    }
                }
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func budgetSummaryItem(_ title: String, _ value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
            MoneyText(value: value, hidden: hideValues)
                .font(.headline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }

    private func budgetChart(months: [BudgetMonth]) -> some View {
        Chart {
            ForEach(months) { month in
                BarMark(x: .value("Mês", month.label),
                        y: .value("Pago", month.paid))
                    .foregroundStyle(Theme.vividGreen)
                    .position(by: .value("Tipo", "Pago"))
                    .cornerRadius(4)
                    .opacity(month.isDisplayed ? 1 : 0.55)
                BarMark(x: .value("Mês", month.label),
                        y: .value("Pendente", month.pending))
                    .foregroundStyle(Theme.dangerText)
                    .position(by: .value("Tipo", "Pendente"))
                    .cornerRadius(4)
                    .opacity(month.isDisplayed ? 1 : 0.55)
            }
            if monthlyBudget > 0 {
                RuleMark(y: .value("Orçamento", monthlyBudget))
                    .foregroundStyle(Theme.accentText)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Meta \(money(monthlyBudget, hidden: hideValues))")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.accentText)
                    }
            }
        }
        .frame(height: 150)
        .chartLegend(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(hideValues ? "••" : amount.formatted(
                            .currency(code: "BRL").locale(Locale(identifier: "pt_BR"))
                                .precision(.fractionLength(0))))
                            .font(.caption2)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let label = value.as(String.self) {
                        Text(label)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }
        }
        .blur(radius: hideValues ? 5 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: hideValues)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(budgetChartAccessibility(months: months))
    }

    private func budgetChartAccessibility(months: [BudgetMonth]) -> String {
        if hideValues { return "Gráfico de orçamento com valores ocultos" }
        let parts = months.map {
            "\($0.label): pago \(money($0.paid, hidden: false)), pendente \(money($0.pending, hidden: false))"
        }
        let meta = monthlyBudget > 0 ? " Meta mensal de \(money(monthlyBudget, hidden: false))." : ""
        return "Evolução mensal. " + parts.joined(separator: ". ") + "." + meta
    }

    // MARK: Suas contas (um cartão por vez, alternável)

    /// Um cartão por vez, alternável por swipe, setas e indicadores.
    /// Alternar também seleciona a conta do hero (sincronia visual).
    private var accountsPager: some View {
        VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Contas", icon: "rectangle.stack.fill") {
                if accounts.count > 1 {
                    StatusChip(text: "\(selectedIndex + 1) de \(accounts.count)")
                }
            }
            if let account = selectedAccount {
                accountCard(account)
                    .id(account.id)
                    // Só fade: transição com movimento fazia a tela
                    // "pular" para cima/baixo ao alternar contas.
                    .transition(.opacity)
                    .gesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { value in
                                if value.translation.width < -24 {
                                    stepAccount(by: 1)
                                } else if value.translation.width > 24 {
                                    stepAccount(by: -1)
                                }
                            }
                    )
            }
            Spacer(minLength: 0)
            // Linha de controles sempre presente (altura reservada),
            // para o dashboard não mudar de altura ao alternar contas.
            HStack(spacing: 8) {
                if accounts.count > 1 {
                    Button { stepAccount(by: -1) } label: {
                        Image(systemName: "chevron.left").iconActionStyle()
                    }
                    .secondaryButton()
                    .accessibilityLabel("Conta anterior")
                    Spacer()
                    if accounts.count <= 7 {
                    HStack(spacing: 8) {
                        ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                            Button { select(account) } label: {
                                Circle()
                                    .fill(index == selectedIndex
                                          ? Theme.vividGreen
                                          : Theme.secondaryText.opacity(0.45))
                                    .frame(width: 10, height: 10)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Selecionar conta \(account.name)")
                            .accessibilityAddTraits(index == selectedIndex
                                                    ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    }
                    Spacer()
                    Button { stepAccount(by: 1) } label: {
                        Image(systemName: "chevron.right").iconActionStyle()
                    }
                    .secondaryButton()
                    .accessibilityLabel("Próxima conta")
                } else {
                    Spacer()
                    StatusChip(text: "1 de 1")
                        .frame(minHeight: 44)
                    Spacer()
                }
            }
            .frame(height: 44)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func stepAccount(by delta: Int) {
        guard !accounts.isEmpty else { return }
        let next = (selectedIndex + delta + accounts.count) % accounts.count
        select(accounts[next])
    }

    private func accountCard(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                InstitutionBadge(account: account, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .itemTitleStyle()
                        .lineLimit(1)
                    Text("\(account.type.rawValue)\(account.isMain ? " · principal" : "")")
                        .font(.caption)
                        .opacity(0.85)
                }
                Spacer()
                // Espaço reservado: a estrela aparece/some sem mudar a altura.
                Image(systemName: "star.fill")
                    .opacity(account.isMain ? 1 : 0)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Saldo").font(.caption).opacity(0.85)
                MoneyText(value: Calc.balance(of: account, transactions: transactions),
                          hidden: hideValues)
                    .valueStyle(large: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Entradas", systemImage: "arrow.down.circle.fill")
                        .font(.caption.weight(.semibold))
                    MoneyText(value: Calc.entries(of: account, transactions: transactions),
                              hidden: hideValues)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Label("Saídas", systemImage: "arrow.up.circle.fill")
                        .font(.caption.weight(.semibold))
                    MoneyText(value: Calc.exits(of: account, transactions: transactions),
                              hidden: hideValues)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer()
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        // Altura fixa do cartão: alternar contas não empurra o
        // restante do dashboard para cima/baixo.
        .frame(maxWidth: .infinity, minHeight: 260, maxHeight: 260, alignment: .topLeading)
        .background(
            LinearGradient(colors: [Theme.deepGreen, Theme.graphite],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Conta \(account.name), \(account.type.rawValue), saldo \(money(Calc.balance(of: account, transactions: transactions), hidden: hideValues)), entradas \(money(Calc.entries(of: account, transactions: transactions), hidden: hideValues)), saídas \(money(Calc.exits(of: account, transactions: transactions), hidden: hideValues))")
    }

    // MARK: Últimas transações

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Últimas transações", icon: "clock.arrow.circlepath")
            if recentTransactions.isEmpty {
                Label("Sem transações. Toque em + para lançar receita ou despesa.",
                      systemImage: "tray")
                    .secondaryStyle()
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12, alignment: .top),
                                GridItem(.flexible(), spacing: 12, alignment: .top)],
                      alignment: .leading, spacing: 12) {
                ForEach(recentTransactions) { transaction in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: transactionIcon(transaction))
                            .foregroundStyle(transactionColor(transaction))
                            .frame(width: 32, height: 32)
                            .background(transactionColor(transaction).opacity(0.14),
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(transaction.desc.isEmpty ? transaction.kind.rawValue : transaction.desc)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Text(transaction.category)
                                .captionStyle()
                                .lineLimit(1)
                            HStack(spacing: 2) {
                                Text(transaction.kind == .despesa ? "−" : "+")
                                MoneyText(value: transaction.amount, hidden: hideValues)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(transaction.kind == .despesa ? Theme.dangerText : Theme.accentText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 72, maxHeight: 72, alignment: .topLeading)
                    .accessibilityElement(children: .combine)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func transactionIcon(_ transaction: FinanceTransaction) -> String {
        switch transaction.kind {
        case .receita: return "arrow.down.circle.fill"
        case .transferencia: return "arrow.left.arrow.right.circle.fill"
        case .despesa: return Theme.categoryIcon(transaction.category)
        }
    }

    private func transactionColor(_ transaction: FinanceTransaction) -> Color {
        switch transaction.kind {
        case .receita: return Theme.accentText
        case .transferencia: return Theme.graphite
        case .despesa: return Theme.categoryColor(transaction.category)
        }
    }

    // MARK: Pendências (mantido)

    private var pendingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Pendências", icon: "calendar.badge.clock") {
                MonthSelector(monthOffset: $monthOffset, text: displayedDate.monthYearText)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Falta pagar", systemImage: "arrow.up.circle.fill")
                        .foregroundStyle(Theme.dangerText).font(.subheadline.weight(.medium))
                    MoneyText(value: pendingPay, hidden: hideValues)
                        .valueStyle()
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Label("Recebido no mês", systemImage: "arrow.down.circle.fill")
                        .foregroundStyle(Theme.accentText).font(.subheadline.weight(.medium))
                    MoneyText(value: pendingReceive, hidden: hideValues)
                        .valueStyle()
                }
                Spacer()
            }
            Text("Inclui contas fixas, fatura e parcelas.")
                .captionStyle()
            Spacer(minLength: 0)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }
}

// MARK: - Valor monetário com privacidade (blur) e contagem animada

/// Mostra o valor em R$; no modo privacidade aplica blur (em vez de
/// trocar o texto) e, ao revelar, anima a contagem dos números.
/// Para acessibilidade, o valor nunca é lido quando oculto.
struct MoneyText: View {
    let value: Double
    let hidden: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayed: Double = 0

    var body: some View {
        Text(money(displayed, hidden: false))
            .monospacedDigit()
            .contentTransition(.numericText(value: displayed))
            .blur(radius: hidden ? 8 : 0)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: hidden)
            .accessibilityLabel(hidden ? "Valor oculto" : money(value, hidden: false))
            .onAppear { displayed = value }
            .onChange(of: value) { _, newValue in
                if reduceMotion {
                    displayed = newValue
                } else {
                    withAnimation(.easeInOut(duration: 0.6)) { displayed = newValue }
                }
            }
            .onChange(of: hidden) { _, isHidden in
                // Ao revelar, reconta do zero até o valor.
                guard !isHidden, !reduceMotion else {
                    displayed = value
                    return
                }
                displayed = 0
                withAnimation(.easeOut(duration: 0.7)) { displayed = value }
            }
    }
}

// MARK: - Árvore do saldo (SwiftUI puro, procedural)

/// Árvore cuja copa reflete a saúde do saldo da conta: saldo
/// positivo alto = copa maior e densa, com frutos sutis; saldo
/// pequeno = brotos; saldo <= 0 = galhos secos, poucas folhas
/// marrons caindo e chão seco. Cada conta tem sua árvore (seed).
/// A transição de saúde é animada (folhas nascem/caem) e as folhas
/// balançam de leve; com Reduce Motion, tudo estático. É um sinal
/// gentil, não um julgamento: sem vermelho agressivo.
struct TreeView: View, Animatable {
    let seed: Int
    var health: Double
    let animated: Bool
    @Environment(\.colorScheme) private var colorScheme

    var animatableData: Double {
        get { health }
        set { health = newValue }
    }

    var body: some View {
        if animated {
            // Canvas pequeno (104x112): redesenho a 15 fps é barato.
            TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { timeline in
                canvas(phase: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            canvas(phase: 0)
        }
    }

    private func canvas(phase: TimeInterval) -> some View {
        Canvas { context, size in
            TreeRenderer(seed: seed, health: health,
                         dark: colorScheme == .dark)
                .draw(in: &context, size: size, phase: animated ? phase : 0)
        }
    }
}

/// Gerador pseudoaleatório determinístico (mesma árvore por seed).
private struct SeededRandom {
    var state: UInt64
    init(seed: Int) {
        state = UInt64(bitPattern: Int64(seed &* 2_654_435_761 + 97)) | 1
    }
    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double((state >> 33) & 0xFF_FFFF) / Double(0x100_0000)
    }
    mutating func range(_ low: Double, _ high: Double) -> Double {
        low + next() * (high - low)
    }
}

private struct TreeRenderer {
    let seed: Int
    let health: Double
    let dark: Bool

    private struct Segment {
        let from: CGPoint
        let to: CGPoint
        let width: Double
    }
    private struct Leaf {
        let center: CGPoint   // coordenadas normalizadas 0...1
        let threshold: Double // nasce quando a densidade passa daqui
        let size: Double
        let tone: Double      // variação de cor por folha
    }

    func draw(in context: inout GraphicsContext, size: CGSize, phase: TimeInterval) {
        let h = min(max(health, 0), 1)
        var rng = SeededRandom(seed: seed)

        // Estrutura fixa por seed: tronco + galhos ramificados.
        var segments: [Segment] = []
        var endpoints: [CGPoint] = []
        grow(from: CGPoint(x: 0.50, y: 0.94), angle: rng.range(-0.05, 0.05),
             length: 0.30, width: 0.045, depth: 5,
             rng: &rng, segments: &segments, endpoints: &endpoints)

        // Folhas: ao redor das pontas dos galhos + preenchimento da copa.
        var leaves: [Leaf] = []
        for point in endpoints {
            for _ in 0..<6 {
                let offsetX = (rng.next() + rng.next() - 1) * 0.09
                let offsetY = (rng.next() + rng.next() - 1) * 0.09
                leaves.append(Leaf(
                    center: CGPoint(x: point.x + offsetX, y: point.y + offsetY),
                    threshold: rng.next(),
                    size: rng.range(0.035, 0.075),
                    tone: rng.next()))
            }
        }
        for _ in 0..<60 {
            let angle = rng.next() * 2 * .pi
            let radius = sqrt(rng.next())
            leaves.append(Leaf(
                center: CGPoint(x: 0.50 + cos(angle) * radius * 0.32,
                                y: 0.30 + sin(angle) * radius * 0.25),
                threshold: rng.next(),
                size: rng.range(0.04, 0.085),
                tone: rng.next()))
        }
        // Folhas caindo (só aparecem com a árvore seca/fraca).
        let falling: [Leaf] = (0..<9).map { _ in
            Leaf(center: CGPoint(x: rng.range(0.22, 0.78), y: rng.range(0.55, 0.88)),
                 threshold: rng.next(), size: rng.range(0.03, 0.055), tone: rng.next())
        }

        // A árvore cresce com a saúde, ancorada no chão — e o desenho
        // inteiro é ESCALADO PARA CABER no canvas (fit), nunca
        // truncado: medimos os limites reais da geometria (galhos,
        // folhas com seu raio, frutos, chão, balanço) e reduzimos a
        // escala até tudo caber com margem. Copa cheia em qualquer
        // seed fica menor se precisar, mas jamais cortada.
        let growth = 0.80 + 0.20 * h
        func grown(_ normalized: CGPoint, sway: Double = 0) -> CGPoint {
            CGPoint(x: 0.50 + (normalized.x - 0.50) * growth + sway,
                    y: 0.96 - (0.96 - normalized.y) * growth)
        }
        let leafUnit = 0.55 + 0.65 * h // tamanho da folha em unidades normalizadas
        var bounds = CGRect(x: 0.14, y: 0.915, width: 0.72, height: 0.055) // chão
        func include(_ point: CGPoint, radiusX: Double = 0, radiusY: Double = 0) {
            bounds = bounds.union(CGRect(x: point.x - radiusX, y: point.y - radiusY,
                                         width: radiusX * 2, height: radiusY * 2))
        }
        for segment in segments {
            include(grown(segment.from), radiusX: segment.width / 2 + 0.008, radiusY: segment.width / 2)
            include(grown(segment.to), radiusX: segment.width / 2 + 0.008, radiusY: segment.width / 2)
        }
        for leaf in leaves + falling {
            include(grown(leaf.center),
                    radiusX: leaf.size * leafUnit / 2 + 0.026, // + balanço/deriva
                    radiusY: leaf.size * leafUnit * 0.38 + 0.006)
        }
        include(grown(CGPoint(x: 0.50, y: 0.30)), radiusX: 0.34, radiusY: 0.24) // copa/frutos

        let inset: CGFloat = 7
        let available = CGSize(width: max(size.width - inset * 2, 1),
                               height: max(size.height - inset * 2, 1))
        let fitScale = min(available.width / max(bounds.width, 0.01),
                           available.height / max(bounds.height, 0.01))
        let originX = inset + (available.width - bounds.width * fitScale) / 2
            - bounds.minX * fitScale
        let originY = size.height - inset - bounds.maxY * fitScale // ancora no chão
        func point(_ normalized: CGPoint, sway: Double = 0) -> CGPoint {
            let g = grown(normalized, sway: sway)
            return CGPoint(x: originX + g.x * fitScale,
                           y: originY + g.y * fitScale)
        }
        let swayAmount = phase == 0 ? 0 : sin(phase * 0.9 + Double(seed)) * 0.006

        // Chão: verde com saúde, seco sem ela.
        let groundColor = mix((0.55, 0.47, 0.36), (0.16, 0.55, 0.30), h)
        let groundTopLeft = point(CGPoint(x: 0.14, y: 0.915))
        let groundRect = CGRect(x: groundTopLeft.x, y: groundTopLeft.y,
                                width: 0.72 * fitScale, height: 0.055 * fitScale)
        context.fill(Path(ellipseIn: groundRect),
                     with: .color(groundColor.opacity(dark ? 0.55 : 0.45)))

        // Brilho sutil atrás da copa no tema escuro (dentro do fit).
        if dark && h > 0.05 {
            let glowCenter = point(CGPoint(x: 0.50, y: 0.30))
            let glowRect = CGRect(x: glowCenter.x - 0.34 * fitScale,
                                  y: glowCenter.y - 0.24 * fitScale,
                                  width: 0.68 * fitScale, height: 0.48 * fitScale)
            context.fill(Path(ellipseIn: glowRect),
                         with: .color(Theme.vividGreen.opacity(0.10 * h)))
        }

        // Tronco e galhos: marrom-grafite, mais claro no escuro e
        // levemente acinzentado quando seco.
        let barkBase: (Double, Double, Double) = dark ? (0.55, 0.44, 0.34) : (0.36, 0.27, 0.19)
        let barkDry: (Double, Double, Double) = dark ? (0.48, 0.44, 0.40) : (0.45, 0.40, 0.34)
        let bark = mix(barkDry, barkBase, min(h * 2, 1))
        for segment in segments {
            var path = Path()
            path.move(to: point(segment.from))
            path.addLine(to: point(segment.to, sway: swayAmount * (0.96 - segment.to.y)))
            context.stroke(path, with: .color(bark),
                           style: StrokeStyle(lineWidth: max(1, segment.width * fitScale),
                                              lineCap: .round))
        }

        // Copa: densidade e tamanho das folhas escalam com a saúde;
        // cor vai do marrom seco ao verde vivo/profundo.
        let density = h <= 0.02 ? 0.035 : pow(h, 0.8)
        let leafScale = leafUnit * fitScale
        for leaf in leaves {
            let alpha = min(max((density - leaf.threshold) / 0.08, 0), 1)
            guard alpha > 0 else { continue }
            let sway = swayAmount * (0.96 - leaf.center.y)
                + (phase == 0 ? 0 : sin(phase * 1.4 + leaf.tone * 6.28) * 0.003)
            let center = point(leaf.center, sway: sway)
            let leafSize = leaf.size * leafScale
            let rect = CGRect(x: center.x - leafSize / 2, y: center.y - leafSize * 0.38,
                              width: leafSize, height: leafSize * 0.76)
            context.fill(Path(ellipseIn: rect),
                         with: .color(leafColor(tone: leaf.tone, health: h)
                                        .opacity(alpha * 0.92)))
        }

        // Frutos/pontos de luz discretos na copa cheia.
        if h > 0.72 {
            var fruitRng = SeededRandom(seed: seed + 41)
            let fruitAlpha = min((h - 0.72) / 0.28, 1)
            for _ in 0..<10 {
                let angle = fruitRng.next() * 2 * .pi
                let radius = sqrt(fruitRng.next())
                let center = point(CGPoint(x: 0.50 + cos(angle) * radius * 0.30,
                                           y: 0.30 + sin(angle) * radius * 0.20),
                                   sway: swayAmount * 0.6)
                let r = 0.016 * fitScale
                context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r,
                                                    width: r * 2, height: r * 2)),
                             with: .color(Color(red: 0.85, green: 0.92, blue: 0.45)
                                            .opacity(fruitAlpha * 0.9)))
            }
        }

        // Folhas marrons caindo quando a árvore está seca/fraca.
        if h < 0.30 {
            let fallAlpha = (0.30 - h) / 0.30
            for leaf in falling {
                let drift = phase == 0 ? 0 : sin(phase * 0.7 + leaf.tone * 6.28) * 0.02
                let center = point(leaf.center, sway: drift)
                let leafSize = leaf.size * fitScale * 0.8
                let rect = CGRect(x: center.x - leafSize / 2, y: center.y - leafSize * 0.38,
                                  width: leafSize, height: leafSize * 0.76)
                context.fill(Path(ellipseIn: rect),
                             with: .color(Color(red: 0.62, green: 0.45, blue: 0.26)
                                            .opacity(fallAlpha * 0.85)))
            }
        }
    }

    /// Ramificação recursiva determinística; pontas viram âncoras da copa.
    private func grow(from: CGPoint, angle: Double, length: Double,
                      width: Double, depth: Int, rng: inout SeededRandom,
                      segments: inout [Segment], endpoints: inout [CGPoint]) {
        let end = CGPoint(x: from.x + sin(angle) * length,
                          y: from.y - cos(angle) * length)
        segments.append(Segment(from: from, to: end, width: width))
        guard depth > 0 else {
            endpoints.append(end)
            return
        }
        if depth <= 2 { endpoints.append(end) }
        let children = depth == 5 ? 3 : 2
        for i in 0..<children {
            let spread = children == 3 ? Double(i - 1) * 0.42 : (i == 0 ? -0.34 : 0.34)
            grow(from: end,
                 angle: angle + spread + rng.range(-0.14, 0.14),
                 length: length * rng.range(0.68, 0.80),
                 width: width * 0.68,
                 depth: depth - 1,
                 rng: &rng, segments: &segments, endpoints: &endpoints)
        }
    }

    /// Marrom seco → oliva → verde profundo/vivo, com variação por folha.
    private func leafColor(tone: Double, health: Double) -> Color {
        let dry: (Double, Double, Double) = (0.62, 0.47, 0.28)
        let deep: (Double, Double, Double) = (0.08, 0.42, 0.22)
        let vivid: (Double, Double, Double) = dark
            ? (0.30, 0.90, 0.52) : (0.18, 0.80, 0.44)
        let green = mixRGB(deep, vivid, tone)
        let rgb = mixRGB(dry, green, min(health * 1.6, 1))
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }

    private func mixRGB(_ a: (Double, Double, Double),
                        _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
        let clamped = min(max(t, 0), 1)
        return (a.0 + (b.0 - a.0) * clamped,
                a.1 + (b.1 - a.1) * clamped,
                a.2 + (b.2 - a.2) * clamped)
    }

    private func mix(_ a: (Double, Double, Double),
                     _ b: (Double, Double, Double), _ t: Double) -> Color {
        let rgb = mixRGB(a, b, t)
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }
}

// MARK: - Editor da meta de orçamento

struct BudgetEditorView: View {
    @Binding var budget: Double
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Meta mensal (R$)", text: $text)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                } header: {
                    Text("Teto de gastos do mês")
                } footer: {
                    Text("Comparação mensal com esta meta. Vazio ou zero desativa.")
                }
                if budget > 0 {
                    Section {
                        Button("Remover meta", role: .destructive) {
                            budget = 0
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Orçamento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        budget = parseAmount(text)
                        dismiss()
                    }
                }
            }
            .onAppear {
                text = budget > 0
                    ? budget.formatted(.number.precision(.fractionLength(2))
                        .locale(Locale(identifier: "pt_BR")))
                    : ""
            }
        }
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 260)
        #endif
    }

    /// Aceita "1.500,00", "1500.00" ou "1500".
    private func parseAmount(_ raw: String) -> Double {
        let cleaned = raw
            .replacingOccurrences(of: "R$", with: "")
            .trimmingCharacters(in: .whitespaces)
        if cleaned.contains(",") {
            let normalized = cleaned
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: ".")
            return max(Double(normalized) ?? 0, 0)
        }
        return max(Double(cleaned) ?? 0, 0)
    }
}

// MARK: - Calendário mensal com marcadores de vencimento

struct MonthCalendarView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var loans: [Loan]
    @Query private var cardConfigs: [CardConfig]

    let year: Int
    let month: Int
    @State private var selectedDay: Int?

    private var daysInMonth: Int {
        let cal = Calendar.current
        let comps = DateComponents(year: year, month: month, day: 1)
        guard let date = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: date) else { return 30 }
        return range.count
    }
    private var firstWeekdayOffset: Int {
        let cal = Calendar.current
        let comps = DateComponents(year: year, month: month, day: 1)
        guard let date = cal.date(from: comps) else { return 0 }
        return cal.component(.weekday, from: date) - 1 // domingo = 0
    }
    private var today: Int? {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return (c.year == year && c.month == month) ? c.day : nil
    }

    private func commitments(on day: Int) -> [String] {
        var items: [String] = []
        for bill in bills where min(bill.dueDay, daysInMonth) == day {
            let paid = Calc.isFixedPaid(bill, payments: payments, year: year, month: month)
            items.append("\(bill.name) — \(money(bill.amount, hidden: hideValues))\(paid ? " (pago)" : "")")
        }
        for loan in loans where !loan.isFinished && min(loan.dueDay, daysInMonth) == day {
            items.append("Parcela \(loan.name) — \(money(loan.installmentAmount, hidden: hideValues))")
        }
        for card in cardConfigs {
            if card.hasClosingDay && min(card.closingDay, daysInMonth) == day {
                items.append("Fechamento (\(card.name))")
            }
            if min(card.dueDay, daysInMonth) == day {
                items.append("Vencimento (\(card.name))")
            }
        }
        return items
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Calendário", icon: "calendar")
            HStack {
                ForEach(Array(["D", "S", "T", "Q", "Q", "S", "S"].enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            let cells = Array(repeating: 0, count: firstWeekdayOffset) + Array(1...daysInMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if day == 0 {
                        Color.clear.frame(height: 40)
                    } else {
                        dayCell(day)
                    }
                }
            }
            if let selectedDay {
                let items = commitments(on: selectedDay)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Dia \(selectedDay)").font(.subheadline.weight(.semibold))
                    if items.isEmpty {
                        Text("Nenhum compromisso neste dia.")
                            .secondaryStyle()
                    } else {
                        ForEach(items, id: \.self) { item in
                            Label(item, systemImage: "circle.fill")
                                .font(.subheadline)
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .appCard()
        .onAppear { selectedDay = today }
    }

    private func dayCell(_ day: Int) -> some View {
        let hasCommitment = !commitments(on: day).isEmpty
        let isToday = day == today
        let isSelected = day == selectedDay
        return Button {
            selectedDay = day
        } label: {
            VStack(spacing: 3) {
                Text("\(day)")
                    .font(.subheadline.weight(isToday || isSelected ? .bold : .regular))
                Circle()
                    .fill(hasCommitment ? Theme.vividGreen : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(
                isSelected ? Theme.accentText.opacity(0.25) :
                isToday ? Theme.accentText.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dia \(day)\(hasCommitment ? ", com compromissos" : "")")
    }
}
