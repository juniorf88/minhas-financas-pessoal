import SwiftUI
import SwiftData

struct LoansView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \Loan.dueDay) private var loans: [Loan]
    @State private var showingNew = false
    @State private var editing: Loan?

    private var activeLoans: [Loan] { loans.filter { !$0.isFinished } }
    private var totalDebt: Double { loans.reduce(0) { $0 + $1.remainingBalance } }
    private var monthlyTotal: Double {
        activeLoans.reduce(0) { $0 + $1.installmentAmount }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: "Empréstimos", subtitle: "Parcelas e quitação") {
                    Button { showingNew = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar empréstimo")
                }

                if loans.isEmpty {
                    EmptyStateView(icon: "doc.text",
                                   title: "Nenhuma dívida",
                                   message: "Consignados, financiamentos e empréstimos pessoais.")
                } else {
                    summaryCard
                    ForEach(loans) { loan in
                        loanCard(loan)
                    }
                }
            }
            .padding(DS.screenPadding)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Dívidas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { LoanFormView(loan: nil) }
        .sheet(item: $editing) { loan in LoanFormView(loan: loan) }
    }

    private var summaryCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Total devido").captionStyle()
                Text(money(totalDebt, hidden: hideValues)).valueStyle()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Parcelas por mês").captionStyle()
                Text(money(monthlyTotal, hidden: hideValues)).valueStyle()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Ativos").captionStyle()
                Text("\(activeLoans.count)").valueStyle()
            }
            Spacer()
        }
        .appCard()
    }

    private func loanCard(_ loan: Loan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(loan.name).itemTitleStyle()
                StatusChip(text: loan.type.rawValue)
                Spacer()
                HStack(spacing: 0) {
                    Button { editing = loan } label: {
                        Image(systemName: "pencil").iconActionStyle()
                    }
                    .accessibilityLabel("Editar empréstimo \(loan.name)")
                    Button { context.delete(loan) } label: {
                        Image(systemName: "trash").iconActionStyle()
                    }
                    .foregroundStyle(Theme.dangerText)
                    .accessibilityLabel("Excluir empréstimo \(loan.name)")
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saldo devedor").captionStyle()
                    Text(money(loan.remainingBalance, hidden: hideValues))
                        .valueStyle()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(loan.paidInstallments) de \(loan.totalInstallments) parcelas")
                        .font(.subheadline)
                    Text("\(money(loan.installmentAmount, hidden: hideValues))/mês · vence dia \(loan.dueDay)")
                        .captionStyle()
                }
            }

            ProgressView(value: loan.paidPercent, total: 100)
                .tint(Theme.accentText)
            HStack {
                Text("\(Int(loan.paidPercent.rounded()))% quitado")
                    .captionStyle()
                Spacer()
                if loan.isFinished {
                    StatusChip(text: "Quitado", icon: "checkmark.seal.fill")
                } else if let payoff = loan.payoffDate {
                    Text("Quitação: \(payoff.monthYearText)")
                        .captionStyle()
                }
            }

            if !loan.isFinished {
                GlassGroup(spacing: 12) {
                    HStack(spacing: 12) {
                        Button {
                            loan.paidInstallments = min(loan.paidInstallments + 1,
                                                         loan.totalInstallments)
                        } label: {
                            Label("Registrar parcela", systemImage: "checkmark.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .primaryButton()
                        Button {
                            loan.paidInstallments = max(loan.paidInstallments - 1, 0)
                        } label: {
                            Label("Desfazer", systemImage: "arrow.uturn.backward")
                        }
                        .secondaryButton()
                        .disabled(loan.paidInstallments == 0)
                    }
                }
            }
        }
        .appCard()
    }
}

struct LoanFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let loan: Loan?

    @State private var name = ""
    @State private var type: LoanType = .consignado
    @State private var totalText = ""
    @State private var installmentText = ""
    @State private var totalInstallments = 12
    @State private var paidInstallments = 0
    @State private var dueDay = 10
    @State private var dueDayValid = true
    @State private var rateText = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome (ex.: Consignado Itaú)", text: $name)
                Picker("Tipo", selection: $type) {
                    ForEach(LoanType.allCases) { Text($0.rawValue).tag($0) }
                }
                TextField("Valor contratado (R$)", text: $totalText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                TextField("Valor da parcela (R$)", text: $installmentText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Stepper("Total: \(totalInstallments)",
                        value: $totalInstallments, in: 1...120)
                Stepper("Parcelas pagas: \(paidInstallments)",
                        value: $paidInstallments, in: 0...120)
                DayField(label: "Vencimento", day: $dueDay, isValid: $dueDayValid)
                TextField("Juros ao mês % (opcional)", text: $rateText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .navigationTitle(loan == nil ? "Adicionar empréstimo" : "Editar empréstimo")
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
                if let loan {
                    name = loan.name
                    type = loan.type
                    totalText = format(loan.totalAmount)
                    installmentText = format(loan.installmentAmount)
                    totalInstallments = loan.totalInstallments
                    paidInstallments = loan.paidInstallments
                    dueDay = loan.dueDay
                    rateText = loan.monthlyRatePercent.map(format) ?? ""
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 520)
        #endif
    }

    private func format(_ value: Double) -> String {
        String(value).replacingOccurrences(of: ".", with: ",")
    }
    private func parse(_ text: String) -> Double {
        Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private func save() {
        let paid = min(paidInstallments, totalInstallments)
        let rate = rateText.isEmpty ? nil : parse(rateText)
        if let loan {
            loan.name = name
            loan.typeRaw = type.rawValue
            loan.totalAmount = parse(totalText)
            loan.installmentAmount = parse(installmentText)
            loan.totalInstallments = totalInstallments
            loan.paidInstallments = paid
            loan.dueDay = dueDay
            loan.monthlyRatePercent = rate
        } else {
            context.insert(Loan(name: name, type: type,
                                totalAmount: parse(totalText),
                                installmentAmount: parse(installmentText),
                                totalInstallments: totalInstallments,
                                paidInstallments: paid,
                                dueDay: dueDay,
                                monthlyRatePercent: rate))
        }
        dismiss()
    }
}
