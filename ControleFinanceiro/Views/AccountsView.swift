import SwiftUI
import SwiftData

/// Contas: saldo total em destaque no gradiente profundo → grafite e
/// grade de cards de altura igual por linha — logo oficial grande,
/// saldo dominante, entradas/saídas como métricas alinhadas e ações
/// visíveis, sem menu de 3 pontos e sem botão duplicado.
struct AccountsView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @State private var editing: Account?
    @State private var deleting: Account?
    @State private var showingNew = false

    private var total: Double {
        accounts.reduce(0) { $0 + Calc.balance(of: $1, transactions: transactions) }
    }
    private var mainAccount: Account? { accounts.first(where: \.isMain) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space4) {
                ScreenHeader(title: "Contas") {
                    Button { showingNew = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar conta")
                }

                if accounts.isEmpty {
                    EmptyStateView(icon: "building.columns",
                                   title: "Nenhuma conta ainda",
                                   message: "Corrente, poupança ou dinheiro, com saldo inicial.")
                } else {
                    totalHero

                    Text("SUAS CONTAS")
                        .font(DS.chip)
                        .tracking(0.8)
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, DS.space2)

                    // Grade: 2 colunas em iPad/Mac, 1 coluna no iPhone.
                    // Cards da mesma linha têm a mesma altura.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320),
                                                 spacing: DS.space4)],
                              spacing: DS.space4) {
                        ForEach(accounts) { account in
                            accountCard(account)
                        }
                    }
                }
            }
            .padding(DS.space4)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Contas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { AccountFormView(account: nil) }
        .sheet(item: $editing) { account in AccountFormView(account: account) }
        .confirmationDialog(
            "Excluir a conta \(deleting?.name ?? "")?",
            isPresented: Binding(get: { deleting != nil },
                                 set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible
        ) {
            Button("Excluir conta", role: .destructive) {
                if let deleting { context.delete(deleting) }
                deleting = nil
            }
            Button("Cancelar", role: .cancel) { deleting = nil }
        } message: {
            Text(deleteMessage)
        }
    }

    /// Lançamentos são ligados por ID: excluir a conta não apaga os
    /// lançamentos, mas eles deixam de contar em qualquer saldo.
    private var deleteMessage: String {
        guard let deleting else { return "" }
        let linked = transactions.filter {
            $0.accountID == deleting.id || $0.toAccountID == deleting.id
        }.count
        if linked == 0 {
            return "Sem lançamentos vinculados."
        }
        return "Os \(linked) lançamentos vinculados ficam, mas fora dos saldos."
    }

    // MARK: - Saldo total

    private var totalHero: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            HStack(spacing: DS.space2) {
                Capsule()
                    .fill(Theme.vividGreen)
                    .frame(width: DS.space8, height: DS.space1)
                    .accessibilityHidden(true)
                Text("SALDO TOTAL")
                    .font(DS.chip)
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.75))
                Spacer(minLength: DS.space2)
                Text(accounts.count == 1 ? "1 conta" : "\(accounts.count) contas")
                    .font(DS.chip)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DS.space3)
                    .padding(.vertical, DS.space1)
                    .background(Color.white.opacity(0.16), in: Capsule())
            }
            Text(money(total, hidden: hideValues))
                .valueStyle(large: true)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let mainAccount {
                Label("Principal: \(mainAccount.name)", systemImage: "star.fill")
                    .font(DS.secondary)
                    .foregroundStyle(Color.white.opacity(0.75))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.space6)
        .background(Theme.mainGradient,
                    in: RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .elevation(.floating)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Card de conta

    private func accountCard(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            HStack(alignment: .center, spacing: DS.space3) {
                InstitutionBadge(name: account.name, type: account.type, size: 56)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(account.name)
                        .font(DS.cardTitleStrong)
                        .lineLimit(1)
                    Text(account.isMain
                         ? "\(account.type.rawValue) · Principal"
                         : account.type.rawValue)
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: DS.space2)
                HStack(spacing: 0) {
                    Button { editing = account } label: {
                        Image(systemName: "pencil")
                            .iconActionStyle()
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Editar conta \(account.name)")
                    Button { deleting = account } label: {
                        Image(systemName: "trash")
                            .iconActionStyle()
                            .foregroundStyle(Theme.dangerText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Excluir conta \(account.name)")
                }
            }

            HStack(alignment: .bottom, spacing: DS.space4) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("SALDO")
                        .font(DS.chip)
                        .tracking(0.8)
                        .foregroundStyle(Theme.secondaryText)
                    Text(money(Calc.balance(of: account, transactions: transactions),
                               hidden: hideValues))
                        .valueStyle(large: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: DS.space2)
                VStack(alignment: .trailing, spacing: DS.space1) {
                    Text("Inicial").captionStyle()
                    Text(money(account.initialBalance, hidden: hideValues))
                        .font(DS.secondary.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            Rectangle()
                .fill(Theme.surfaceStroke)
                .frame(height: DS.hairline)
                .accessibilityHidden(true)

            HStack(alignment: .center, spacing: DS.space4) {
                flowItem(icon: "arrow.down.circle.fill", label: "Entradas",
                         value: Calc.entries(of: account, transactions: transactions),
                         color: Theme.accentText)
                Rectangle()
                    .fill(Theme.surfaceStroke)
                    .frame(width: DS.hairline, height: DS.space8)
                    .accessibilityHidden(true)
                flowItem(icon: "arrow.up.circle.fill", label: "Saídas",
                         value: Calc.exits(of: account, transactions: transactions),
                         color: Theme.dangerText)
                Spacer(minLength: DS.space2)
                Button {
                    for a in accounts { a.isMain = (a.id == account.id) }
                } label: {
                    Image(systemName: account.isMain ? "star.fill" : "star")
                        .iconActionStyle()
                        .foregroundStyle(account.isMain
                                         ? Theme.accentText : Theme.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(account.isMain
                                    ? "\(account.name) é a conta principal"
                                    : "Definir \(account.name) como principal")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .appCard()
        .accessibilityElement(children: .contain)
    }

    private func flowItem(icon: String, label: String,
                          value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Label(label, systemImage: icon)
                .font(DS.caption)
                .foregroundStyle(color)
                .lineLimit(1)
            Text(money(value, hidden: hideValues))
                .font(DS.secondary.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
    }
}

/// Formulário de conta (adicionar/editar): tudo visível de uma vez,
/// sem menu escondido. Prévia da logo no cabeçalho, tipo em cartões
/// selecionáveis, saldo em R$ e toggle de conta principal.
struct AccountFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    @Query private var accounts: [Account]
    let account: Account?

    @State private var name = ""
    @State private var type: AccountType = .corrente
    @State private var balanceText = ""
    @State private var isMain = false
    @FocusState private var focusedField: Field?

    private enum Field { case name, balance }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Saldo digitado: aceita vírgula ou ponto, milhar com ponto e
    /// sinal negativo. Vazio vale zero; texto inválido retorna nil.
    private var parsedBalance: Double? {
        var text = balanceText
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
        if text.isEmpty || text == "-" { return 0 }
        if text.contains(",") {
            text = text.replacingOccurrences(of: ".", with: "")
                       .replacingOccurrences(of: ",", with: ".")
        }
        return Double(text)
    }

    private var balanceIsInvalid: Bool { parsedBalance == nil }
    private var canSave: Bool { !trimmedName.isEmpty && !balanceIsInvalid }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    nameField
                    typeSelector
                    balanceField
                    mainToggle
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
        .frame(minWidth: 460, minHeight: 600)
        #endif
        .onAppear(perform: loadValues)
        .task {
            // Foco inicial no Nome, depois da animação do sheet.
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .name
        }
    }

    // MARK: - Cabeçalho

    private var header: some View {
        HStack(alignment: .center, spacing: DS.space4) {
            InstitutionBadge(name: trimmedName, type: type, size: 52)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(account == nil ? "Adicionar conta" : "Editar conta")
                    .screenTitleStyle()
                Text(trimmedName.isEmpty
                     ? typeLabel(type)
                     : "\(typeLabel(type)) · \(trimmedName)")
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

    // MARK: - Campos

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Nome")
            HStack(spacing: DS.space3) {
                TextField("Ex.: Itaú, Inter, Carteira", text: $name)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .balance }
                    .accessibilityLabel("Nome da conta")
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
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .name))
        }
    }

    private var typeSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Tipo")
            HStack(spacing: DS.space2) {
                ForEach(AccountType.allCases) { option in
                    typeCard(option)
                }
            }
        }
    }

    private func typeCard(_ option: AccountType) -> some View {
        let selected = type == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { type = option }
        } label: {
            VStack(spacing: DS.space2) {
                Image(systemName: typeIcon(option))
                    .font(DS.iconFontL)
                Text(typeLabel(option))
                    .font(DS.button)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFont)
                    .opacity(selected ? 1 : 0.35)
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 96)
            .background {
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(Theme.mainGradient)
                          : AnyShapeStyle(Theme.surfaceFill))
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Theme.surfaceStroke, lineWidth: DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(typeLabel(option))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var balanceField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Saldo inicial")
            HStack(spacing: DS.space2) {
                Button { toggleBalanceSign() } label: {
                    Image(systemName: balanceText.hasPrefix("-")
                          ? "minus.circle.fill" : "plusminus.circle")
                        .font(DS.iconFontL)
                        .foregroundStyle(balanceText.hasPrefix("-")
                                         ? Theme.dangerText : Theme.accentText)
                        .frame(width: DS.iconButtonSize,
                               height: DS.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(balanceText.hasPrefix("-")
                                    ? "Saldo negativo. Toque para inverter o sinal"
                                    : "Inverter sinal do saldo")

                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)

                TextField("0,00", text: $balanceText)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .balance)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityLabel("Saldo inicial em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.space2)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .balance))

            // Altura reservada: o erro não move o restante do formulário.
            Text(balanceIsInvalid ? "Valor inválido. Use vírgula nos centavos." : " ")
                .font(DS.caption)
                .foregroundStyle(Theme.dangerText)
                .frame(height: DS.space4, alignment: .leading)
        }
    }

    private var mainToggle: some View {
        HStack(spacing: DS.space4) {
            Image(systemName: "star.fill")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text("Conta principal").itemTitleStyle()
                Text("Destaque na tela inicial.")
                    .captionStyle()
            }
            Spacer(minLength: DS.space2)
            Toggle("Conta principal", isOn: $isMain)
                .labelsHidden()
                .tint(Theme.accentText)
                .accessibilityLabel("Conta principal")
        }
        .frame(minHeight: DS.buttonHeight)
    }

    private var footerButtons: some View {
        VStack(spacing: DS.space2) {
            Button { save() } label: {
                Text(account == nil ? "Adicionar conta" : "Salvar alterações")
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(!canSave)
            Button("Cancelar") { dismiss() }
                .tertiaryButton()
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Estilo dos campos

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

    private func typeLabel(_ option: AccountType) -> String {
        switch option {
        case .corrente: return "Conta Corrente"
        case .poupanca: return "Conta Poupança"
        case .dinheiro: return "Dinheiro"
        }
    }

    private func typeIcon(_ option: AccountType) -> String {
        switch option {
        case .corrente: return "building.columns.fill"
        case .poupanca: return "banknote.fill"
        case .dinheiro: return "wallet.bifold.fill"
        }
    }

    // MARK: - Dados

    private func loadValues() {
        if let account {
            name = account.name
            type = account.type
            balanceText = String(format: "%.2f", account.initialBalance)
                .replacingOccurrences(of: ".", with: ",")
            isMain = account.isMain
        } else if accounts.isEmpty {
            isMain = true
        }
    }

    private func toggleBalanceSign() {
        if balanceText.hasPrefix("-") {
            balanceText.removeFirst()
        } else {
            balanceText = "-" + balanceText
        }
        focusedField = .balance
    }

    private func save() {
        guard canSave, let balance = parsedBalance else { return }
        if isMain {
            for a in accounts where a.id != account?.id { a.isMain = false }
        }
        if let account {
            account.name = trimmedName
            account.typeRaw = type.rawValue
            account.initialBalance = balance
            account.isMain = isMain
        } else {
            context.insert(Account(name: trimmedName, type: type,
                                   initialBalance: balance, isMain: isMain))
        }
        dismiss()
    }
}
