import SwiftUI
import SwiftData
import Charts

struct ExpensesView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \FinanceTransaction.date, order: .reverse) private var transactions: [FinanceTransaction]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @State private var monthOffset = 0

    private var displayedDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var year: Int { Calendar.current.component(.year, from: displayedDate) }
    private var month: Int { Calendar.current.component(.month, from: displayedDate) }
    private var monthExpenses: [FinanceTransaction] {
        Calc.expenses(transactions: transactions, year: year, month: month)
    }
    private var total: Double { monthExpenses.reduce(0) { $0 + $1.amount } }
    private var byCategory: [(category: String, total: Double)] {
        Dictionary(grouping: monthExpenses, by: \.category)
            .map { (category: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Despesas").font(.title2.weight(.bold))
                        Text("Para onde foi seu dinheiro neste mês")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 10) {
                        Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                        Text(displayedDate.monthYearText).font(.subheadline.weight(.medium))
                        Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                    }
                    .secondaryButton()
                }

                if monthExpenses.isEmpty {
                    EmptyStateView(icon: "chart.pie",
                                   title: "Sem despesas neste mês",
                                   message: "Use o botão + para lançar uma despesa e ver o gráfico por categoria.")
                } else {
                    chartCard
                    Text("Lançamentos recentes").font(.headline)
                    ForEach(monthExpenses) { transaction in
                        expenseRow(transaction)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Despesas")
        .toolbar { AppToolbar() }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total do mês").font(.subheadline).foregroundStyle(.secondary)
                    Text(money(total, hidden: hideValues))
                        .font(.title.weight(.bold))
                }
                Spacer()
            }
            HStack(alignment: .center, spacing: 20) {
                Chart(byCategory, id: \.category) { item in
                    SectorMark(
                        angle: .value("Valor", item.total),
                        innerRadius: .ratio(0.62),
                        angularInset: 1.5
                    )
                    .foregroundStyle(Theme.categoryColor(item.category))
                    .cornerRadius(4)
                }
                .frame(width: 160, height: 160)
                .chartLegend(.hidden)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(byCategory, id: \.category) { item in
                        HStack(spacing: 8) {
                            Circle().fill(Theme.categoryColor(item.category))
                                .frame(width: 10, height: 10)
                            Text(item.category)
                            Spacer()
                            Text(total > 0
                                 ? "\(Int((item.total / total * 100).rounded()))%"
                                 : "0%")
                                .foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private func expenseRow(_ transaction: FinanceTransaction) -> some View {
        let accountName = accounts.first(where: { $0.id == transaction.accountID })?.name
        return HStack(spacing: 12) {
            Image(systemName: Theme.categoryIcon(transaction.category))
                .foregroundStyle(Theme.categoryColor(transaction.category))
                .frame(width: 40, height: 40)
                .background(Theme.categoryColor(transaction.category).opacity(0.14),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.desc).fontWeight(.medium)
                Text([transaction.category, accountName, transaction.date.shortText]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("- \(money(transaction.amount, hidden: hideValues))")
                .fontWeight(.semibold)
                .foregroundStyle(.red)
            Menu {
                Button("Excluir", systemImage: "trash", role: .destructive) {
                    context.delete(transaction)
                }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .padding(14)
        .glassCard()
    }
}
