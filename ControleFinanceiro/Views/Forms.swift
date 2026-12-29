import SwiftUI
import SwiftData

/// Novo lançamento (receita ou despesa).
struct TransactionFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var kind: TransactionKind = .despesa
    @State private var desc = ""
    @State private var amountText = ""
    @State private var category = "Mercado"
    @State private var date = Date()
    @State private var accountID: UUID?

    private var amount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $kind) {
                    Text("Despesa").tag(TransactionKind.despesa)
                    Text("Receita").tag(TransactionKind.receita)
                }
                .pickerStyle(.segmented)

                TextField("Descrição", text: $desc)
                TextField("Valor (R$)", text: $amountText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif

                if kind == .despesa {
                    Picker("Categoria", selection: $category) {
                        ForEach(expenseCategories, id: \.self) { Text($0).tag($0) }
                    }
                }

                Picker("Conta", selection: $accountID) {
                    Text("Sem conta").tag(UUID?.none)
                    ForEach(accounts) { account in
                        Text(account.name).tag(UUID?.some(account.id))
                    }
                }

                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Novo lançamento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        let t = FinanceTransaction(
                            kind: kind,
                            desc: desc.isEmpty ? (kind == .receita ? "Receita" : "Despesa") : desc,
                            amount: amount,
                            category: kind == .despesa ? category : "Receita",
                            date: date,
                            accountID: accountID ?? accounts.first(where: \.isMain)?.id ?? accounts.first?.id
                        )
                        context.insert(t)
                        dismiss()
                    }
                    .disabled(amount <= 0)
                }
            }
            .onAppear {
                if accountID == nil {
                    accountID = accounts.first(where: \.isMain)?.id ?? accounts.first?.id
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 460)
        #endif
    }
}

/// Transferência entre contas.
struct TransferFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var fromID: UUID?
    @State private var toID: UUID?
    @State private var amountText = ""

    private var amount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("De", selection: $fromID) {
                    Text("Selecione").tag(UUID?.none)
                    ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                Picker("Para", selection: $toID) {
                    Text("Selecione").tag(UUID?.none)
                    ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                TextField("Valor (R$)", text: $amountText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .navigationTitle("Transferir")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Transferir") {
                        guard let fromID, let toID, fromID != toID else { return }
                        context.insert(FinanceTransaction(
                            kind: .transferencia, desc: "Transferência",
                            amount: amount, category: "Transferência",
                            accountID: fromID, toAccountID: toID))
                        dismiss()
                    }
                    .disabled(amount <= 0 || fromID == nil || toID == nil || fromID == toID)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 340)
        #endif
    }
}

/// Relatório simples do mês.
struct MonthReportView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Query private var transactions: [FinanceTransaction]
    let year: Int
    let month: Int

    private var monthTransactions: [FinanceTransaction] {
        transactions.filter { Calc.isSameMonth($0.date, year: year, month: month) }
    }
    private var income: Double {
        monthTransactions.filter { $0.kind == .receita }.reduce(0) { $0 + $1.amount }
    }
    private var expenses: Double {
        monthTransactions.filter { $0.kind == .despesa }.reduce(0) { $0 + $1.amount }
    }
    private var byCategory: [(String, Double)] {
        Dictionary(grouping: monthTransactions.filter { $0.kind == .despesa }, by: \.category)
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Resumo") {
                    LabeledContent("Receitas", value: money(income, hidden: hideValues))
                    LabeledContent("Despesas", value: money(expenses, hidden: hideValues))
                    LabeledContent("Saldo do mês", value: money(income - expenses, hidden: hideValues))
                        .fontWeight(.semibold)
                }
                if !byCategory.isEmpty {
                    Section("Despesas por categoria") {
                        ForEach(byCategory, id: \.0) { category, total in
                            LabeledContent {
                                Text(money(total, hidden: hideValues))
                            } label: {
                                Label(category, systemImage: Theme.categoryIcon(category))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Relatório do mês")
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 480)
        #endif
    }
}
