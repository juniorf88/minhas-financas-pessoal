import SwiftUI
import SwiftData

// Visão geral a partir do mockup aprovado pelo Junior
// (31/12/2026), com as correções dele: breadcrumb + seletor de
// mês em cápsula + ocultar valores e tema claro/escuro em botões
// circulares lado a lado no topo + "+ Nova transação" verde vivo
// sólido; eyebrow verde do mês, título "Visão financeira",
// subtítulo e "Dados atualizados agora"; herói em gradiente
// verde profundo → grafite com saldo do mês, frase de estado,
// barra fina, entradas/saídas e árvore grande à direita; grade
// 2×2 Entradas | Saídas | Orçamento do mês | Investimentos, sem
// card largo de orçamento: o orçamento vive só no card menor da
// grade, com barra fina, percentual restante e os valores de
// utilizado, restante e meta. Abaixo: anel interativo (relatório
// do mês no cabeçalho desse card, um lugar só), contas, contas a
// pagar e transações recentes. No iPhone a mesma ordem
// empilhada. Dados reais do SwiftData. Alturas fixas por
// fileira: a troca de mês nunca muda o tamanho dos cards
// (layout shift zero).

struct OverviewView: View {
    /// Troca de aba a partir dos links "Ver todas"/"Ver extrato".
    var navigate: (AppTab) -> Void = { _ in }

    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("monthlyBudget") private var monthlyBudget = 0.0
    @AppStorage("expensesDonut3D") private var donut3D = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var purchases: [CardPurchase]
    @Query private var loans: [Loan]
    @Query private var investments: [Investment]

    @State private var monthOffset = 0
    @State private var showingCalendar = false
    @State private var showingNewTransaction = false
    @State private var showingTransfer = false
    @State private var showingReport = false
    @State private var showingBudgetEditor = false
    @State private var editingTransaction: FinanceTransaction?
    @State private var hideHovering = false
    @State private var budgetHovering = false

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
    /// Saldo do mês exibido: entradas menos saídas (valor do herói).
    private var netMonth: Double { monthIncome - monthExpensesTotal }
    /// Saldo investido real: soma do valor atual das posições.
    private var investedTotal: Double {
        investments.reduce(0) { $0 + $1.currentValue }
    }
    /// Orçamento: utilizado = saídas do mês; restante e fração da barra.
    private var budgetRemaining: Double { monthlyBudget - monthExpensesTotal }
    private var budgetFraction: Double? {
        monthlyBudget > 0 ? monthExpensesTotal / monthlyBudget : nil
    }
    /// Barra do herói: no positivo, quanto das entradas restou;
    /// no negativo, a fatia do déficit nas saídas (vermelha e
    /// legível, nunca um ponto quase vazio).
    private var heroFraction: Double {
        if netMonth >= 0 {
            return monthIncome > 0 ? netMonth / monthIncome : 0
        }
        return monthExpensesTotal > 0
            ? min(abs(netMonth) / monthExpensesTotal, 1) : 1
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
            ScreenScaffold {
                header(width: geo.size.width)
                heroAndMetrics(width: geo.size.width)
                dashboard(width: geo.size.width)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: monthOffset)
        .sheet(isPresented: $showingNewTransaction) { TransactionFormView() }
        .sheet(isPresented: $showingCalendar) {
            CalendarSheetView(year: year, month: month,
                              monthText: displayedDate.monthYearText)
        }
        .sheet(isPresented: $showingTransfer) { TransferFormView() }
        .sheet(isPresented: $showingReport) { MonthReportView(year: year, month: month) }
        .sheet(item: $editingTransaction) { transaction in
            TransactionFormView(editing: transaction)
        }
        .sheet(isPresented: $showingBudgetEditor) {
            BudgetEditorView(budget: $monthlyBudget)
        }
    }

    // MARK: Grade abaixo do herói (fileiras de altura igual)

    /// 384 acomoda cabeçalho, anel de 192 (ou legenda de 5 linhas
    /// de 36) e rodapé do card de despesas sem aperto; 416 dá o
    /// mesmo respiro a contas a pagar e transações recentes. Na
    /// largura do iPhone a legenda do anel vai para baixo do
    /// círculo, com valor e percentual legíveis, e o card ganha
    /// altura própria fixa (512) para essa pilha. Altura do card
    /// e do gráfico nunca mudam ao interagir ou trocar de mês.
    private let rowOneHeight: CGFloat = 384
    private let rowTwoHeight: CGFloat = 416
    private let donutPhoneHeight: CGFloat = 512

    @ViewBuilder
    private func dashboard(width: CGFloat) -> some View {
        if width >= 900 {
            // Anel grande e legenda larga: centro do círculo com
            // área de texto maior e percentual ao lado do valor.
            HStack(alignment: .top, spacing: DS.space4) {
                donutCard(donutSize: width >= 1080 ? 192 : 160,
                          legendMinWidth: width >= 1080 ? 220 : 200,
                          legendRowHeight: 36).frame(maxWidth: .infinity, maxHeight: .infinity)
                accountsCard.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: rowOneHeight)
            billsAndRecentRow
        } else if width >= 680 {
            // Largura média: despesas e contas em largura total,
            // um card por fileira, sem legenda espremida ao lado
            // do anel; contas a pagar e recentes seguem em dupla.
            donutCard(donutSize: 192, legendMinWidth: 220,
                      legendRowHeight: 36).frame(height: rowOneHeight)
            accountsCard.frame(height: rowOneHeight)
            billsAndRecentRow
        } else {
            donutCard(donutSize: 152, legendMinWidth: 196,
                      legendRowHeight: 34).frame(height: donutPhoneHeight)
            accountsCard.frame(height: rowOneHeight)
            billsCard.frame(height: rowTwoHeight)
            recentCard.frame(height: rowTwoHeight)
        }
    }

    private var billsAndRecentRow: some View {
        HStack(alignment: .top, spacing: DS.space4) {
            billsCard.frame(maxWidth: .infinity, maxHeight: .infinity)
            recentCard.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: rowTwoHeight)
    }

    // MARK: Herói + grade de métricas (forma da referência)

    /// Largo: herói à esquerda, grade 2×2 à direita, mesma altura.
    /// Estreito: herói empilhado e métricas em 2 colunas.
    @ViewBuilder
    private func heroAndMetrics(width: CGFloat) -> some View {
        if width >= 1080 {
            HStack(alignment: .top, spacing: DS.space4) {
                heroCard(width: width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)
                metricGrid
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)
            }
            .frame(height: 352)
        } else {
            heroCard(width: width)
            metricGrid.frame(height: 352)
        }
    }

    /// Grade 2×2 só em verde e grafite da paleta: entradas,
    /// orçamento e investimentos em verde; saídas em grafite
    /// (secondaryText, legível no claro e no escuro). Sem âmbar
    /// nos quatro cards — nem como sinal de atenção.
    private var metricGrid: some View {
        // Fileiras travadas: 168 + 16 + 168 = 352, exatamente a
        // altura do herói. Nenhum card muda de tamanho com o
        // conteúdo (zero layout shift) e as bordas alinham.
        VStack(spacing: DS.space4) {
            HStack(spacing: DS.space4) {
                MetricCard(label: "Entradas", icon: "arrow.up.right",
                           value: monthIncome, caption: "Total do mês",
                           hidden: hideValues,
                           iconColor: Theme.accentText,
                           progress: monthIncome + monthExpensesTotal > 0
                               ? monthIncome / (monthIncome + monthExpensesTotal)
                               : nil,
                           progressColor: Theme.vividGreen) {
                    navigate(.expenses)
                }
                MetricCard(label: "Saídas", icon: "arrow.down.right",
                           value: monthExpensesTotal, caption: "Total do mês",
                           hidden: hideValues,
                           iconColor: Theme.secondaryText,
                           progress: monthIncome + monthExpensesTotal > 0
                               ? monthExpensesTotal / (monthIncome + monthExpensesTotal)
                               : nil,
                           progressColor: Theme.secondaryText) {
                    navigate(.expenses)
                }
            }
            .frame(height: 168)
            HStack(spacing: DS.space4) {
                budgetMetricCard
                MetricCard(label: "Investimentos", icon: "arrow.up.right",
                           value: investedTotal, caption: "Saldo investido",
                           hidden: hideValues,
                           iconColor: Theme.accentText,
                           progress: investedTotal > 0 ? 1 : nil,
                           progressColor: Theme.vividGreen) {
                    navigate(.investments)
                }
            }
            .frame(height: 168)
        }
        .frame(height: 352)
    }

    // MARK: Orçamento no card menor da grade (único da tela)

    /// Mesmo desenho do MetricCard (rótulo, tile de ícone, valor
    /// grande, barra fina de 6), com o conteúdo do antigo card
    /// largo em forma compacta: meta como valor principal,
    /// percentual restante ao lado e utilizado/restante em linha
    /// própria reservada. Toque abre o editor da meta.
    private var budgetMetricCard: some View {
        Button {
            showingBudgetEditor = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: DS.space3) {
                    Text("Orçamento do mês")
                        .font(DS.secondary.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                    Spacer(minLength: DS.space2)
                    Image(systemName: "banknote.fill")
                        .font(DS.iconFontS)
                        .foregroundStyle(budgetAccentColor)
                        .frame(width: 36, height: 36)
                        .background(budgetAccentColor.opacity(
                            colorScheme == .dark
                                ? (budgetHovering ? 0.32 : 0.18)
                                : (budgetHovering ? 0.24 : 0.12)),
                            in: RoundedRectangle(cornerRadius: DS.radiusS,
                                                 style: .continuous))
                        .scaleEffect(budgetHovering && !reduceMotion ? 1.08 : 1)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: DS.space2) {
                    MoneyText(value: monthlyBudget, hidden: hideValues)
                        .font(Font.system(size: 28, weight: .heavy))
                        .tracking(-0.5)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    Text(budgetRemainingPercentText)
                        .font(DS.caption.weight(.semibold))
                        .foregroundStyle(budgetAccentColor)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                budgetDetail
                    .padding(.top, DS.space1)
                ThinProgressBar(fraction: budgetFraction,
                                color: budgetBarColor,
                                hidden: hideValues)
                    .padding(.top, DS.space2)
            }
            .padding(DS.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity,
                   alignment: .topLeading)
            .glassCard()
            .contentShape(RoundedRectangle(cornerRadius: DS.cardRadius,
                                           style: .continuous))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                       value: budgetHovering)
            .onHover { budgetHovering = $0 }
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(budgetAccessibilityLabel)
        .accessibilityHint(monthlyBudget > 0
                           ? "Toque para editar a meta"
                           : "Toque para definir a meta")
    }

    /// Utilizado e restante: uma linha na largura larga; na
    /// largura estreita, uma linha para cada valor, com o nome à
    /// esquerda e o valor à direita, sem redução de fonte.
    private var budgetDetail: some View {
        ViewThatFits(in: .horizontal) {
            Text("Utilizado \(money(monthExpensesTotal, hidden: hideValues)) · Restante \(budgetRemainingText)")
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .monospacedDigit()
                .lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                budgetDetailRow(label: "Utilizado", value: monthExpensesTotal)
                budgetDetailRow(label: "Restante",
                                value: monthlyBudget > 0 ? budgetRemaining : nil)
            }
        }
        // Duas linhas reservadas: valor e barra ficam no mesmo
        // nível na largura larga (1 linha) e na estreita (2),
        // sem estourar os 168 da fileira.
        .frame(height: 32, alignment: .bottomLeading)
    }

    private func budgetDetailRow(label: String, value: Double?) -> some View {
        HStack(spacing: DS.space2) {
            Text(label)
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Spacer(minLength: DS.space2)
            if let value {
                MoneyText(value: value, hidden: hideValues)
                    .font(DS.caption.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text("—")
                    .font(DS.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private var budgetRemainingText: String {
        monthlyBudget > 0 ? money(budgetRemaining, hidden: hideValues) : "—"
    }

    private var budgetOver: Bool {
        monthlyBudget > 0 && monthExpensesTotal > monthlyBudget
    }

    /// Percentual que falta da meta; acima da meta, o percentual
    /// do excesso. Oculto não revela proporção.
    private var budgetRemainingPercentText: String {
        if hideValues { return "••% restante" }
        guard monthlyBudget > 0 else { return "Meta não definida" }
        if budgetOver {
            let excess = (monthExpensesTotal - monthlyBudget) / monthlyBudget * 100
            return excess < 0.5
                ? "<1% acima da meta"
                : "\(Int(excess.rounded()))% acima da meta"
        }
        let remaining = budgetRemaining / monthlyBudget * 100
        if remaining > 0 && remaining < 0.5 { return "<1% restante" }
        return "\(Int(remaining.rounded()))% restante"
    }

    /// Verde no uso normal; grafite discreto acima da meta, sem
    /// âmbar e sem vermelho (vermelho vivo é só destrutivo).
    private var budgetAccentColor: Color {
        budgetOver && !hideValues ? Theme.secondaryText : Theme.accentText
    }
    private var budgetBarColor: Color {
        budgetOver && !hideValues ? Theme.secondaryText : Theme.vividGreen
    }

    private var budgetAccessibilityLabel: String {
        if hideValues {
            return monthlyBudget > 0
                ? "Orçamento do mês, valores ocultos. Meta definida"
                : "Orçamento do mês, valores ocultos. Meta não definida"
        }
        guard monthlyBudget > 0 else {
            return "Orçamento do mês, meta não definida. "
                + "Utilizado \(money(monthExpensesTotal, hidden: false))"
        }
        return "Orçamento do mês: meta \(money(monthlyBudget, hidden: false)), "
            + "utilizado \(money(monthExpensesTotal, hidden: false)), "
            + "restante \(money(budgetRemaining, hidden: false)). "
            + budgetRemainingPercentText
    }

    // MARK: Cabeçalho do mockup (breadcrumb, mês, ações)

    @ViewBuilder
    private func header(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: DS.space3) {
            HStack(alignment: .center, spacing: DS.space2) {
                Breadcrumb(current: "Visão geral")
                Spacer(minLength: DS.space2)
                if width >= 680 {
                    MonthSelector(monthOffset: $monthOffset,
                                  text: displayedDate.monthYearText)
                    hideValuesButton
                    themeToggleButton
                    newTransactionButton
                }
            }
            headerTexts(width: width)
            if width < 680 {
                // iPhone: cápsula do mês com ocultar valores e
                // tema ao lado; nova transação na linha seguinte.
                // Em largura mínima os dois círculos descem para a
                // linha da nova transação — nada estoura a tela.
                HStack(spacing: DS.space2) {
                    MonthSelector(monthOffset: $monthOffset,
                                  text: displayedDate.monthYearText)
                    Spacer(minLength: DS.space2)
                    if width >= 360 {
                        hideValuesButton
                        themeToggleButton
                    }
                }
                HStack(spacing: DS.space2) {
                    if width < 360 {
                        hideValuesButton
                        themeToggleButton
                    }
                    Spacer(minLength: 0)
                    newTransactionButton
                }
            }
        }
    }

    private func headerTexts(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Eyebrow(text: displayedDate.monthYearText)
            Text("Visão financeira").screenTitleStyle().lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(alignment: .center, spacing: DS.space3) {
                Text("Veja como estão suas finanças neste mês.")
                    .secondaryStyle()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: DS.space2)
                if width >= 680 {
                    HStack(spacing: DS.space2) {
                        Circle().fill(Theme.vividGreen)
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        Text("Dados atualizados agora")
                            .font(DS.secondary)
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Botões circulares do topo, lado a lado junto ao seletor de
    /// mês: ocultar valores e tema claro/escuro, mesmo formato
    /// (44, círculo, borda fina, hover verde). Ocultar valores tem
    /// um lugar só na tela — aqui, fora do card herói. Calendário
    /// e transferir vivem nos cards a que pertencem; o relatório
    /// vive no cabeçalho do card de despesas por categoria.
    private var hideValuesButton: some View {
        Button {
            hideValues.toggle()
        } label: {
            Image(systemName: hideValues ? "eye.slash.fill" : "eye.fill")
                .font(DS.iconFont)
                .foregroundStyle(Color.primary)
                .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                .background(Theme.surfaceFill, in: Circle())
                .overlay(Circle().strokeBorder(
                    hideHovering ? Theme.vividGreen.opacity(0.45)
                                 : Theme.surfaceStroke,
                    lineWidth: DS.hairline))
                .scaleEffect(hideHovering && !reduceMotion ? 1.05 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                           value: hideHovering)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .onHover { hideHovering = $0 }
        .accessibilityLabel(hideValues ? "Mostrar valores" : "Ocultar valores")
    }

    private var themeToggleButton: some View { ThemeToggleButton() }

    private var newTransactionButton: some View {
        Button {
            showingNewTransaction = true
        } label: {
            Label("Nova transação", systemImage: "plus")
                .font(DS.button)
                .foregroundStyle(Theme.graphite)
                .padding(.horizontal, DS.space4)
                .frame(minHeight: DS.buttonHeight)
                .background(Theme.vividGreen,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                               style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Nova transação")
    }

    // MARK: Herói do mockup (saldo do mês, frase, barra, árvore)

    private func heroCard(width: CGFloat) -> some View {
        // Proporção do mockup: card de 352 de altura no largo, texto
        // à esquerda com respiro de 32, árvore grande encostada na
        // direita e na base, ocupando a altura inteira do card,
        // com brilho verde atrás da copa e chão luminoso na base.
        let wide = width >= 680
        let cardHeight: CGFloat = wide ? 352 : 304
        return ZStack(alignment: .leading) {
            // Fundo: verde profundo à esquerda, grafite à direita,
            // brilho radial atrás da copa e vinheta na base.
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.016, green: 0.106, blue: 0.055),
                          location: 0),
                    .init(color: Theme.deepGreen.opacity(0.85), location: 0.42),
                    .init(color: Theme.graphite, location: 0.78),
                    .init(color: Theme.trueBlack, location: 1)
                ],
                startPoint: .leading, endPoint: .trailing)
            RadialGradient(
                colors: [Theme.vividGreen.opacity(0.34), Color.clear],
                center: UnitPoint(x: 0.80, y: 0.38),
                startRadius: 0, endRadius: cardHeight * 0.72)
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.38)],
                startPoint: .center, endPoint: .bottom)

            // Árvore realista em altura total, encostada na direita,
            // com a borda esquerda fundida no gradiente do card.
            heroTree(width: wide ? 560 : 380, height: cardHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: .trailing)

            heroTexts(wide: wide)
                .padding(.leading, DS.space8)
                .padding(.trailing, DS.space6)
                .frame(maxWidth: wide ? 340 : 252, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: DS.cardRadius,
                                    style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 20, y: 8)
    }

    private func heroTexts(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            HStack(spacing: DS.space2) {
                Circle().fill(Theme.vividGreen)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text("SALDO DO MÊS")
                    .font(DS.caption.weight(.bold))
                    .tracking(1.8)
            }
            .foregroundStyle(Color.white.opacity(0.80))
            MoneyText(value: netMonth, hidden: hideValues)
                .font(Font.system(size: wide ? 52 : 40, weight: .heavy))
                .tracking(-1)
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(height: wide ? 60 : 48, alignment: .leading)
            VStack(alignment: .leading, spacing: DS.space3) {
                Text(heroPhrase)
                    .font(DS.secondary)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .lineLimit(1)
                ThinProgressBar(
                    fraction: heroFraction,
                    color: !hideValues && netMonth < 0
                        ? Theme.dangerText : Theme.vividGreen,
                    hidden: hideValues, height: 6,
                    trackColor: Color.white.opacity(0.18))
                    .frame(maxWidth: wide ? 300 : 208)
                HStack(spacing: DS.space2) {
                    Text("Entradas:")
                        .foregroundStyle(Color.white.opacity(0.72))
                    MoneyText(value: monthIncome, hidden: hideValues)
                        .foregroundStyle(.white)
                    Text("•").foregroundStyle(Color.white.opacity(0.5))
                        .accessibilityHidden(true)
                    Text("Saídas:")
                        .foregroundStyle(Color.white.opacity(0.72))
                    MoneyText(value: monthExpensesTotal, hidden: hideValues)
                        .foregroundStyle(Theme.vividGreen)
                }
                .font(Font.system(size: 13, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(hideValues
                    ? "Entradas e saídas ocultas"
                    : "Entradas \(money(monthIncome, hidden: false)), saídas \(money(monthExpensesTotal, hidden: false))")
            }
        }
    }

    /// Frase de estado do herói. Oculto não revela o sinal.
    private var heroPhrase: String {
        if hideValues { return "Valores ocultos." }
        if netMonth > 0 { return "Saldo positivo neste mês." }
        if netMonth < 0 { return "Saldo negativo neste mês." }
        return "Saldo zerado neste mês."
    }

    /// Árvore do saldo: imagem realista conforme o sinal do saldo
    /// total (cheia no positivo, rala no zero, seca no negativo),
    /// altura total do card e borda esquerda fundida no gradiente.
    /// No modo privacidade usa sempre a cheia, borrada e escurecida,
    /// sem revelar o sinal.
    private func heroTree(width: CGFloat, height: CGFloat) -> some View {
        let asset = hideValues || totalBalance > 0 ? "TreeHealthy"
            : totalBalance < 0 ? "TreeDry" : "TreeSparse"
        return Image(asset)
            .resizable()
            .scaledToFill()
            .frame(width: width, height: height)
            .clipped()
            .blur(radius: hideValues ? 18 : 0)
            .overlay(hideValues ? Color.black.opacity(0.35) : Color.clear)
            .mask(
                LinearGradient(
                    stops: [.init(color: .clear, location: 0),
                            .init(color: .black, location: 0.38),
                            .init(color: .black, location: 1)],
                    startPoint: .leading, endPoint: .trailing))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6),
                       value: asset)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(hideValues
                ? "Árvore do saldo, valores ocultos"
                : "Árvore do saldo total \(money(totalBalance, hidden: false))")
    }

    // MARK: Despesas por categoria (anel 3D/plano na Visão geral)

    /// Relatório do mês realocado do antigo card largo de
    /// orçamento para este cabeçalho, um lugar só, ao lado da
    /// alternância 3D/plano. O tile decorativo do cabeçalho sai
    /// para o título manter a largura: o botão do relatório ocupa
    /// o mesmo formato de tile.
    private func donutCard(donutSize: CGFloat, legendMinWidth: CGFloat,
                           legendRowHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Despesas por categoria",
                       subtitle: displayedDate.monthYearText) {
                HStack(spacing: DS.space2) {
                    CardIconButton(icon: "doc.text",
                                   label: "Relatório do mês") {
                        showingReport = true
                    }
                    DonutModeToggle(is3D: $donut3D)
                }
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
                    .frame(width: 128, height: 128)
                    Text("Sem despesas neste mês")
                        .secondaryStyle()
                    Text("Lance uma despesa para ver as categorias aqui.")
                        .captionStyle()
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .combine)
            } else {
                // Legenda completa e legível: categoria, valor e
                // percentual em cada linha. Centro do anel só com
                // rótulo e valor (ou percentual da fatia em
                // destaque): sem a linha "em mês", que já está no
                // subtítulo do card e no rodapé, o texto central
                // ganha respiro também no modo 3D.
                BudgetDonutView(
                    slices: donutSlices,
                    total: monthExpensesTotal,
                    hidden: hideValues,
                    is3D: $donut3D,
                    donutSize: donutSize,
                    legendMinWidth: legendMinWidth,
                    legendRowHeight: legendRowHeight,
                    showLegendPercent: true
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
            CardHeader(title: "Contas", icon: "wallet.pass.fill",
                       subtitle: "Saldos por conta") {
                HStack(spacing: DS.space2) {
                    CardIconButton(icon: "arrow.left.arrow.right",
                                   label: "Transferir entre contas") {
                        showingTransfer = true
                    }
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
            }
            VStack(spacing: 0) {
                if accounts.isEmpty {
                    Text("Nenhuma conta cadastrada")
                        .secondaryStyle()
                        .frame(maxWidth: .infinity, minHeight: 52,
                               alignment: .leading)
                }
                // Três linhas de 52 sempre reservadas, vazias ou não.
                ForEach(0..<3, id: \.self) { index in
                    if index < accounts.count {
                        accountRow(accounts[index])
                    } else if index > 0 || !accounts.isEmpty {
                        Color.clear.frame(height: 52)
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
            CardHeader(title: "Contas a pagar", icon: "calendar.badge.clock",
                       subtitle: "Próximos vencimentos") {
                HStack(spacing: DS.space2) {
                    CardIconButton(icon: "calendar",
                                   label: "Abrir calendário do mês") {
                        showingCalendar = true
                    }
                    if unpaidBills.isEmpty {
                        StatusChip(text: "Em dia", icon: "checkmark")
                    } else {
                        StatusChip(text: unpaidBills.count == 1
                                   ? "1 pendente" : "\(unpaidBills.count) pendentes")
                    }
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
            .buttonStyle(PressScaleButtonStyle())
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
            .buttonStyle(PressScaleButtonStyle())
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
            CardHeader(title: "Transações recentes", icon: "list.bullet",
                       subtitle: "Últimos lançamentos") {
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

// MARK: - Editor da meta de orçamento

struct BudgetEditorView: View {
    @Binding var budget: Double
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Orçamento do mês",
                        subtitle: "Teto de gastos do mês",
                        eyebrow: "Orçamento", icon: "banknote.fill",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    VStack(alignment: .leading, spacing: DS.space2) {
                        Text("META MENSAL")
                            .font(DS.chip)
                            .tracking(0.8)
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true)
                        HStack(spacing: DS.space2) {
                            Text("R$")
                                .font(DS.value)
                                .foregroundStyle(Theme.secondaryText)
                                .accessibilityHidden(true)
                            TextField("0,00", text: $text)
                                .font(DS.valueLarge)
                                .monospacedDigit()
                                .textFieldStyle(.plain)
                                .focused($focused)
                                .submitLabel(.done)
                                .onSubmit { save() }
                                .accessibilityLabel("Meta mensal em reais")
                                #if os(iOS)
                                .keyboardType(.decimalPad)
                                #endif
                        }
                        .padding(.horizontal, DS.space4)
                        .frame(minHeight: DS.fieldHeight + DS.space4)
                        .background(Theme.surfaceFill,
                                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                         style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous)
                                .strokeBorder(focused ? Theme.vividGreen
                                              : Theme.surfaceStroke,
                                              lineWidth: focused ? DS.focusRing
                                              : DS.hairline)
                        )
                        .animation(.easeInOut(duration: 0.18), value: focused)
                        Text("Comparação mensal com esta meta. Vazio ou zero desativa.")
                            .captionStyle()
                            .lineSpacing(DS.captionLineSpacing)
                    }
                    .appCard()

                    // Espaço reservado: com ou sem meta definida, o
                    // popup tem a mesma altura de conteúdo.
                    Group {
                        if budget > 0 {
                            Button(role: .destructive) {
                                budget = 0
                                dismiss()
                            } label: {
                                Label("Remover meta", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                            }
                            .destructiveButton()
                            .accessibilityLabel("Remover meta de orçamento")
                        } else {
                            Color.clear
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(height: DS.buttonHeight)
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface(detents: [.medium, .large])
        .safeAreaInset(edge: .bottom) {
            SheetFooter(primaryTitle: "Salvar",
                        onCancel: { dismiss() },
                        onPrimary: { save() })
        }
        .onAppear {
            text = budget > 0
                ? budget.formatted(.number.precision(.fractionLength(2))
                    .locale(Locale(identifier: "pt_BR")))
                : ""
        }
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focused = true
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }

    private func save() {
        budget = parseAmount(text)
        dismiss()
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

/// Folha do calendário, aberta pelo ícone quadrado do card
/// Contas a pagar — o topo da Visão geral segue o mockup, sem
/// botão de calendário solto.
struct CalendarSheetView: View {
    @Environment(\.dismiss) private var dismiss
    let year: Int
    let month: Int
    let monthText: String

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Calendário",
                        subtitle: monthText,
                        eyebrow: "Vencimentos", icon: "calendar") { dismiss() }
            ScrollView {
                MonthCalendarView(year: year, month: month)
                    .padding(.horizontal, DS.space6)
                    .padding(.bottom, DS.space6)
                    .frame(maxWidth: DS.sheetContentWidth)
                    .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 600)
        #endif
    }
}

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
            HStack(spacing: DS.space2) {
                ForEach(Array(["D", "S", "T", "Q", "Q", "S", "S"].enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(DS.chip)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            let cells = Array(repeating: 0, count: firstWeekdayOffset) + Array(1...daysInMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.space2), count: 7), spacing: DS.space2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if day == 0 {
                        Color.clear.frame(height: 40)
                    } else {
                        dayCell(day)
                    }
                }
            }
            // Seis semanas reservadas: mês de 5 ou 6 fileiras tem
            // a mesma altura, e o detalhe abaixo não pula.
            .frame(height: 280, alignment: .top)
            Group {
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
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.top, DS.space1)
            }
            }
            .frame(maxWidth: .infinity, minHeight: 96,
                   alignment: .topLeading)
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
                    .foregroundStyle(isSelected ? Theme.graphite : Color.primary)
                Circle()
                    .fill(hasCommitment
                          ? (isSelected ? Theme.graphite : Theme.vividGreen)
                          : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(
                isSelected ? Theme.vividGreen :
                isToday ? Theme.accentText.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: DS.radiusS, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusS, style: .continuous)
                    .strokeBorder(isToday && !isSelected
                                  ? Theme.vividGreen : Color.clear,
                                  lineWidth: DS.focusRing)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Dia \(day)\(hasCommitment ? ", com compromissos" : "")")
    }
}
