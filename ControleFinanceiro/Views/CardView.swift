import SwiftUI
import SwiftData

/// Cartões de crédito: vários cartões em cards no padrão de Contas.
/// Sem cartão, a tela fica vazia, só com o botão de adicionar.
struct CardView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \CardConfig.createdAt) private var cards: [CardConfig]
    @Query(sort: \CardPurchase.purchaseDate, order: .reverse) private var purchases: [CardPurchase]
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var showingNew = false
    @State private var editing: CardConfig?
    @State private var deleting: CardConfig?
    @State private var paying: CardConfig?
    @State private var showingNewPurchase = false
    @State private var editingPurchase: CardPurchase?

    private var totalInvoice: Double { Calc.currentInvoice(purchases: purchases) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if cards.isEmpty && purchases.isEmpty {
                    ScreenHeader(title: "Cartões", subtitle: "Faturas e limites")
                    EmptyStateView(icon: "creditcard",
                                   title: "Nenhum cartão ainda",
                                   message: "Banco, limite e vencimento. Fechamento é opcional.")
                    Button { showingNew = true } label: {
                        Label("Adicionar cartão", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryButton()
                } else {
                    ScreenHeader(title: "Cartões",
                                 subtitle: "Faturas do mês: \(money(totalInvoice, hidden: hideValues))") {
                        Button { showingNew = true } label: {
                            Label("Adicionar", systemImage: "plus")
                        }
                        .primaryButton()
                        .accessibilityLabel("Adicionar cartão")
                    }

                    if !cards.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300),
                                                     spacing: DS.cardSpacing)],
                                  spacing: DS.cardSpacing) {
                            ForEach(cards) { card in
                                cardCard(card)
                            }
                        }
                    }

                    CardHeader(title: "Compras parceladas", icon: "creditcard.fill") {
                        Button { showingNewPurchase = true } label: {
                            Label("Adicionar", systemImage: "plus")
                        }
                        .tertiaryButton()
                        .accessibilityLabel("Adicionar compra")
                        .disabled(cards.isEmpty)
                    }

                    if purchases.isEmpty {
                        EmptyStateView(icon: "creditcard",
                                       title: "Nenhuma compra parcelada",
                                       message: "Parcelas mês a mês, por cartão.")
                    } else {
                        ForEach(purchases) { purchase in
                            purchaseRow(purchase)
                        }
                    }
                }
            }
            .padding(DS.screenPadding)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Cartões")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { CardFormView(card: nil) }
        .sheet(item: $editing) { card in CardFormView(card: card) }
        .sheet(item: $paying) { card in
            PayInvoiceView(card: card,
                           purchases: purchases(of: card),
                           accounts: accounts)
        }
        .sheet(isPresented: $showingNewPurchase) {
            CardPurchaseFormView(purchase: nil, cards: cards)
        }
        .sheet(item: $editingPurchase) { purchase in
            CardPurchaseFormView(purchase: purchase, cards: cards)
        }
        .confirmationDialog(
            "Excluir o cartão \(deleting?.name ?? "")?",
            isPresented: Binding(get: { deleting != nil },
                                 set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible
        ) {
            Button("Excluir cartão", role: .destructive) {
                if let deleting { delete(deleting) }
                deleting = nil
            }
            Button("Cancelar", role: .cancel) { deleting = nil }
        } message: {
            Text(deleteMessage)
        }
    }

    // MARK: - Dados por cartão

    private func purchases(of card: CardConfig) -> [CardPurchase] {
        Calc.purchases(of: card, in: purchases, isFirst: cards.first?.id == card.id)
    }

    private func delete(_ card: CardConfig) {
        // Exclusão completa: compras do cartão saem junto, sem órfãs.
        // Inclui compras antigas sem cardID se este for o primeiro.
        for purchase in purchases(of: card) {
            context.delete(purchase)
        }
        context.delete(card)
    }

    private var deleteMessage: String {
        guard let deleting else { return "" }
        let linked = purchases(of: deleting).count
        if linked == 0 { return "Sem compras vinculadas." }
        if linked == 1 { return "A compra deste cartão será excluída também." }
        return "As \(linked) compras deste cartão serão excluídas também."
    }

    // MARK: - Card no padrão de Contas

    private func cardCard(_ card: CardConfig) -> some View {
        let own = purchases(of: card)
        let invoice = Calc.currentInvoice(purchases: own)
        let committed = Calc.cardCommitted(purchases: own)
        let available = card.limit - committed // pode ficar negativo
        let usage = card.limit > 0 ? min(committed / card.limit, 1) : 0

        return VStack(alignment: .leading, spacing: DS.spaceM) {
            HStack(alignment: .center, spacing: DS.spaceM) {
                InstitutionBadge(name: card.name, type: .corrente, size: 48)
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(card.name)
                        .cardTitleStyle()
                        .lineLimit(1)
                    // Linha fixa: formato sempre presente, altura
                    // reservada — bandeira/dígitos não movem o card.
                    HStack(spacing: 6) {
                        // Ponto na cor da bandeira; espaço reservado
                        // mesmo sem bandeira, sem mover o card.
                        Circle()
                            .fill(card.brand.map { AnyShapeStyle($0.selectedGradient) }
                                  ?? AnyShapeStyle(Color.clear))
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        Text(cardDetail(card))
                            .captionStyle()
                            .lineLimit(1)
                    }
                    .frame(height: 18, alignment: .leading)
                }
                Spacer(minLength: DS.spaceS)
                HStack(spacing: 0) {
                    Button { editing = card } label: {
                        Image(systemName: "pencil")
                            .iconActionStyle()
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Editar cartão \(card.name)")
                    Button { deleting = card } label: {
                        Image(systemName: "trash")
                            .iconActionStyle()
                            .foregroundStyle(Theme.dangerText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Excluir cartão \(card.name)")
                }
            }

            HStack(alignment: .top, spacing: DS.spaceL) {
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text("Fatura atual").captionStyle()
                    Text(money(invoice, hidden: hideValues))
                        .valueStyle(large: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: DS.spaceS)
                VStack(alignment: .trailing, spacing: DS.spaceXS) {
                    Text("Limite disponível").captionStyle()
                    Text(money(available, hidden: hideValues))
                        .font(DS.value)
                        .fontWeight(available < 0 ? .bold : .semibold)
                        .monospacedDigit()
                        .foregroundStyle(available < 0 && !hideValues
                                         ? Theme.dangerText : Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel(available < 0
                            ? "Limite disponível negativo: \(money(available, hidden: hideValues))"
                            : "Limite disponível: \(money(available, hidden: hideValues))")
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: usage)
                    .tint(available < 0 ? Theme.dangerText : Theme.accentText)
                HStack {
                    Text("Uso do limite")
                    Spacer()
                    Text("Limite: \(money(card.limit, hidden: hideValues))")
                }
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            }

            HStack(spacing: DS.spaceM) {
                Label("Vence dia \(card.dueDay)", systemImage: "calendar.badge.clock")
                if card.hasClosingDay {
                    Label("Fecha dia \(card.closingDay)", systemImage: "lock.fill")
                } else {
                    Label("Fechamento não informado", systemImage: "lock.open")
                }
                Spacer(minLength: DS.spaceS)
                Button { paying = card } label: {
                    Label("Pagar fatura", systemImage: "checkmark.circle")
                }
                .secondaryButton()
                .disabled(invoice <= 0)
                .accessibilityLabel("Pagar fatura do cartão \(card.name)")
            }
            .font(DS.secondary)
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 272)
        .appCard()
        .accessibilityElement(children: .contain)
    }

    /// "Físico · Visa · •••• 1234" — partes opcionais só se informadas.
    private func cardDetail(_ card: CardConfig) -> String {
        var parts = [card.format.rawValue]
        if let brand = card.brand { parts.append(brand.rawValue) }
        if card.lastDigits.count == 4 { parts.append("•••• \(card.lastDigits)") }
        return parts.joined(separator: " · ")
    }

    private func purchaseRow(_ purchase: CardPurchase) -> some View {
        let cardName = cards.first(where: { $0.id == purchase.cardID })?.name
            ?? (purchase.cardID == nil ? cards.first?.name : nil)
        return HStack(spacing: 12) {
            Image(systemName: "bag.fill")
                .foregroundStyle(Theme.accentText)
                .frame(width: 40, height: 40)
                .background(Theme.accentText.opacity(0.16),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(purchase.desc).itemTitleStyle().lineLimit(1)
                Text(purchase.isFinished
                     ? "Quitado · \(purchase.installments)x de \(money(purchase.installmentValue, hidden: hideValues))"
                     : "Parcela \(purchase.paidInstallments + 1) de \(purchase.installments) · \(money(purchase.installmentValue, hidden: hideValues))/mês")
                    .captionStyle()
                    .lineLimit(1)
                Group {
                    if let cardName {
                        StatusChip(text: cardName, icon: "creditcard.fill")
                    } else {
                        Color.clear
                    }
                }
                .frame(height: 24, alignment: .leading)
                ProgressView(value: Double(purchase.paidInstallments),
                             total: Double(max(purchase.installments, 1)))
                    .tint(Theme.accentText)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(money(purchase.totalAmount, hidden: hideValues))
                    .font(DS.secondary.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                Text(purchase.purchaseDate.shortText)
                    .captionStyle()
            }
            Button { editingPurchase = purchase } label: {
                Image(systemName: "pencil").iconActionStyle()
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityLabel("Editar compra \(purchase.desc)")
            Button { context.delete(purchase) } label: {
                Image(systemName: "trash").iconActionStyle()
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.dangerText)
            .accessibilityLabel("Excluir compra \(purchase.desc)")
        }
        .appCard()
    }
}

// MARK: - Popup Adicionar/Editar cartão (padrão Adicionar conta)

struct CardFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    let card: CardConfig?

    @State private var name = ""
    @State private var format: CardFormat = .fisico
    @State private var brand: CardBrand?
    @State private var lastDigits = ""
    @State private var limitText = ""
    @State private var dueDay = 10
    @State private var dueDayValid = true
    @State private var hasClosingDay = false
    @State private var closingDay = 1
    @State private var closingDayValid = true
    @FocusState private var focusedField: Field?

    private enum Field { case name, digits, limit }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedLimit: Double? {
        var text = limitText
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
        if text.isEmpty { return 0 }
        if text.contains(",") {
            text = text.replacingOccurrences(of: ".", with: "")
                       .replacingOccurrences(of: ",", with: ".")
        }
        return Double(text)
    }

    private var digitsValid: Bool {
        lastDigits.isEmpty || lastDigits.count == 4
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && (parsedLimit ?? 0) > 0 && digitsValid
            && dueDayValid && (!hasClosingDay || closingDayValid)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.spaceL) {
                    nameField
                    formatSelector
                    brandSelector
                    digitsField
                    limitField
                    dayRow(label: "Vencimento", icon: "calendar.badge.clock",
                           day: $dueDay, isValid: $dueDayValid)
                    closingField
                }
                .appCard()
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .padding(DS.spaceL)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appBackground()
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        #endif
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 720)
        #endif
        .onAppear(perform: loadValues)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .name
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: DS.spaceM) {
            InstitutionBadge(name: trimmedName, type: .corrente, size: 52)
            VStack(alignment: .leading, spacing: DS.spaceXS) {
                Text(card == nil ? "Adicionar cartão" : "Editar cartão")
                    .screenTitleStyle()
                Text(trimmedName.isEmpty ? "Dados do cartão." : trimmedName)
                    .secondaryStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.spaceS)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .iconActionStyle()
                    .background(fieldBackground, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar")
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Nome do banco")
            HStack(spacing: DS.spaceM) {
                InstitutionBadge(name: trimmedName, type: .corrente, size: 40)
                TextField("Ex.: Itaú, Inter, Nubank", text: $name)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .limit }
                    .accessibilityLabel("Nome do banco")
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
            .padding(.leading, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .name))
        }
    }

    private var formatSelector: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Formato")
            HStack(spacing: DS.spaceS) {
                ForEach(CardFormat.allCases) { option in
                    formatCard(option)
                }
            }
        }
    }

    private func formatCard(_ option: CardFormat) -> some View {
        let selected = format == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { format = option }
        } label: {
            HStack(spacing: DS.spaceS) {
                Image(systemName: option.icon)
                    .font(.system(size: 20, weight: .semibold))
                Text(option.rawValue).font(DS.button)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .semibold))
                    .opacity(selected ? 1 : 0.35)
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background {
                RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(Theme.mainGradient)
                          : AnyShapeStyle(fieldBackground))
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
                    .strokeBorder(selected ? Color.clear : fieldStroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.buttonRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cartão \(option.rawValue.lowercased())")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var brandSelector: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Bandeira (opcional)")
            // Uma linha só: botões compactos de largura igual.
            HStack(spacing: 6) {
                ForEach(CardBrand.allCases) { option in
                    brandChip(option)
                }
            }
        }
    }

    private func brandChip(_ option: CardBrand) -> some View {
        let selected = brand == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                brand = selected ? nil : option
            }
        } label: {
            Text(option.shortName)
                .font(DS.chip)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .shadow(color: selected ? Color.black.opacity(0.25) : .clear,
                        radius: 1, y: 0.5)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity)
                .frame(minHeight: DS.buttonHeight)
                .background {
                    Capsule()
                        .fill(selected
                              ? AnyShapeStyle(option.selectedGradient)
                              : AnyShapeStyle(fieldBackground))
                }
                .overlay(
                    Capsule().strokeBorder(selected ? Color.clear : fieldStroke,
                                           lineWidth: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Bandeira \(option.rawValue)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var digitsField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("4 últimos dígitos (opcional)")
            HStack(spacing: DS.spaceS) {
                Text("••••")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField("Ex.: 1234", text: $lastDigits)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .digits)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .limit }
                    .accessibilityLabel("4 últimos dígitos do cartão")
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .onChange(of: lastDigits) { _, newValue in
                        let filtered = String(newValue.filter(\.isNumber).prefix(4))
                        if filtered != newValue { lastDigits = filtered }
                    }
            }
            .padding(.horizontal, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .digits))
            // Altura reservada: aviso/erro não move o restante.
            Text(digitsValid
                 ? "Só os 4 últimos. Nunca o número completo."
                 : "Informe os 4 dígitos ou deixe vazio.")
                .font(DS.caption)
                .foregroundStyle(digitsValid ? Theme.secondaryText : Theme.dangerText)
                .frame(height: 16, alignment: .leading)
        }
    }

    private var limitField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Limite")
            HStack(spacing: DS.spaceS) {
                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                TextField("0,00", text: $limitText)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .limit)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityLabel("Limite em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .limit))
            if parsedLimit == nil {
                Text("Valor inválido. Use vírgula nos centavos.")
                    .font(DS.caption)
                    .foregroundStyle(Theme.dangerText)
            }
        }
    }

    private func dayRow(label: String, icon: String,
                        day: Binding<Int>, isValid: Binding<Bool>) -> some View {
        DayField(label: label, icon: icon, day: day, isValid: isValid)
    }

    private var closingField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            HStack(spacing: DS.spaceM) {
                Image(systemName: "lock.fill")
                    .font(.system(size: DS.iconSize, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Fechamento da fatura").itemTitleStyle()
                    Text("Opcional. Sem o dia, nada é estimado.")
                        .captionStyle()
                }
                Spacer(minLength: DS.spaceS)
                Toggle("Sei o dia de fechamento", isOn: $hasClosingDay)
                    .labelsHidden()
                    .tint(Theme.accentText)
                    .accessibilityLabel("Sei o dia de fechamento")
            }
            .frame(minHeight: DS.buttonHeight)

            // Altura reservada: ligar/desligar não move o restante.
            Group {
                if hasClosingDay {
                    dayRow(label: "Dia de fechamento", icon: "calendar",
                           day: $closingDay, isValid: $closingDayValid)
                } else {
                    Text("Fechamento não informado.")
                        .captionStyle()
                        .frame(height: DayField.height, alignment: .topLeading)
                }
            }
            .frame(height: DayField.height)
        }
    }

    private var footerButtons: some View {
        HStack(spacing: DS.spaceM) {
            Button("Cancelar") { dismiss() }
                .secondaryButton()
            Button { save() } label: {
                Text(card == nil ? "Adicionar cartão" : "Salvar alterações")
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(!canSave)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(DS.button)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHidden(true)
    }

    private var fieldBackground: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private var fieldStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.10)
    }

    private func fieldBorder(isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
            .strokeBorder(isFocused ? Theme.accentText : fieldStroke,
                          lineWidth: isFocused ? 2 : 1)
    }

    private func loadValues() {
        guard let card else { return }
        name = card.name
        format = card.format
        brand = card.brand
        lastDigits = card.lastDigits
        limitText = String(format: "%.2f", card.limit)
            .replacingOccurrences(of: ".", with: ",")
        dueDay = card.dueDay
        hasClosingDay = card.hasClosingDay
        closingDay = card.closingDay
    }

    private func save() {
        guard canSave, let limit = parsedLimit else { return }
        if let card {
            card.name = trimmedName
            card.formatRaw = format.rawValue
            card.brandRaw = brand?.rawValue ?? ""
            card.lastDigits = lastDigits
            card.limit = limit
            card.dueDay = dueDay
            card.hasClosingDay = hasClosingDay
            card.closingDay = closingDay
        } else {
            context.insert(CardConfig(name: trimmedName, limit: limit,
                                      closingDay: closingDay, dueDay: dueDay,
                                      hasClosingDay: hasClosingDay,
                                      format: format, lastDigits: lastDigits,
                                      brand: brand))
        }
        dismiss()
    }
}

// MARK: - Popup Adicionar/Editar compra (padrão atual do app)

struct CardPurchaseFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    let purchase: CardPurchase?
    let cards: [CardConfig]

    @State private var desc = ""
    @State private var amountText = ""
    @State private var installments = 1
    @State private var installmentsText = "1"
    @State private var date = Date()
    @State private var cardID: UUID?
    @FocusState private var focusedField: Field?

    private enum Field { case desc, amount, installments }

    private var trimmedDesc: String {
        desc.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedAmount: Double? {
        var text = amountText
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
        if text.isEmpty { return 0 }
        if text.contains(",") {
            text = text.replacingOccurrences(of: ".", with: "")
                       .replacingOccurrences(of: ",", with: ".")
        }
        return Double(text)
    }

    private var parsedInstallments: Int? {
        guard let value = Int(installmentsText),
              (1...48).contains(value) else { return nil }
        return value
    }

    private var canSave: Bool {
        (parsedAmount ?? 0) > 0 && parsedInstallments != nil && !cards.isEmpty
    }

    private var selectedCard: CardConfig? {
        cards.first(where: { $0.id == cardID }) ?? cards.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceL) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.spaceL) {
                    descField
                    cardSelector
                    amountField
                    installmentsField
                    DateField(label: "Data da compra", date: $date)
                    summaryRow
                }
                .appCard()
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .padding(DS.spaceL)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appBackground()
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        #endif
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 680)
        #endif
        .onAppear(perform: loadValues)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .desc
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: DS.spaceM) {
            VStack(alignment: .leading, spacing: DS.spaceXS) {
                Text(purchase == nil ? "Adicionar compra" : "Editar compra")
                    .screenTitleStyle()
            }
            Spacer(minLength: DS.spaceS)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .iconActionStyle()
                    .background(fieldBackground, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar")
        }
    }

    private var descField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Descrição")
            HStack(spacing: DS.spaceM) {
                Image(systemName: "bag.fill")
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                TextField("Ex.: Geladeira, celular, passagem", text: $desc)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .desc)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .amount }
                    .accessibilityLabel("Descrição da compra")
                if !desc.isEmpty {
                    Button { desc = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: DS.iconButtonSize,
                                   height: DS.iconButtonSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Limpar descrição")
                }
            }
            .padding(.leading, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .desc))
        }
    }

    private var amountField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Valor total")
            HStack(spacing: DS.spaceS) {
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
                    .accessibilityLabel("Valor total em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .amount))
            // Altura reservada: erro não move o restante.
            Text(parsedAmount == nil
                 ? "Valor inválido. Use vírgula nos centavos."
                 : "Valor cheio da compra, antes da divisão em parcelas.")
                .font(DS.caption)
                .foregroundStyle(parsedAmount == nil
                                 ? Theme.dangerText : Theme.secondaryText)
                .frame(height: 16, alignment: .leading)
        }
    }

    private var installmentsField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Parcelas")
            HStack(spacing: DS.spaceM) {
                Button {
                    setInstallments(max(installments - 1, 1))
                } label: {
                    Image(systemName: "minus")
                        .iconActionStyle()
                        .background(fieldBackground, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled((parsedInstallments ?? installments) <= 1)
                .accessibilityLabel("Reduzir parcelas")

                HStack(spacing: 2) {
                    TextField("1", text: $installmentsText)
                        .font(DS.value)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .installments)
                        .submitLabel(.done)
                        .accessibilityLabel("Número de parcelas, de 1 a 48")
                        .accessibilityValue(parsedInstallments.map { "\($0) parcelas" }
                                            ?? "Valor inválido")
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .onChange(of: installmentsText) { _, newValue in
                            let filtered = String(newValue.filter(\.isNumber).prefix(2))
                            if filtered != newValue {
                                installmentsText = filtered
                                return
                            }
                            if let value = parsedInstallments {
                                installments = value
                            }
                        }
                    Text("x")
                        .font(DS.value)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, DS.spaceS)
                .frame(width: 92, height: 56)
                .background(fieldBackground,
                            in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.buttonRadius,
                                     style: .continuous)
                        .strokeBorder(parsedInstallments == nil
                                      ? Theme.dangerText
                                      : focusedField == .installments
                                      ? Theme.accentText : fieldStroke,
                                      lineWidth: focusedField == .installments
                                      || parsedInstallments == nil ? 2 : 1)
                )

                Button {
                    setInstallments(min(installments + 1, 48))
                } label: {
                    Image(systemName: "plus")
                        .iconActionStyle()
                        .background(fieldBackground, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled((parsedInstallments ?? installments) >= 48)
                .accessibilityLabel("Aumentar parcelas")

                Spacer(minLength: DS.spaceS)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Por mês").captionStyle()
                    Text(monthlyInstallmentText)
                        .font(DS.secondary.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .frame(minWidth: 104, alignment: .trailing)
            }
            .frame(minHeight: 56)
            // Altura reservada: erro não move o restante do formulário.
            Text(parsedInstallments == nil
                 ? "Informe de 1 a 48 parcelas."
                 : "Digite a quantidade ou use os botões.")
                .font(DS.caption)
                .foregroundStyle(parsedInstallments == nil
                                 ? Theme.dangerText : Theme.secondaryText)
                .frame(height: 16, alignment: .leading)
        }
    }

    private var monthlyInstallmentText: String {
        guard let amount = parsedAmount, amount > 0,
              let count = parsedInstallments else { return "—" }
        return money(amount / Double(count), hidden: false)
    }

    private func setInstallments(_ value: Int) {
        installments = min(max(value, 1), 48)
        installmentsText = "\(installments)"
    }

    @ViewBuilder
    private var cardSelector: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Cartão")
            if cards.count > 1 {
                VStack(spacing: DS.spaceS) {
                    ForEach(cards) { card in
                        cardOption(card)
                    }
                }
            } else if let card = cards.first {
                cardOption(card)
            }
        }
    }

    private func cardOption(_ card: CardConfig) -> some View {
        let selected = selectedCard?.id == card.id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { cardID = card.id }
        } label: {
            HStack(spacing: DS.spaceM) {
                InstitutionBadge(name: card.name, type: .corrente, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.name).itemTitleStyle().lineLimit(1)
                    Text(card.lastDigits.count == 4
                         ? "\(card.format.rawValue) · •••• \(card.lastDigits)"
                         : card.format.rawValue)
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: DS.spaceS)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? Theme.accentText
                                              : Theme.secondaryText)
                    .opacity(selected ? 1 : 0.4)
            }
            .padding(.horizontal, DS.spaceM)
            .frame(minHeight: 56)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
                    .strokeBorder(selected ? Theme.accentText : fieldStroke,
                                  lineWidth: selected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.buttonRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cartão \(card.name)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var summaryRow: some View {
        HStack(spacing: DS.spaceM) {
            Image(systemName: "calendar.badge.clock")
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(summaryText)
                .secondaryStyle()
                .lineLimit(2)
            Spacer(minLength: DS.spaceS)
        }
        .frame(minHeight: 44)
    }

    private var summaryText: String {
        guard let count = parsedInstallments else {
            return "Informe de 1 a 48 parcelas."
        }
        guard let amount = parsedAmount, amount > 0 else {
            return "Informe o valor para ver a parcela mensal."
        }
        if count == 1 {
            return "À vista no cartão: \(money(amount, hidden: false))."
        }
        return "\(count)x de \(money(amount / Double(count), hidden: false)) por mês."
    }

    private var footerButtons: some View {
        HStack(spacing: DS.spaceM) {
            Button("Cancelar") { dismiss() }
                .secondaryButton()
            Button { save() } label: {
                Text(purchase == nil ? "Adicionar compra" : "Salvar alterações")
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(!canSave)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(DS.button)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHidden(true)
    }

    private var fieldBackground: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private var fieldStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.10)
    }

    private func fieldBorder(isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
            .strokeBorder(isFocused ? Theme.accentText : fieldStroke,
                          lineWidth: isFocused ? 2 : 1)
    }

    private func loadValues() {
        if let purchase {
            desc = purchase.desc
            amountText = String(format: "%.2f", purchase.totalAmount)
                .replacingOccurrences(of: ".", with: ",")
            installments = min(max(purchase.installments, 1), 48)
            installmentsText = "\(installments)"
            date = purchase.purchaseDate
            cardID = purchase.cardID ?? cards.first?.id
        } else {
            cardID = cards.first?.id
        }
    }

    private func save() {
        guard canSave, let amount = parsedAmount,
              let count = parsedInstallments else { return }
        installments = count
        let chosen = cardID ?? cards.first?.id
        let name = trimmedDesc.isEmpty ? "Compra no cartão" : trimmedDesc
        if let purchase {
            purchase.desc = name
            purchase.totalAmount = amount
            purchase.installments = installments
            purchase.purchaseDate = date
            purchase.cardID = chosen
        } else {
            context.insert(CardPurchase(
                desc: name, totalAmount: amount,
                installments: installments,
                purchaseDate: date, cardID: chosen))
        }
        dismiss()
    }
}

// MARK: - Pagar fatura (por cartão)

struct PayInvoiceView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let card: CardConfig
    let purchases: [CardPurchase]
    let accounts: [Account]
    @State private var accountID: UUID?

    private var invoice: Double { Calc.currentInvoice(purchases: purchases) }

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Cartão", value: card.name)
                LabeledContent("Fatura atual", value: money(invoice, hidden: false))
                Picker("Conta de pagamento", selection: $accountID) {
                    Text("Sem conta").tag(UUID?.none)
                    ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                Text("Uma parcela de cada compra ativa deste cartão sai da conta escolhida.")
                    .captionStyle()
            }
            .navigationTitle("Pagar fatura")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirmar pagamento") {
                        for purchase in purchases where !purchase.isFinished {
                            purchase.paidInstallments += 1
                        }
                        context.insert(FinanceTransaction(
                            kind: .despesa, desc: "Fatura \(card.name)",
                            amount: invoice, category: "Dívidas",
                            accountID: accountID))
                        dismiss()
                    }
                    .disabled(invoice <= 0)
                }
            }
            .onAppear {
                accountID = accounts.first(where: \.isMain)?.id ?? accounts.first?.id
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 320)
        #endif
    }
}

// MARK: - Cores da bandeira

private extension CardBrand {
    /// Cor padrão da bandeira, só no estado selecionado e no ponto
    /// do card. Sem asset de marca: cor + nome.
    var selectedGradient: LinearGradient {
        let colors: [Color]
        switch self {
        case .visa:
            colors = [Color(red: 0.10, green: 0.12, blue: 0.44),
                      Color(red: 0.15, green: 0.35, blue: 0.75)]
        case .mastercard:
            colors = [Color(red: 0.80, green: 0.05, blue: 0.10),
                      Color(red: 0.92, green: 0.45, blue: 0.08)]
        case .elo:
            colors = [Color(red: 0.04, green: 0.30, blue: 0.63),
                      Color(red: 0.85, green: 0.62, blue: 0.05)]
        case .amex:
            colors = [Color(red: 0.02, green: 0.40, blue: 0.65),
                      Color(red: 0.10, green: 0.55, blue: 0.72)]
        case .outra:
            return Theme.mainGradient
        }
        return LinearGradient(colors: colors,
                              startPoint: .leading, endPoint: .trailing)
    }
}
