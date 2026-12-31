import SwiftUI
import SwiftData

/// Seções da tela unificada de Extrato: lançamentos do mês e
/// contas fixas no mesmo lugar, com seletor segmentado no topo
/// (pedido do Junior: um item só na barra lateral e no iPhone).
enum ExpensesSection: String, CaseIterable, Identifiable {
    case extrato = "Extrato"
    case fixas = "Fixas"
    var id: String { rawValue }
}

/// Tela unificada Extrato + Fixas. A seção ativa vem por binding
/// da ContentView: a Visão geral abre direto na seção Fixas pelo
/// destino antigo `.fixed`, sem item próprio na navegação.
/// Extrato: total e donut em card de destaque, legenda por
/// categoria (valor e percentual alinhados), lançamentos recentes
/// agrupados num card só com hairlines inset. A ação primária
/// do cabeçalho muda com a seção: nova transação no Extrato,
/// nova conta fixa nas Fixas.
struct ExpensesView: View {
    @Binding var section: ExpensesSection
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("expensesDonut3D") private var donut3D = true
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(sort: \FinanceTransaction.date, order: .reverse) private var transactions: [FinanceTransaction]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var purchases: [CardPurchase]
    @State private var monthOffset = 0
    @State private var editing: FinanceTransaction?
    @State private var showingNew = false
    @State private var showingNewFixedBill = false

    private var displayedDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var year: Int { Calendar.current.component(.year, from: displayedDate) }
    private var month: Int { Calendar.current.component(.month, from: displayedDate) }
    private var monthExpenses: [FinanceTransaction] {
        Calc.expenses(transactions: transactions, year: year, month: month)
            .filter { Calc.isLinked($0, accounts: accounts) }
    }
    /// Extrato do mês: receitas, despesas e transferências — toda
    /// transação aparece aqui e pode ser editada/excluída, inclusive
    /// lançamento de conta já excluída (fora dos totais).
    private var monthTransactions: [FinanceTransaction] {
        transactions.filter { Calc.isSameMonth($0.date, year: year, month: month) }
    }
    private var total: Double { monthExpenses.reduce(0) { $0 + $1.amount } }
    private var byCategory: [(category: String, total: Double)] {
        Dictionary(grouping: monthExpenses, by: \.category)
            .map { (category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        ScreenScaffold {
            ScreenHeader(title: section == .extrato ? "Extrato" : "Contas fixas",
                         eyebrow: section == .extrato ? "Mês" : "Vencimentos",
                         subtitle: section == .extrato
                             ? "Entradas e saídas do mês."
                             : "Contas de todo mês e pendências.") {
                if section == .extrato {
                    Button { showingNew = true } label: {
                        Label("Nova transação", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Nova transação")
                } else {
                    Button { showingNewFixedBill = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar conta fixa")
                }
            }

            AppSegmentedControl(
                selection: $section,
                options: ExpensesSection.allCases.map { ($0, $0.rawValue) })
            .accessibilityLabel("Extrato ou contas fixas")

            // Uma seção por vez, sem sobreposição: cada uma
            // mantém suas ações, folhas e listas próprias.
            if section == .extrato {
                statementContent
                    .transition(.opacity)
            } else {
                FixedBillsView(embedded: true,
                               showingNew: $showingNewFixedBill)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: section)
        .sheet(isPresented: $showingNew) { TransactionFormView() }
        .sheet(item: $editing) { transaction in
            TransactionFormView(editing: transaction)
        }
    }

    // MARK: - Seção Extrato

    private var statementContent: some View {
        VStack(alignment: .leading, spacing: DS.screenSpacing) {
            MonthSelector(monthOffset: $monthOffset, text: displayedDate.monthYearText)

            if monthTransactions.isEmpty {
                EmptyStateView(icon: "chart.pie",
                               title: "Sem lançamentos neste mês",
                               message: "Use Nova transação para lançar uma despesa ou receita.")
            } else {
                // Card do gráfico sempre presente (anel vazio sem
                // despesas): trocar de mês não remove o bloco nem
                // desloca o extrato para cima.
                chartCard

                CardHeader(title: "Extrato do mês", icon: "list.bullet") {
                    Text(monthTransactions.count == 1
                         ? "1 lançamento"
                         : "\(monthTransactions.count) lançamentos")
                        .captionStyle()
                }
                groupedList
            }
        }
    }

    // MARK: - Donut e legenda

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            HStack(alignment: .top, spacing: DS.space4) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("TOTAL DO MÊS")
                        .font(DS.chip)
                        .tracking(0.8)
                        .foregroundStyle(Theme.secondaryText)
                    Text(money(total, hidden: hideValues))
                        .valueStyle(large: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: DS.space2)
                DonutModeToggle(is3D: $donut3D)
            }

            // Tamanho fixo por formato: iPhone empilhado, largo
            // lado a lado. Nunca muda ao interagir/trocar de mês.
            BudgetDonutView(
                slices: byCategory.map {
                    DonutSlice(id: $0.category, label: $0.category,
                               value: $0.total,
                               color: Theme.categoryColor($0.category))
                },
                total: total,
                hidden: hideValues,
                is3D: $donut3D,
                donutSize: sizeClass == .compact ? 152 : 192,
                legendMinWidth: 220,
                legendRowHeight: 36
            )
            .padding(.vertical, DS.space2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    // MARK: - Lançamentos agrupados

    private var groupedList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(monthTransactions.enumerated()), id: \.element.id) { index, transaction in
                expenseRow(transaction)
                if index < monthTransactions.count - 1 {
                    hairline
                        .padding(.leading, DS.iconTileSize + DS.space3)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func expenseRow(_ transaction: FinanceTransaction) -> some View {
        let isSubscription = purchases.contains {
            $0.id == transaction.sourceID && $0.isSubscriptionCharge
        }
        let accountName = accounts.first(where: { $0.id == transaction.accountID })?.name
            ?? (isSubscription ? "Assinatura no cartão"
                : transaction.accountID == nil ? "Sem conta" : "Conta excluída")
        let icon = transaction.kind == .receita ? "arrow.down.circle.fill"
            : transaction.kind == .transferencia ? "arrow.left.arrow.right.circle.fill"
            : Theme.categoryIcon(transaction.category)
        let color = transaction.kind == .receita ? Theme.accentText
            : transaction.kind == .transferencia ? Theme.secondaryText
            : Theme.categoryColor(transaction.category)
        return HStack(spacing: DS.space3) {
            Image(systemName: icon)
                .font(DS.iconFont)
                .foregroundStyle(color)
                .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                .background(color.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(transaction.desc)
                    .itemTitleStyle()
                    .lineLimit(1)
                Text([transaction.category, accountName, transaction.date.shortText]
                    .compactMap { $0 }.joined(separator: " · "))
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            Text(transaction.kind == .receita
                 ? "+ \(money(transaction.amount, hidden: hideValues))"
                 : transaction.kind == .despesa
                 ? "- \(money(transaction.amount, hidden: hideValues))"
                 : money(transaction.amount, hidden: hideValues))
                .font(DS.secondary.weight(.bold))
                .foregroundStyle(transaction.kind == .receita
                                 ? Theme.accentText : Color.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
            Button { editing = transaction } label: {
                Image(systemName: "pencil").iconActionStyle()
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(Theme.secondaryText)
            .accessibilityLabel("Editar lançamento \(transaction.desc)")
            Button { context.delete(transaction) } label: {
                Image(systemName: "trash").iconActionStyle()
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(Theme.dangerText)
            .accessibilityLabel("Excluir lançamento \(transaction.desc)")
        }
        .padding(.vertical, DS.space3)
        .frame(minHeight: 68)
        .contentShape(Rectangle())
        .onTapGesture { editing = transaction }
        .accessibilityElement(children: .contain)
    }

    private var hairline: some View {
        Rectangle()
            .fill(Theme.surfaceStroke)
            .frame(height: DS.hairline)
            .accessibilityHidden(true)
    }
}
