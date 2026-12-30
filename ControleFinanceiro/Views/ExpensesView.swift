import SwiftUI
import SwiftData

/// Despesas do mês: total e donut em card de destaque, legenda por
/// categoria (valor e percentual alinhados), lançamentos recentes
/// agrupados num card só com hairlines inset.
struct ExpensesView: View {
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("expensesDonut3D") private var donut3D = true
    @Environment(\.modelContext) private var context
    @Query(sort: \FinanceTransaction.date, order: .reverse) private var transactions: [FinanceTransaction]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var purchases: [CardPurchase]
    @State private var monthOffset = 0
    @State private var editing: FinanceTransaction?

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
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space4) {
                ScreenHeader(title: "Despesas") {
                    MonthSelector(monthOffset: $monthOffset, text: displayedDate.monthYearText)
                }

                if monthTransactions.isEmpty {
                    EmptyStateView(icon: "chart.pie",
                                   title: "Sem lançamentos neste mês",
                                   message: "Toque em + para lançar uma despesa ou receita.")
                } else {
                    if !monthExpenses.isEmpty {
                        chartCard
                    }

                    CardHeader(title: "Extrato do mês", icon: "list.bullet") {
                        Text(monthTransactions.count == 1
                             ? "1 lançamento"
                             : "\(monthTransactions.count) lançamentos")
                            .captionStyle()
                    }
                    groupedList
                }
            }
            .padding(DS.space4)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Despesas")
        .toolbar { AppToolbar() }
        .sheet(item: $editing) { transaction in
            TransactionFormView(editing: transaction)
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

            BudgetDonutView(
                slices: byCategory.map {
                    DonutSlice(id: $0.category, label: $0.category,
                               value: $0.total,
                               color: Theme.categoryColor($0.category))
                },
                total: total,
                hidden: hideValues,
                is3D: $donut3D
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
            Button { editing = transaction } label: {
                Image(systemName: "pencil").iconActionStyle()
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityLabel("Editar lançamento \(transaction.desc)")
            Button { context.delete(transaction) } label: {
                Image(systemName: "trash").iconActionStyle()
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.dangerText)
            .accessibilityLabel("Excluir lançamento \(transaction.desc)")
        }
        .padding(.vertical, DS.space3)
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
