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
    /// Dia do próximo vencimento entre os empréstimos ativos:
    /// o menor dia de vencimento de hoje em diante, ou o menor do mês.
    private var nextDueDay: Int? {
        let days = activeLoans.map(\.dueDay)
        guard !days.isEmpty else { return nil }
        let today = Calendar.current.component(.day, from: Date())
        return days.filter { $0 >= today }.min() ?? days.min()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space6) {
                ScreenHeader(title: "Empréstimos") {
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
            .padding(.horizontal, DS.space4)
            .padding(.vertical, DS.space6)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Dívidas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { LoanFormView(loan: nil) }
        .sheet(item: $editing) { loan in LoanFormView(loan: loan) }
    }

    // MARK: - Resumo

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            VStack(alignment: .leading, spacing: DS.space2) {
                Text("TOTAL DEVIDO")
                    .font(DS.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Text(money(totalDebt, hidden: hideValues))
                    .valueStyle(large: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Hairline()
            HStack(alignment: .top, spacing: DS.space4) {
                MetricColumn(label: "Parcelas por mês",
                             value: money(monthlyTotal, hidden: hideValues))
                MetricColumn(label: "Próximo vencimento",
                             value: nextDueDay.map { "Dia \($0)" } ?? "—")
                MetricColumn(label: "Ativos",
                             value: "\(activeLoans.count)")
            }
        }
        .appCard()
        .elevation(.floating)
    }

    // MARK: - Cartão de empréstimo

    private func loanCard(_ loan: Loan) -> some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            HStack(alignment: .top, spacing: DS.space3) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(loan.name)
                        .font(DS.cardTitleStrong)
                        .lineLimit(1)
                    Text("\(loan.type.rawValue) · vence dia \(loan.dueDay)")
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: DS.space2)
                if loan.isFinished {
                    StatusChip(text: "Quitado", icon: "checkmark.seal.fill")
                }
                HStack(spacing: 0) {
                    Button { editing = loan } label: {
                        Image(systemName: "pencil")
                            .font(DS.iconFont)
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Editar empréstimo \(loan.name)")
                    Button { context.delete(loan) } label: {
                        Image(systemName: "trash")
                            .font(DS.iconFont)
                            .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.dangerText)
                    .accessibilityLabel("Excluir empréstimo \(loan.name)")
                }
            }

            VStack(alignment: .leading, spacing: DS.space2) {
                Text("SALDO DEVEDOR")
                    .font(DS.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Text(money(loan.remainingBalance, hidden: hideValues))
                    .valueStyle(large: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            VStack(alignment: .leading, spacing: DS.space2) {
                progressBar(percent: loan.paidPercent)
                HStack(spacing: DS.space3) {
                    Text("\(Int(loan.paidPercent.rounded()))% quitado")
                        .font(DS.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accentText)
                    Spacer(minLength: DS.space2)
                    Text("\(loan.paidInstallments) de \(loan.totalInstallments) parcelas")
                        .captionStyle()
                        .monospacedDigit()
                }
            }

            Hairline()

            HStack(alignment: .top, spacing: DS.space4) {
                MetricColumn(label: "Parcela",
                             value: "\(money(loan.installmentAmount, hidden: hideValues))/mês")
                MetricColumn(label: "Restam",
                             value: loan.remainingInstallments == 1
                                 ? "1 parcela"
                                 : "\(loan.remainingInstallments) parcelas")
                MetricColumn(label: "Quitação",
                             value: loan.payoffDate?.monthYearText ?? "—")
            }

            if !loan.isFinished {
                HStack(spacing: DS.space3) {
                    Button {
                        loan.paidInstallments = min(loan.paidInstallments + 1,
                                                     loan.totalInstallments)
                    } label: {
                        Label("Registrar parcela", systemImage: "checkmark.circle")
                            .frame(maxWidth: .infinity, minHeight: DS.space12)
                    }
                    .primaryButton()
                    Button {
                        loan.paidInstallments = max(loan.paidInstallments - 1, 0)
                    } label: {
                        Label("Desfazer", systemImage: "arrow.uturn.backward")
                            .frame(minHeight: DS.space12)
                    }
                    .secondaryButton()
                    .disabled(loan.paidInstallments == 0)
                }
            } else if loan.paidInstallments > 0 {
                // Quitado pela última parcela registrada: desfazer continua
                // disponível, sem prender a pessoa num toque errado.
                Button {
                    loan.paidInstallments = max(loan.paidInstallments - 1, 0)
                } label: {
                    Label("Desfazer última parcela", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity, minHeight: DS.space12)
                }
                .secondaryButton()
            }
        }
        .appCard()
    }

    /// Barra fina de progresso: trilha discreta, preenchimento em
    /// acento verde (fino, sem virar fundo).
    private func progressBar(percent: Double) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.surfaceFill)
                Capsule()
                    .fill(Theme.accentText)
                    .frame(width: geometry.size.width
                           * min(max(percent, 0), 100) / 100)
            }
        }
        .frame(height: DS.space1)
        .accessibilityHidden(true)
    }
}

// MARK: - Formulário de empréstimo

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
        VStack(spacing: 0) {
            SheetHeader(title: loan == nil ? "Adicionar empréstimo" : "Editar empréstimo",
                        subtitle: type.rawValue) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    GroupedCard {
                        FieldRow(label: "Nome", placeholder: "Ex.: Consignado Itaú",
                                 text: $name)
                        Hairline()
                        FormRow(label: "Tipo") {
                            Picker("Tipo", selection: $type) {
                                ForEach(LoanType.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                    }

                    VStack(alignment: .leading, spacing: DS.space2) {
                        FormSectionLabel(text: "Valores")
                        GroupedCard {
                            FieldRow(label: "Valor contratado (R$)", placeholder: "0,00",
                                     text: $totalText, decimal: true)
                            Hairline()
                            FieldRow(label: "Valor da parcela (R$)", placeholder: "0,00",
                                     text: $installmentText, decimal: true)
                            Hairline()
                            FieldRow(label: "Juros ao mês % (opcional)", placeholder: "0,00",
                                     text: $rateText, decimal: true)
                        }
                    }

                    VStack(alignment: .leading, spacing: DS.space2) {
                        FormSectionLabel(text: "Parcelas")
                        GroupedCard {
                            StepperRow(label: "Total de parcelas",
                                       value: $totalInstallments, range: 1...120)
                            Hairline()
                            StepperRow(label: "Parcelas pagas",
                                       value: $paidInstallments, range: 0...120)
                            Hairline()
                            DayField(label: "Vencimento", day: $dueDay,
                                     isValid: $dueDayValid)
                                .padding(.vertical, DS.space3)
                        }
                    }
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .appBackground()
        .safeAreaInset(edge: .bottom) {
            Button { save() } label: {
                Text(loan == nil ? "Adicionar empréstimo" : "Salvar alterações")
                    .frame(maxWidth: .infinity, minHeight: DS.space12)
            }
            .primaryButton()
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || !dueDayValid)
            .padding(.horizontal, DS.space6)
            .padding(.vertical, DS.space3)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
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

// MARK: - Componentes locais da tela

private struct StepperRow: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: DS.space3) {
            Text(label).itemTitleStyle()
            Spacer(minLength: DS.space2)
            Text("\(value)")
                .font(DS.value)
                .monospacedDigit()
                .accessibilityHidden(true)
            Stepper(label, value: $value, in: range)
                .labelsHidden()
                .fixedSize()
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
    }
}

