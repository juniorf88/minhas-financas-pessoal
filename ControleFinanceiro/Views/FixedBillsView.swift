import SwiftUI
import SwiftData

enum FixedFilter: String, CaseIterable, Identifiable {
    case todas = "Todas"
    case aVencer = "A vencer"
    case pagas = "Pagas"
    var id: String { rawValue }
}

/// Contas fixas do mês: faixa de métricas no topo, filtro e lista
/// agrupada num card só, com hairlines inset. Pago tem check verde,
/// nome riscado e valor discreto.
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
    private var paidCount: Int { bills.filter(isPaid).count }
    private var filtered: [FixedBill] {
        switch filter {
        case .todas: return bills
        case .aVencer: return bills.filter { !isPaid($0) }
        case .pagas: return bills.filter(isPaid)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space4) {
                ScreenHeader(title: "Contas fixas") {
                    Button { showingNew = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar conta fixa")
                }

                if bills.isEmpty {
                    EmptyStateView(icon: "calendar.badge.clock",
                                   title: "Nenhuma conta fixa",
                                   message: "Aluguel, internet, assinaturas e outros compromissos mensais.")
                } else {
                    summaryCard

                    Picker("Filtro", selection: $filter) {
                        ForEach(FixedFilter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Filtro de contas fixas")

                    if filtered.isEmpty {
                        EmptyStateView(icon: "checkmark.circle",
                                       title: "Nada por aqui",
                                       message: "Nenhuma conta neste filtro para o mês atual.")
                    } else {
                        groupedList
                    }
                }
            }
            .padding(DS.space4)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Fixas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { FixedBillFormView(bill: nil) }
        .sheet(item: $editing) { bill in FixedBillFormView(bill: bill) }
    }

    // MARK: - Resumo do mês

    private var summaryCard: some View {
        let pending = totalMonth - paidTotal
        let fraction = totalMonth > 0 ? paidTotal / totalMonth : 0
        return VStack(alignment: .leading, spacing: DS.space4) {
            HStack(alignment: .top, spacing: DS.space4) {
                summaryItem("TOTAL", totalMonth, color: .primary)
                verticalHairline
                summaryItem("PAGO", paidTotal, color: Theme.accentText)
                verticalHairline
                summaryItem("FALTA", pending,
                            color: pending > 0 ? Theme.dangerText : Theme.accentText)
            }
            thinBar(fraction: fraction, color: Theme.accentText)
            HStack(spacing: DS.space2) {
                Text("\(Int((fraction * 100).rounded()))% pago")
                Spacer(minLength: DS.space2)
                Text(paidCount == 1
                     ? "1 de \(bills.count) contas"
                     : "\(paidCount) de \(bills.count) contas")
            }
            .font(DS.caption)
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func summaryItem(_ title: String, _ value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(title)
                .font(DS.chip)
                .tracking(0.8)
                .foregroundStyle(Theme.secondaryText)
            Text(money(value, hidden: hideValues))
                .valueStyle()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var verticalHairline: some View {
        Rectangle()
            .fill(Theme.surfaceStroke)
            .frame(width: DS.hairline, height: DS.space8)
            .accessibilityHidden(true)
    }

    /// Barra fina de progresso: trilha discreta, acento verde.
    private func thinBar(fraction: Double, color: Color) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceFill)
                Capsule().fill(color)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: DS.space1)
        .accessibilityHidden(true)
    }

    // MARK: - Lista agrupada

    private var groupedList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, bill in
                billRow(bill)
                if index < filtered.count - 1 {
                    Rectangle()
                        .fill(Theme.surfaceStroke)
                        .frame(height: DS.hairline)
                        .padding(.leading, DS.iconButtonSize + DS.space3)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func statusText(_ bill: FixedBill) -> (String, Color) {
        if isPaid(bill) { return ("Pago", Theme.accentText) }
        if bill.dueDay == today { return ("Vence hoje", Theme.dangerText) }
        if bill.dueDay < today { return ("Atrasada · dia \(bill.dueDay)", Theme.dangerText) }
        return ("Vence dia \(bill.dueDay)", Theme.warningText)
    }

    private func billRow(_ bill: FixedBill) -> some View {
        let paid = isPaid(bill)
        let status = statusText(bill)
        let accountName = accounts.first(where: { $0.id == bill.accountID })?.name
        return HStack(alignment: .center, spacing: DS.space3) {
            Button {
                togglePaid(bill)
            } label: {
                Image(systemName: paid ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFontXL)
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .contentShape(Rectangle())
                    .foregroundStyle(paid ? Theme.accentText
                                          : Theme.categoryColor(bill.category))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(paid
                                ? "Desmarcar pagamento de \(bill.name)"
                                : "Marcar \(bill.name) como pago")

            VStack(alignment: .leading, spacing: DS.space1) {
                Text(bill.name)
                    .itemTitleStyle()
                    .strikethrough(paid)
                    .foregroundStyle(paid ? Theme.secondaryText : Color.primary)
                    .lineLimit(1)
                Text([bill.category, accountName].compactMap { $0 }.joined(separator: " · "))
                    .captionStyle()
                    .lineLimit(1)
                Text(status.0)
                    .font(DS.chip)
                    .foregroundStyle(status.1)
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)

            VStack(alignment: .trailing, spacing: 0) {
                Text(money(bill.amount, hidden: hideValues))
                    .itemTitleStyle()
                    .monospacedDigit()
                    .foregroundStyle(paid ? Theme.secondaryText : Color.primary)
                    .lineLimit(1)
                    .padding(.top, DS.space2)
                HStack(spacing: 0) {
                    Button { editing = bill } label: {
                        Image(systemName: "pencil").iconActionStyle()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityLabel("Editar conta fixa \(bill.name)")
                    Button { context.delete(bill) } label: {
                        Image(systemName: "trash").iconActionStyle()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.dangerText)
                    .accessibilityLabel("Excluir conta fixa \(bill.name)")
                }
            }
        }
        .padding(.vertical, DS.space2)
        .accessibilityElement(children: .contain)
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

// MARK: - Popup Adicionar/Editar conta fixa (padrão Adicionar conta)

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
    @FocusState private var focusedField: Field?

    private enum Field { case name, amount }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var canSave: Bool { !trimmedName.isEmpty && dueDayValid }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    nameField
                    categorySelector
                    amountField
                    DayField(label: "Vencimento", day: $dueDay, isValid: $dueDayValid)
                    accountSelector
                }
                .appCard()
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .padding(DS.space6)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appBackground()
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(DS.space6)
        #endif
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 680)
        #endif
        .onAppear(perform: loadValues)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .name
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: DS.space4) {
            Image(systemName: Theme.categoryIcon(category))
                .font(DS.iconFontL)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Theme.mainGradient,
                            in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(bill == nil ? "Adicionar conta fixa" : "Editar conta fixa")
                    .screenTitleStyle()
                Text(trimmedName.isEmpty ? category : "\(category) · \(trimmedName)")
                    .secondaryStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .iconActionStyle()
                    .background(Theme.surfaceFill, in: Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityLabel("Cancelar")
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Nome")
            HStack(spacing: DS.space3) {
                Image(systemName: "calendar.badge.clock")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                TextField("Ex.: Aluguel, Internet", text: $name)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .amount }
                    .accessibilityLabel("Nome da conta fixa")
                if !name.isEmpty {
                    Button { name = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: DS.iconButtonSize,
                                   height: DS.iconButtonSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Limpar nome")
                }
            }
            .padding(.leading, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .name))
        }
    }

    private var categorySelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Categoria")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: DS.space2)],
                      spacing: DS.space2) {
                ForEach(expenseCategories, id: \.self) { option in
                    categoryChip(option)
                }
            }
        }
    }

    private func categoryChip(_ option: String) -> some View {
        let selected = category == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { category = option }
        } label: {
            HStack(spacing: DS.space2) {
                Image(systemName: Theme.categoryIcon(option))
                    .font(DS.iconFontS)
                Text(option)
                    .font(DS.button)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: DS.buttonHeight)
            .background {
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(Theme.mainGradient)
                          : AnyShapeStyle(Theme.surfaceFill))
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Theme.surfaceStroke,
                                  lineWidth: DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Categoria \(option)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var amountField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Valor mensal")
            HStack(spacing: DS.space2) {
                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                TextField("0,00", text: $amountText)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .amount)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityLabel("Valor mensal em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .amount))
        }
    }

    private var accountSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Conta")
            VStack(spacing: DS.space2) {
                accountOption(id: nil, name: "Sem conta", detail: nil)
                ForEach(accounts) { account in
                    accountOption(id: account.id, name: account.name,
                                  detail: account.type.rawValue)
                }
            }
        }
    }

    private func accountOption(id: UUID?, name: String, detail: String?) -> some View {
        let selected = accountID == id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { accountID = id }
        } label: {
            HStack(spacing: DS.space3) {
                if let id, let account = accounts.first(where: { $0.id == id }) {
                    InstitutionBadge(account: account, size: 36)
                } else {
                    Image(systemName: "minus.circle")
                        .font(DS.iconFontL)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 36, height: 36)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(name).itemTitleStyle().lineLimit(1)
                    if let detail {
                        Text(detail).captionStyle().lineLimit(1)
                    }
                }
                Spacer(minLength: DS.space2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFontL)
                    .foregroundStyle(selected ? Theme.accentText : Theme.secondaryText)
                    .opacity(selected ? 1 : 0.4)
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: 56)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Theme.accentText : Theme.surfaceStroke,
                                  lineWidth: selected ? DS.focusRing : DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Conta \(name)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var footerButtons: some View {
        VStack(spacing: DS.space2) {
            Button { save() } label: {
                Text(bill == nil ? "Adicionar conta fixa" : "Salvar alterações")
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(!canSave)
            Button("Cancelar") { dismiss() }
                .tertiaryButton()
                .frame(maxWidth: .infinity)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(DS.chip)
            .tracking(0.8)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHidden(true)
    }

    private func fieldBorder(isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
            .strokeBorder(isFocused ? Theme.accentText : Theme.surfaceStroke,
                          lineWidth: isFocused ? DS.focusRing : DS.hairline)
    }

    private func loadValues() {
        if let bill {
            name = bill.name
            category = bill.category
            amountText = String(bill.amount).replacingOccurrences(of: ".", with: ",")
            dueDay = bill.dueDay
            accountID = bill.accountID
        }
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
