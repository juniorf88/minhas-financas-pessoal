import SwiftUI
import SwiftData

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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: "Contas",
                             subtitle: "Total: \(money(total, hidden: hideValues))") {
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
                    // Grade no padrão do dashboard: 2 colunas em
                    // iPad/Mac, 1 coluna no iPhone.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300),
                                                 spacing: DS.cardSpacing)],
                              spacing: DS.cardSpacing) {
                        ForEach(accounts) { account in
                            accountCard(account)
                        }
                    }
                }

                Label("Valor inicial + entradas − saídas e transferências.",
                      systemImage: "info.circle")
                    .captionStyle()
            }
            .padding(DS.screenPadding)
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

    /// Card de conta no padrão da tela inicial: logo oficial, nome,
    /// tipo/principal, saldo dominante, entradas/saídas e ações
    /// visíveis (estrela, editar, excluir) — sem menu de 3 pontinhos.
    /// Altura fixa: nenhum card muda de tamanho pelo conteúdo.
    private func accountCard(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: DS.spaceM) {
            HStack(alignment: .center, spacing: DS.spaceM) {
                InstitutionBadge(name: account.name, type: account.type, size: 48)
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(account.name)
                        .cardTitleStyle()
                        .lineLimit(1)
                    HStack(spacing: DS.spaceS) {
                        StatusChip(text: account.type.rawValue)
                        if account.isMain {
                            StatusChip(text: "Principal", icon: "star.fill")
                        }
                    }
                }
                Spacer(minLength: DS.spaceS)
                cardActions(account)
            }

            VStack(alignment: .leading, spacing: DS.spaceXS) {
                Text("Saldo atual").captionStyle()
                Text(money(Calc.balance(of: account, transactions: transactions),
                           hidden: hideValues))
                    .valueStyle(large: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            HStack(spacing: DS.spaceL) {
                flowItem(icon: "arrow.down.circle.fill", label: "Entradas",
                         value: Calc.entries(of: account, transactions: transactions),
                         color: Theme.accentText)
                flowItem(icon: "arrow.up.circle.fill", label: "Saídas",
                         value: Calc.exits(of: account, transactions: transactions),
                         color: Theme.dangerText)
                Spacer(minLength: DS.spaceS)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Saldo inicial").captionStyle()
                    Text(money(account.initialBalance, hidden: hideValues))
                        .font(DS.secondary.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 196)
        .appCard()
        .accessibilityElement(children: .contain)
    }

    private func flowItem(icon: String, label: String,
                          value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(label, systemImage: icon)
                .font(DS.caption)
                .foregroundStyle(color)
            Text(money(value, hidden: hideValues))
                .font(DS.secondary.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    /// Ações visíveis e padronizadas, alvos de 44pt.
    private func cardActions(_ account: Account) -> some View {
        HStack(spacing: 0) {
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
}

/// Formulário de conta (adicionar/editar): popup moderno no estilo da
/// tela inicial — tudo visível de uma vez, sem menu escondido.
/// Nome com placeholder e prévia da logo, tipo em cartões selecionáveis,
/// saldo em R$ e toggle de conta principal.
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
        VStack(alignment: .leading, spacing: DS.spaceL) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: DS.spaceL) {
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
        HStack(alignment: .center, spacing: DS.spaceM) {
            InstitutionBadge(name: trimmedName, type: type, size: 52)
            VStack(alignment: .leading, spacing: DS.spaceXS) {
                Text(account == nil ? "Adicionar conta" : "Editar conta")
                    .screenTitleStyle()
                Text(trimmedName.isEmpty
                     ? "Dados da conta."
                     : "\(typeLabel(type)) · \(trimmedName)")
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

    // MARK: - Campos

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Nome")
            HStack(spacing: DS.spaceM) {
                InstitutionBadge(name: trimmedName, type: type, size: 40)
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
            .padding(.leading, DS.spaceM)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .name))
        }
    }

    private var typeSelector: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Tipo")
            HStack(spacing: DS.spaceS) {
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
            VStack(spacing: DS.spaceS) {
                Image(systemName: typeIcon(option))
                    .font(.system(size: 22, weight: .semibold))
                Text(typeLabel(option))
                    .font(DS.button)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .semibold))
                    .opacity(selected ? 1 : 0.35)
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 104)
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
        .accessibilityLabel(typeLabel(option))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var balanceField: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            fieldLabel("Saldo")
            HStack(spacing: DS.spaceS) {
                Button { toggleBalanceSign() } label: {
                    Image(systemName: balanceText.hasPrefix("-")
                          ? "minus.circle.fill" : "plusminus.circle")
                        .font(.system(size: 20, weight: .semibold))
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
            .padding(.horizontal, DS.spaceS)
            .frame(minHeight: 60)
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .balance))

            Text(balanceIsInvalid
                 ? "Valor inválido. Use vírgula nos centavos."
                 : "Pode deixar zero e ajustar depois.")
                .font(DS.caption)
                .foregroundStyle(balanceIsInvalid
                                 ? Theme.dangerText : Theme.secondaryText)
        }
    }

    private var mainToggle: some View {
        HStack(spacing: DS.spaceM) {
            Image(systemName: "star.fill")
                .font(.system(size: DS.iconSize, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Conta principal").itemTitleStyle()
                Text("Aparece em destaque na tela inicial.")
                    .captionStyle()
            }
            Spacer(minLength: DS.spaceS)
            Toggle("Conta principal", isOn: $isMain)
                .labelsHidden()
                .tint(Theme.accentText)
                .accessibilityLabel("Conta principal")
        }
        .frame(minHeight: DS.buttonHeight)
    }

    private var footerButtons: some View {
        HStack(spacing: DS.spaceM) {
            Button("Cancelar") { dismiss() }
                .secondaryButton()
            Button { save() } label: {
                Text(account == nil ? "Adicionar conta" : "Salvar alterações")
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(!canSave)
        }
    }

    // MARK: - Estilo dos campos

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
