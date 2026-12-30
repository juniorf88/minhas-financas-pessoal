import SwiftUI
import SwiftData

enum FixedFilter: String, CaseIterable, Identifiable {
    case todas = "Todas"
    case aVencer = "A vencer"
    case pagas = "Pagas"
    var id: String { rawValue }
}

struct FixedBillsView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \FixedBill.dueDay) private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]

    @State private var filter: FixedFilter = .todas
    @State private var showingNew = false
    @State private var editing: FixedBill?

    private var year: Int { Calendar.current.component(.year, from: Date()) }
    private var month: Int { Calendar.current.component(.month, from: Date()) }
    private var today: Int { Calendar.current.component(.day, from: Date()) }

    private func isPaid(_ bill: FixedBill) -> Bool {
        Calc.isFixedPaid(bill, payments: payments, year: year, month: month)
    }
    private var totalMonth: Double { bills.reduce(0) { $0 + $1.amount } }
    private var paidTotal: Double {
        bills.filter(isPaid).reduce(0) { $0 + $1.amount }
    }
    private var filtered: [FixedBill] {
        switch filter {
        case .todas: return bills
        case .aVencer: return bills.filter { !isPaid($0) }
        case .pagas: return bills.filter(isPaid)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: "Contas fixas", subtitle: "Compromissos mensais") {
                    Button { showingNew = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar conta fixa")
                }

                summaryCard

                Picker("Filtro", selection: $filter) {
                    ForEach(FixedFilter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if bills.isEmpty {
                    EmptyStateView(icon: "calendar.badge.clock",
                                   title: "Nenhuma conta fixa",
                                   message: "Aluguel, internet, assinaturas e outros compromissos mensais.")
                } else if filtered.isEmpty {
                    EmptyStateView(icon: "checkmark.circle",
                                   title: "Nada por aqui",
                                   message: "Nenhuma conta neste filtro para o mês atual.")
                } else {
                    ForEach(filtered) { bill in
                        billRow(bill)
                    }
                }
            }
            .padding(DS.screenPadding)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Fixas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { FixedBillFormView(bill: nil) }
        .sheet(item: $editing) { bill in FixedBillFormView(bill: bill) }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                summaryItem("Total do mês", totalMonth, color: .primary)
                summaryItem("Já pago", paidTotal, color: Theme.accentText)
                summaryItem("Falta pagar", totalMonth - paidTotal, color: Theme.dangerText)
            }
            ProgressView(value: totalMonth > 0 ? paidTotal / totalMonth : 0)
                .tint(Theme.accentText)
            Text(totalMonth > 0
                 ? "\(Int((paidTotal / totalMonth * 100).rounded()))% pago"
                 : "0% pago")
                .captionStyle()
        }
        .appCard()
    }

    private func summaryItem(_ title: String, _ value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).captionStyle()
            Text(money(value, hidden: hideValues))
                .valueStyle().foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusBadge(_ bill: FixedBill) -> (String, Color) {
        if isPaid(bill) { return ("✓ Pago", Theme.accentText) }
        if bill.dueDay == today { return ("Vence hoje", Theme.dangerText) }
        if bill.dueDay < today { return ("Atrasada · dia \(bill.dueDay)", Theme.dangerText) }
        return ("A vencer · dia \(bill.dueDay)", Theme.warningText)
    }

    private func billRow(_ bill: FixedBill) -> some View {
        let badge = statusBadge(bill)
        let accountName = accounts.first(where: { $0.id == bill.accountID })?.name
        return HStack(spacing: 12) {
            Button {
                togglePaid(bill)
            } label: {
                Image(systemName: isPaid(bill) ? "checkmark.circle.fill" : "circle")
                     .font(.system(size: 24, weight: .semibold))
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .foregroundStyle(isPaid(bill) ? Theme.accentText : Theme.secondaryText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPaid(bill) ? "Desmarcar pagamento" : "Marcar como pago")

            Image(systemName: Theme.categoryIcon(bill.category))
                .foregroundStyle(Theme.categoryColor(bill.category))
                .frame(width: 40, height: 40)
                .background(Theme.categoryColor(bill.category).opacity(0.14),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(bill.name).itemTitleStyle()
                Text([bill.category, accountName].compactMap { $0 }.joined(separator: " · "))
                    .captionStyle()
                StatusChip(text: badge.0, color: badge.1)
            }
            Spacer()
            Text(money(bill.amount, hidden: hideValues)).itemTitleStyle().monospacedDigit()
            HStack(spacing: 0) {
                Button { editing = bill } label: {
                    Image(systemName: "pencil").iconActionStyle()
                }
                .accessibilityLabel("Editar conta fixa \(bill.name)")
                Button { context.delete(bill) } label: {
                    Image(systemName: "trash").iconActionStyle()
                }
                .foregroundStyle(Theme.dangerText)
                .accessibilityLabel("Excluir conta fixa \(bill.name)")
            }
        }
        .appCard()
    }

    private func togglePaid(_ bill: FixedBill) {
        if let payment = payments.first(where: {
            $0.billID == bill.id && $0.year == year && $0.month == month
        }) {
            // Desfaz: remove pagamento e o lançamento gerado
            for t in transactions where t.sourceID == payment.id {
                context.delete(t)
            }
            context.delete(payment)
        } else {
            let payment = FixedPayment(billID: bill.id, year: year, month: month)
            context.insert(payment)
            context.insert(FinanceTransaction(
                kind: .despesa, desc: bill.name, amount: bill.amount,
                category: bill.category, accountID: bill.accountID,
                sourceID: payment.id))
        }
    }
}

struct FixedBillFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    let bill: FixedBill?

    @State private var name = ""
    @State private var category = "Moradia"
    @State private var amountText = ""
    @State private var dueDay = 10
    @State private var dueDayValid = true
    @State private var accountID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome (ex.: Aluguel, Internet)", text: $name)
                Picker("Categoria", selection: $category) {
                    ForEach(expenseCategories, id: \.self) { Text($0).tag($0) }
                }
                TextField("Valor mensal (R$)", text: $amountText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                DayField(label: "Vencimento", day: $dueDay, isValid: $dueDayValid)
                Picker("Conta", selection: $accountID) {
                    Text("Sem conta").tag(UUID?.none)
                    ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                }
            }
            .navigationTitle(bill == nil ? "Adicionar conta fixa" : "Editar conta fixa")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || !dueDayValid)
                }
            }
            .onAppear {
                if let bill {
                    name = bill.name
                    category = bill.category
                    amountText = String(bill.amount).replacingOccurrences(of: ".", with: ",")
                    dueDay = bill.dueDay
                    accountID = bill.accountID
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    private func save() {
        let amount = Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
        if let bill {
            bill.name = name
            bill.category = category
            bill.amount = amount
            bill.dueDay = dueDay
            bill.accountID = accountID
        } else {
            context.insert(FixedBill(name: name, category: category, amount: amount,
                                     dueDay: dueDay, accountID: accountID))
        }
        dismiss()
    }
}
