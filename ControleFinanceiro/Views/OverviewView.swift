import SwiftUI
import SwiftData

// Visão geral na composição do mockup aprovado (30/12/2026):
// cabeçalho com data, saudação e "Nova transação"; hero em gradiente
// verde profundo → grafite com saldo total dominante, variação do
// mês, ações e árvore grande à direita; grade de cards alinhados —
// Orçamento do mês | Despesas por categoria (anel 3D/plano) | Contas
// e, abaixo, Contas a pagar | Transações recentes. No iPhone a mesma
// composição empilhada: hero, orçamento, anel, contas, contas a
// pagar, transações. Dados reais do SwiftData; categoria sem gasto
// não aparece e mês sem despesa mostra estado vazio no card do anel.
// Alturas fixas por linha: trocar de mês nunca muda o tamanho dos
// cards (layout shift zero); só o redimensionamento da janela muda
// a grade.

struct OverviewView: View {
    /// Troca de aba a partir dos links "Ver todas"/"Ver extrato".
    var navigate: (AppTab) -> Void = { _ in }

    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("userName") private var userName = ""
    @AppStorage("monthlyBudget") private var monthlyBudget = 0.0
    @AppStorage("expensesDonut3D") private var donut3D = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var purchases: [CardPurchase]
    @Query private var loans: [Loan]

    @State private var monthOffset = 0
    @State private var showingCalendar = false
    @State private var showingNewTransaction = false
    @State private var showingTransfer = false
    @State private var showingReport = false
    @State private var showingBudgetEditor = false
    @State private var editingTransaction: FinanceTransaction?

    private var displayedDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var year: Int { Calendar.current.component(.year, from: displayedDate) }
    private var month: Int { Calendar.current.component(.month, from: displayedDate) }
    private var monthName: String {
        displayedDate.formatted(.dateTime.month(.wide)
            .locale(Locale(identifier: "pt_BR")))
    }

    private var totalBalance: Double {
        accounts.reduce(0) { $0 + Calc.balance(of: $1, transactions: transactions) }
    }
    private var pendingPay: Double {
        Calc.pendingToPay(bills: bills, payments: payments, purchases: purchases,
                          loans: loans, year: year, month: month)
    }
    private var monthIncome: Double {
        transactions
            .filter { $0.kind == .receita
                      && Calc.isLinked($0, accounts: accounts)
                      && Calc.isSameMonth($0.date, year: year, month: month) }
            .reduce(0) { $0 + $1.amount }
    }
    private var monthExpensesTotal: Double {
        Calc.expenses(transactions: transactions, year: year, month: month)
            .filter { Calc.isLinked($0, accounts: accounts) }
            .reduce(0) { $0 + $1.amount }
    }
    /// Variação do mês exibido: receitas menos despesas (todas as contas).
    private var netMonth: Double { monthIncome - monthExpensesTotal }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 6..<12: return "Bom dia"
        case 12..<18: return "Boa tarde"
        default: return "Boa noite"
        }
    }
    private var todayText: String {
        Date().formatted(.dateTime.weekday(.wide).day().month(.wide)
            .locale(Locale(identifier: "pt_BR")))
            .capitalized
    }

    /// Saúde da árvore do hero (0 = seca, 1 = copa cheia), a partir do
    /// saldo total: escala saturante (R$ 100 é broto, R$ 10 mil é copa
    /// cheia) combinada à cobertura da meta (3 meses de meta = cheia).
    /// Saldo <= 0 é seca.
    private var treeHealth: Double {
        guard totalBalance > 0 else { return 0 }
        let saturating = totalBalance / (totalBalance + 2_500)
        let budgetCoverage = monthlyBudget > 0
            ? min(totalBalance / (monthlyBudget * 3), 1) : 0
        return min(max(saturating, budgetCoverage), 1)
    }

    private var expensesByCategory: [(category: String, total: Double)] {
        Dictionary(grouping: Calc.expenses(transactions: transactions, year: year, month: month)
                       .filter { Calc.isLinked($0, accounts: accounts) },
                   by: \.category)
            .map { (category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    /// Fatias do anel: até 5 linhas na legenda; acima disso as menores
    /// somam em "Outras" para o total do centro continuar exato.
    private var donutSlices: [DonutSlice] {
        let categories = expensesByCategory
        guard categories.count > 5 else {
            return categories.map {
                DonutSlice(id: $0.category, label: $0.category, value: $0.total,
                           color: Theme.categoryColor($0.category))
            }
        }
        var slices = categories.prefix(4).map {
            DonutSlice(id: $0.category, label: $0.category, value: $0.total,
                       color: Theme.categoryColor($0.category))
        }
        slices.append(DonutSlice(
            id: "Outras", label: "Outras",
            value: categories.dropFirst(4).reduce(0) { $0 + $1.total },
            color: Theme.secondaryText))
        return slices
    }

    private var unpaidBills: [FixedBill] {
        bills
            .filter { !Calc.isFixedPaid($0, payments: payments, year: year, month: month) }
            .sorted { $0.dueDay < $1.dueDay }
    }

    private var recentTransactions: [FinanceTransaction] {
        Array(transactions.sorted { $0.date > $1.date }.prefix(4))
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space4) {
                    header(width: geo.size.width)
                    if showingCalendar {
                        MonthCalendarView(year: year, month: month)
                    }
                    heroCard(width: geo.size.width)
                    dashboard(width: geo.size.width)
                }
                .padding(.horizontal, DS.screenPadding)
                .padding(.top, DS.space8)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: 1240)
                .frame(maxWidth: .infinity)
            }
            // Respiro sob a toolbar translúcida: cabeçalho e hero
            // nunca nascem cortados atrás da barra (Mac/iPad).
            .contentMargins(.top, DS.space4, for: .scrollContent)
        }
        .appBackground()
        .navigationTitle("Visão geral")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNewTransaction) { TransactionFormView() }
        .sheet(isPresented: $showingTransfer) { TransferFormView() }
        .sheet(isPresented: $showingReport) { MonthReportView(year: year, month: month) }
        .sheet(item: $editingTransaction) { transaction in
            TransactionFormView(editing: transaction)
        }
        .sheet(isPresented: $showingBudgetEditor) {
            BudgetEditorView(budget: $monthlyBudget)
        }
    }

    // MARK: Grade (mockup: 3 cards + 2 cards; iPhone empilhado)

    private let rowOneHeight: CGFloat = 352
    private let rowTwoHeight: CGFloat = 384

    @ViewBuilder
    private func dashboard(width: CGFloat) -> some View {
        if width >= 1080 {
            // Mac/iPad largo: Orçamento | Anel | Contas, alturas iguais.
            HStack(alignment: .top, spacing: DS.space4) {
                budgetCard.frame(maxWidth: .infinity)
                donutCard(donutSize: width >= 1280 ? 176 : 144,
                          legendRowHeight: 36).frame(maxWidth: .infinity)
                accountsCard.frame(maxWidth: .infinity)
            }
            .frame(height: rowOneHeight)
            HStack(alignment: .top, spacing: DS.space4) {
                billsCard.frame(maxWidth: .infinity)
                recentCard.frame(maxWidth: .infinity)
            }
            .frame(height: rowTwoHeight)
        } else if width >= 680 {
            HStack(alignment: .top, spacing: DS.space4) {
                budgetCard.frame(maxWidth: .infinity)
                donutCard(donutSize: 144, legendRowHeight: 36).frame(maxWidth: .infinity)
            }
            .frame(height: rowOneHeight)
            HStack(alignment: .top, spacing: DS.space4) {
                accountsCard.frame(maxWidth: .infinity)
                billsCard.frame(maxWidth: .infinity)
            }
            .frame(height: rowTwoHeight)
            recentCard.frame(height: rowTwoHeight)
        } else {
            budgetCard.frame(height: rowOneHeight)
            donutCard(donutSize: 144, legendRowHeight: 36).frame(height: rowOneHeight)
            accountsCard.frame(height: rowOneHeight)
            billsCard.frame(height: rowTwoHeight)
            recentCard.frame(height: rowTwoHeight)
        }
    }

    // MARK: Cabeçalho (data, título, saudação, ações)

    @ViewBuilder
    private func header(width: CGFloat) -> some View {
        if width >= 680 {
            HStack(alignment: .top, spacing: DS.space4) {
                headerTexts
                Spacer(minLength: DS.space2)
                VStack(alignment: .trailing, spacing: DS.space2) {
                    HStack(spacing: DS.space2) {
                        headerIconButtons
                        newTransactionButton
                    }
                    MonthSelector(monthOffset: $monthOffset,
                                  text: displayedDate.monthYearText)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: DS.space3) {
                headerTexts
                HStack(spacing: DS.space2) {
                    newTransactionButton
                    headerIconButtons
                }
                MonthSelector(monthOffset: $monthOffset,
                              text: displayedDate.monthYearText)
            }
        }
    }

    private var headerTexts: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(todayText)
                .font(DS.secondary)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text("Visão geral").screenTitleStyle().lineLimit(1)
            Text(userName.isEmpty
                 ? "\(greeting). Aqui está o resumo do seu mês."
                 : "\(greeting), \(userName). Aqui está o resumo do seu mês.")
                .secondaryStyle()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder
    private var headerIconButtons: some View {
        headerIconButton("calendar",
                         label: showingCalendar ? "Fechar calendário" : "Abrir calendário do mês") {
            withAnimation(.snappy) { showingCalendar.toggle() }
        }
        headerIconButton("arrow.left.arrow.right", label: "Transferir") {
            showingTransfer = true
        }
        headerIconButton("doc.text", label: "Relatório do mês") {
            showingReport = true
        }
    }

    private var newTransactionButton: some View {
        Button {
            showingNewTransaction = true
        } label: {
            Label("Nova transação", systemImage: "plus")
                .font(DS.button)
                .foregroundStyle(.white)
                .padding(.horizontal, DS.space4)
                .frame(minHeight: DS.buttonHeight)
                .background(Theme.mainGradient,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                               style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Nova transação")
    }

    private func headerIconButton(_ icon: String, label: String,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                .background(Theme.surfaceFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.radiusM,
                                          style: .continuous)
                    .strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
                .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                               style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Hero (saldo total, variação do mês, árvore grande)

    private func heroCard(width: CGFloat) -> some View {
        let wide = width >= 680
        return Group {
            if wide {
                HStack(alignment: .center, spacing: DS.space4) {
                    VStack(alignment: .leading, spacing: DS.space4) {
                        heroTexts(wide: true)
                        Spacer(minLength: 0)
                        heroButtons
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    heroTree(size: 248)
                }
                .frame(minHeight: 304, maxHeight: 304)
            } else {
                VStack(alignment: .leading, spacing: DS.space4) {
                    HStack(alignment: .center, spacing: DS.space3) {
                        heroTexts(wide: false)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        heroTree(size: 128)
                    }
                    heroButtons
                }
                .frame(minHeight: 256, maxHeight: 256)
            }
        }
        .padding(DS.space6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Theme.deepGreen, Theme.graphite],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 20, y: 8)
    }

    private func heroTexts(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            HStack(spacing: DS.space2) {
                Image(systemName: hideValues ? "eye.slash" : "eye")
                    .font(DS.iconFontS)
                    .accessibilityHidden(true)
                Text("Saldo total")
                    .font(DS.secondary.weight(.medium))
            }
            .foregroundStyle(Color.white.opacity(0.78))
            MoneyText(value: totalBalance, hidden: hideValues)
                .font(wide ? DS.valueDisplay : DS.valueLarge)
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(height: wide ? 56 : 44, alignment: .leading)
            monthVariationChip
        }
    }

    private var heroButtons: some View {
        HStack(spacing: DS.space3) {
            Button {
                showingNewTransaction = true
            } label: {
                Text("Adicionar valor")
                    .font(DS.button)
                    .foregroundStyle(Theme.deepGreen)
                    .padding(.horizontal, DS.space4)
                    .frame(minHeight: DS.buttonHeight)
                    .background(Color.white,
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                                   style: .continuous))
            }
            .buttonStyle(.plain)
            Button {
                hideValues.toggle()
            } label: {
                Label(hideValues ? "Mostrar saldo" : "Ocultar saldo",
                      systemImage: hideValues ? "eye" : "eye.slash")
                    .font(DS.button)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.space4)
                    .frame(minHeight: DS.buttonHeight)
                    .background(Color.white.opacity(0.10),
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.radiusM,
                                              style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28),
                                      lineWidth: DS.hairline))
                    .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                                   style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hideValues ? "Mostrar saldo" : "Ocultar saldo")
        }
    }

    /// Árvore do saldo com brilho verde atrás, como no mockup. No
    /// modo privacidade fica neutra e borrada, sem revelar o sinal.
    private func heroTree(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Theme.vividGreen.opacity(0.32), Color.clear],
                    center: .center, startRadius: 0, endRadius: size * 0.55))
                .frame(width: size * 1.1, height: size * 1.1)
                .accessibilityHidden(true)
            TreeView(seed: 0,
                     health: hideValues ? 0.5 : treeHealth,
                     animated: !reduceMotion)
                .frame(width: size, height: size)
                .blur(radius: hideValues ? 6 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.8),
                           value: treeHealth)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hideValues
            ? "Árvore do saldo, valores ocultos"
            : "Árvore do saldo total \(money(totalBalance, hidden: false))")
    }

    /// Chip da variação do mês (receitas − despesas). Oculto não
    /// mostra valor nem sinal.
    private var monthVariationChip: some View {
        HStack(spacing: DS.space1) {
            if hideValues {
                Image(systemName: "eye.slash").font(DS.iconFontS)
                Text("Valores ocultos")
            } else {
                Image(systemName: netMonth >= 0
                      ? "arrow.up.right" : "arrow.down.right")
                    .font(DS.iconFontS)
                Text("\(netMonth >= 0 ? "+" : "−") \(money(abs(netMonth), hidden: false)) em \(monthName)")
                    .monospacedDigit()
            }
        }
        .font(DS.chip)
        .foregroundStyle(hideValues ? Color.white.opacity(0.78) : Theme.vividGreen)
        .padding(.horizontal, DS.space3)
        .frame(minHeight: 32)
        .background(Color.white.opacity(0.10), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16),
                                        lineWidth: DS.hairline))
        .lineLimit(1)
        .accessibilityLabel(hideValues
            ? "Variação do mês oculta"
            : "Variação de \(monthName): \(money(netMonth, hidden: false))")
    }

    // MARK: Orçamento do mês (blocos Pago × Pendente, como no mockup)

    private var budgetCard: some View {
        let paid = monthExpensesTotal
        let pending = pendingPay
        let total = paid + pending
        return VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Orçamento do mês",
                       subtitle: displayedDate.monthYearText) {
                Button(monthlyBudget > 0 ? "Editar meta" : "Definir meta") {
                    showingBudgetEditor = true
                }
                .tertiaryButton()
            }
            budgetBlocks(paid: paid, pending: pending)
            HStack(alignment: .top, spacing: DS.space4) {
                budgetLegend(label: "Pago", value: paid,
                             percent: total > 0 ? paid / total : 0,
                             color: Theme.vividGreen)
                budgetLegend(label: "Pendente", value: pending,
                             percent: total > 0 ? pending / total : 0,
                             color: Theme.secondaryText)
            }
            Spacer(minLength: 0)
            RowDivider()
            HStack(spacing: DS.space3) {
                Text(monthlyBudget > 0
                     ? "Meta de \(money(monthlyBudget, hidden: hideValues))"
                     : "Meta não definida")
                    .secondaryStyle()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: DS.space2)
                if monthlyBudget > 0 && !hideValues {
                    if total <= monthlyBudget {
                        Label("No ritmo", systemImage: "checkmark")
                            .font(DS.secondary.weight(.semibold))
                            .foregroundStyle(Theme.accentText)
                    } else {
                        Label("Acima da meta", systemImage: "exclamationmark")
                            .font(DS.secondary.weight(.semibold))
                            .foregroundStyle(Theme.dangerText)
                    }
                }
            }
            .frame(minHeight: 24)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    /// Blocos proporcionais Pago (verde) e Pendente (grafite), com o
    /// rótulo dentro do bloco. Sem movimento, um bloco neutro só.
    private func budgetBlocks(paid: Double, pending: Double) -> some View {
        GeometryReader { geo in
            let total = paid + pending
            if total <= 0 {
                Text("Sem movimento neste mês")
                    .font(DS.secondary.weight(.medium))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(DS.space3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .bottomLeading)
                    .background(Theme.surfaceFill,
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
            } else {
                let gap: CGFloat = paid > 0 && pending > 0 ? DS.space2 : 0
                let available = geo.size.width - gap
                let paidWidth = paid > 0
                    ? min(max(available * paid / total, 64), available)
                    : 0
                HStack(spacing: gap) {
                    if paid > 0 {
                        budgetBlock(label: "Pago", width: paidWidth,
                                    fill: LinearGradient(
                                        colors: [Theme.deepGreen, Theme.vividGreen],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing),
                                    textColor: .white)
                    }
                    if pending > 0 {
                        budgetBlock(label: "Pendente",
                                    width: available - paidWidth,
                                    fill: LinearGradient(
                                        colors: [Theme.graphite, Theme.graphite],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing),
                                    textColor: Color.white.opacity(0.85))
                    }
                }
                .blur(radius: hideValues ? 5 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35),
                           value: hideValues)
            }
        }
        .frame(height: 96)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hideValues
            ? "Orçamento do mês com valores ocultos"
            : "Pago \(money(paid, hidden: false)), pendente \(money(pending, hidden: false))")
    }

    private func budgetBlock(label: String, width: CGFloat,
                             fill: LinearGradient, textColor: Color) -> some View {
        Text(label)
            .font(DS.secondary.weight(.semibold))
            .foregroundStyle(textColor)
            .lineLimit(1)
            .padding(.leading, DS.space3)
            .padding(.bottom, DS.space3)
            .frame(width: width, height: 96, alignment: .bottomLeading)
            .background(fill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .clipped()
    }

    private func budgetLegend(label: String, value: Double,
                              percent: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            HStack(spacing: DS.space2) {
                Circle().fill(color).frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(label).font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
            }
            HStack(spacing: DS.space2) {
                MoneyText(value: value, hidden: hideValues)
                    .font(DS.cardTitleStrong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(hideValues ? "••%" : "\(Int((percent * 100).rounded()))%")
                    .font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Despesas por categoria (anel 3D/plano na Visão geral)

    private func donutCard(donutSize: CGFloat, legendRowHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Despesas por categoria",
                       subtitle: displayedDate.monthYearText) {
                DonutModeToggle(is3D: $donut3D)
            }
            if donutSlices.isEmpty {
                // Estado vazio discreto: anel pequeno e fino no
                // centro da área de conteúdo, sem dominar o card.
                VStack(spacing: DS.space3) {
                    ZStack {
                        Circle()
                            .stroke(Theme.surfaceStroke,
                                    style: StrokeStyle(lineWidth: 12,
                                                       lineCap: .round))
                        Image(systemName: "chart.pie")
                            .font(DS.iconFontL)
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true)
                    }
                    .frame(width: 112, height: 112)
                    Text("Sem despesas neste mês")
                        .secondaryStyle()
                    Text("Lance uma despesa para ver as categorias aqui.")
                        .captionStyle()
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .combine)
            } else {
                BudgetDonutView(
                    slices: donutSlices,
                    total: monthExpensesTotal,
                    hidden: hideValues,
                    is3D: $donut3D,
                    donutSize: donutSize,
                    legendMinWidth: 104,
                    legendRowHeight: legendRowHeight,
                    showLegendPercent: false,
                    centerSubtitle: "em \(monthName)"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Spacer(minLength: 0)
            RowDivider()
            HStack(spacing: DS.space3) {
                Text("Total em \(monthName)").secondaryStyle().lineLimit(1)
                Spacer(minLength: DS.space2)
                MoneyText(value: monthExpensesTotal, hidden: hideValues)
                    .font(DS.cardTitleStrong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minHeight: 24)
            .accessibilityElement(children: .combine)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    // MARK: Contas (linhas com logo, nome, tipo e saldo)

    private var accountsCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Contas", subtitle: "Saldos por conta") {
                Button {
                    navigate(.accounts)
                } label: {
                    HStack(spacing: DS.space1) {
                        Text("Ver todas")
                        Image(systemName: "chevron.down").font(DS.iconFontS)
                    }
                }
                .tertiaryButton()
                .accessibilityLabel("Ver todas as contas")
            }
            VStack(spacing: 0) {
                if accounts.isEmpty {
                    Text("Nenhuma conta cadastrada")
                        .secondaryStyle()
                        .frame(maxWidth: .infinity, minHeight: 52,
                               alignment: .leading)
                }
                ForEach(0..<3, id: \.self) { index in
                    if index < accounts.count {
                        accountRow(accounts[index])
                    } else if !accounts.isEmpty {
                        Color.clear.frame(height: 48)
                            .accessibilityHidden(true)
                    }
                }
                // Linha "+N contas" sempre reservada (mesma altura
                // com ou sem contas extras: rodapé não pula).
                Text(accounts.count > 3
                     ? "+ \(accounts.count - 3) \(accounts.count - 3 == 1 ? "conta" : "contas")"
                     : " ")
                    .captionStyle()
                    .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                    .accessibilityHidden(accounts.count <= 3)
            }
            Spacer(minLength: 0)
            RowDivider()
            HStack(spacing: DS.space3) {
                Text("Saldo em contas").secondaryStyle().lineLimit(1)
                Spacer(minLength: DS.space2)
                MoneyText(value: totalBalance, hidden: hideValues)
                    .font(DS.cardTitleStrong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minHeight: 24)
            .accessibilityElement(children: .combine)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func accountRow(_ account: Account) -> some View {
        HStack(spacing: DS.space3) {
            InstitutionBadge(account: account, size: 44)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(account.name)
                    .itemTitleStyle()
                    .lineLimit(1)
                Text("\(account.type.rawValue)\(account.isMain ? " · principal" : "")")
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            MoneyText(value: Calc.balance(of: account, transactions: transactions),
                      hidden: hideValues)
                .font(DS.itemTitle)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(height: 52)
        .accessibilityElement(children: .combine)
    }

    // MARK: Contas a pagar (próximos vencimentos, check paga)

    private var billsCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Contas a pagar",
                       subtitle: "Próximos vencimentos") {
                if unpaidBills.isEmpty {
                    StatusChip(text: "Em dia", icon: "checkmark")
                } else {
                    StatusChip(text: unpaidBills.count == 1
                               ? "1 pendente" : "\(unpaidBills.count) pendentes")
                }
            }
            VStack(spacing: 0) {
                if unpaidBills.isEmpty {
                    Text(bills.isEmpty
                         ? "Nenhuma conta fixa cadastrada"
                         : "Tudo pago neste mês")
                        .secondaryStyle()
                        .frame(maxWidth: .infinity, minHeight: 52,
                               alignment: .leading)
                }
                ForEach(0..<3, id: \.self) { index in
                    if index < unpaidBills.count {
                        billRow(unpaidBills[index])
                        if index < min(unpaidBills.count, 3) - 1 {
                            RowDivider()
                        }
                    } else if !unpaidBills.isEmpty {
                        Color.clear.frame(height: 48)
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(height: 146, alignment: .top)
            Spacer(minLength: 0)
            RowDivider()
            HStack(alignment: .top, spacing: DS.space4) {
                footerMetric(label: "Falta pagar", value: pendingPay,
                             color: Theme.dangerText)
                footerMetric(label: "Saldo após pendências",
                             value: totalBalance - pendingPay,
                             color: Color.primary)
            }
            Button {
                navigate(.fixed)
            } label: {
                HStack(spacing: DS.space1) {
                    Text("Ver todas as contas a pagar")
                    Image(systemName: "chevron.right").font(DS.iconFontS)
                }
                .font(DS.secondary.weight(.semibold))
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ver todas as contas a pagar")
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func billRow(_ bill: FixedBill) -> some View {
        HStack(spacing: DS.space3) {
            Image(systemName: Theme.categoryIcon(bill.category))
                .font(DS.iconFont)
                .foregroundStyle(Theme.categoryColor(bill.category))
                .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                .background(Theme.categoryColor(bill.category).opacity(0.14),
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(bill.name).itemTitleStyle().lineLimit(1)
                Text("Vence dia \(bill.dueDay) de \(monthName)")
                    .captionStyle().lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            MoneyText(value: bill.amount, hidden: hideValues)
                .font(DS.itemTitle)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Button {
                payBill(bill)
            } label: {
                Image(systemName: "checkmark.circle")
                    .font(DS.iconFontL)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Marcar \(bill.name) como paga")
        }
        .frame(height: 48)
    }

    /// Mesmo pagamento da tela Fixas: registra o pagamento do mês e
    /// o lançamento de despesa vinculado (desfazer fica em Fixas).
    private func payBill(_ bill: FixedBill) {
        let payment = FixedPayment(billID: bill.id, year: year, month: month)
        context.insert(payment)
        context.insert(FinanceTransaction(
            kind: .despesa, desc: bill.name, amount: bill.amount,
            category: bill.category, accountID: bill.accountID,
            sourceID: payment.id))
    }

    private func footerMetric(label: String, value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            MoneyText(value: value, hidden: hideValues)
                .font(DS.cardTitleStrong)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Transações recentes

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Transações recentes", subtitle: "Últimos lançamentos") {
                Button {
                    navigate(.expenses)
                } label: {
                    HStack(spacing: DS.space1) {
                        Text("Ver extrato")
                        Image(systemName: "chevron.down").font(DS.iconFontS)
                    }
                }
                .tertiaryButton()
                .accessibilityLabel("Ver extrato de despesas")
            }
            VStack(spacing: DS.space3) {
                if recentTransactions.isEmpty {
                    Text("Sem transações. Toque em Nova transação para lançar.")
                        .secondaryStyle()
                        .frame(maxWidth: .infinity, minHeight: 52,
                               alignment: .leading)
                }
                ForEach(recentTransactions) { transaction in
                    recentRow(transaction)
                }
            }
            .frame(height: 260, alignment: .top)
            Spacer(minLength: 0)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    private func recentRow(_ transaction: FinanceTransaction) -> some View {
        HStack(spacing: DS.space3) {
            Image(systemName: transactionIcon(transaction))
                .font(DS.iconFont)
                .foregroundStyle(transactionColor(transaction))
                .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                .background(transactionColor(transaction).opacity(0.14),
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(transaction.desc.isEmpty
                     ? transaction.kind.rawValue : transaction.desc)
                    .itemTitleStyle()
                    .lineLimit(1)
                Text("\(transactionDayText(transaction.date)) · \(transaction.date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "pt_BR"))))")
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            Text(signedAmountText(transaction))
                .font(DS.itemTitle)
                .monospacedDigit()
                .foregroundStyle(transaction.kind == .receita
                                 ? Theme.accentText : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Image(systemName: "pencil")
                .font(DS.iconFontS)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
        }
        .frame(height: 56)
        .contentShape(Rectangle())
        .onTapGesture { editingTransaction = transaction }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toque para editar ou excluir")
    }

    private func transactionDayText(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Hoje" }
        if cal.isDateInYesterday(date) { return "Ontem" }
        return date.shortText
    }

    /// Valor com sinal; oculto não mostra sinal nem valor.
    private func signedAmountText(_ transaction: FinanceTransaction) -> String {
        if hideValues { return money(transaction.amount, hidden: true) }
        switch transaction.kind {
        case .receita: return "+ \(money(transaction.amount, hidden: false))"
        case .despesa: return "− \(money(transaction.amount, hidden: false))"
        case .transferencia: return money(transaction.amount, hidden: false)
        }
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
        case .transferencia: return Theme.secondaryText
        case .despesa: return Theme.categoryColor(transaction.category)
        }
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
        VStack(alignment: .leading, spacing: DS.space3) {
            CardHeader(title: "Calendário", icon: "calendar")
            HStack {
                ForEach(Array(["D", "S", "T", "Q", "Q", "S", "S"].enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(DS.chip)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            let cells = Array(repeating: 0, count: firstWeekdayOffset) + Array(1...daysInMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: DS.space2) {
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
                VStack(alignment: .leading, spacing: DS.space2) {
                    Text("Dia \(selectedDay)").font(DS.itemTitle)
                    if items.isEmpty {
                        Text("Nenhum compromisso neste dia.")
                            .secondaryStyle()
                    } else {
                        ForEach(items, id: \.self) { item in
                            Label(item, systemImage: "circle.fill")
                                .font(DS.secondary)
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .padding(.top, DS.space1)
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
            VStack(spacing: DS.space1) {
                Text("\(day)")
                    .font(DS.secondary.weight(isToday || isSelected ? .bold : .regular))
                Circle()
                    .fill(hasCommitment ? Theme.vividGreen : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(
                isSelected ? Theme.accentText.opacity(0.25) :
                isToday ? Theme.accentText.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: DS.radiusS, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dia \(day)\(hasCommitment ? ", com compromissos" : "")")
    }
}
