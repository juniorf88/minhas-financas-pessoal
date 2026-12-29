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
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Empréstimos").font(.title2.weight(.bold))
                        Text("Saldo devedor, parcelas e previsão de quitação")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { showingNew = true } label: {
                        Label("Novo empréstimo", systemImage: "plus")
                    }
                    .primaryButton()
                }

                if loans.isEmpty {
                    EmptyStateView(icon: "doc.text",
                                   title: "Nenhum empréstimo cadastrado",
                                   message: "Cadastre consignados, financiamentos ou empréstimos pessoais para acompanhar o saldo devedor.")
                } else {
                    summaryCard
                    ForEach(loans) { loan in
                        loanCard(loan)
                    }
                }
            }
            .padding()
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
                Text("Total em dívidas").font(.caption).foregroundStyle(.secondary)
                Text(money(totalDebt, hidden: hideValues)).font(.title3.weight(.bold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Parcelas por mês").font(.caption).foregroundStyle(.secondary)
                Text(money(monthlyTotal, hidden: hideValues)).font(.title3.weight(.bold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Ativos").font(.caption).foregroundStyle(.secondary)
                Text("\(activeLoans.count)").font(.title3.weight(.bold))
            }
            Spacer()
        }
        .padding(18)
        .glassCard()
    }

    private func loanCard(_ loan: Loan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(loan.name).font(.headline)
                Text(loan.type.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Theme.vividGreen.opacity(0.16), in: Capsule())
                Spacer()
                Menu {
                    Button("Editar", systemImage: "pencil") { editing = loan }
                    Button("Excluir", systemImage: "trash", role: .destructive) {
                        context.delete(loan)
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saldo devedor").font(.caption).foregroundStyle(.secondary)
                    Text(money(loan.remainingBalance, hidden: hideValues))
                        .font(.title3.weight(.bold))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(loan.paidInstallments) de \(loan.totalInstallments) parcelas")
                        .font(.subheadline)
                    Text("\(money(loan.installmentAmount, hidden: hideValues))/mês · vence dia \(loan.dueDay)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            ProgressView(value: loan.paidPercent, total: 100)
                .tint(Theme.vividGreen)
            HStack {
                Text("\(Int(loan.paidPercent.rounded()))% quitado")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if loan.isFinished {
                    Label("Quitado", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.deepGreen)
                } else if let payoff = loan.payoffDate {
                    Text("Quitação prevista: \(payoff.monthYearText)")
                        .font(.caption).foregroundStyle(.secondary)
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
        .padding(16)
        .glassCard()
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
    @State private var rateText = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome (ex.: Consignado Itaú)", text: $name)
                Picker("Tipo", selection: $type) {
                    ForEach(LoanType.allCases) { Text($0.rawValue).tag($0) }
                }
                TextField("Valor total contratado (R$)", text: $totalText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                TextField("Valor da parcela (R$)", text: $installmentText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Stepper("Total de parcelas: \(totalInstallments)",
                        value: $totalInstallments, in: 1...120)
                Stepper("Parcelas já pagas: \(paidInstallments)",
                        value: $paidInstallments, in: 0...120)
                Stepper("Vence dia \(dueDay)", value: $dueDay, in: 1...31)
                TextField("Taxa de juros ao mês % (opcional)", text: $rateText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .navigationTitle(loan == nil ? "Novo empréstimo" : "Editar empréstimo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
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
