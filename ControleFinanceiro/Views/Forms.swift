import SwiftUI
import SwiftData

/// Novo lançamento (receita ou despesa).
struct TransactionFormView: View {
    /// Lançamento em edição (nil = novo). Toda transação que aparece
    /// no app abre aqui e pode ser editada ou excluída.
    var editing: FinanceTransaction? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var kind: TransactionKind = .despesa
    @State private var desc = ""
    @State private var amountText = ""
    @State private var category = "Mercado"
    @State private var date = Date()
    @State private var accountID: UUID?
    @State private var loaded = false
    @State private var showingDeleteConfirm = false

    private var amount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: editing == nil ? "Adicionar lançamento" : "Editar lançamento",
                        subtitle: kind == .despesa ? "Despesa"
                            : kind == .receita ? "Receita" : "Transferência",
                        eyebrow: "Lançamento",
                        icon: kind == .receita ? "arrow.down.left"
                            : "arrow.up.right",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    // Seletor sempre presente (inativo na
                    // transferência): o valor não muda de posição
                    // entre editar despesa, receita e transferência.
                    AppSegmentedControl(
                        selection: $kind,
                        options: [(.despesa, "Despesa"),
                                  (.receita, "Receita")])
                    .opacity(kind == .transferencia ? DS.disabledOpacity : 1)
                    .disabled(kind == .transferencia)
                    .accessibilityHidden(kind == .transferencia)

                    AmountCard(text: $amountText,
                               accent: kind == .despesa ? Theme.dangerText : Theme.accentText)

                    GroupedCard {
                        FieldRow(label: "Descrição",
                                 placeholder: kind == .despesa ? "Ex.: Mercado da semana" : "Ex.: Salário",
                                 text: $desc)
                        // Categoria sempre presente (inativa fora da
                        // despesa): Conta e Data não sobem ao trocar
                        // o tipo do lançamento.
                        FormRow(label: "Categoria") {
                            Picker("Categoria", selection: $category) {
                                ForEach(expenseCategories, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                        .opacity(kind == .despesa ? 1 : DS.disabledOpacity)
                        .disabled(kind != .despesa)
                        .accessibilityHidden(kind != .despesa)
                        FormRow(label: "Conta") {
                            Picker("Conta", selection: $accountID) {
                                Text("Sem conta").tag(UUID?.none)
                                ForEach(accounts) { account in
                                    Text(account.name).tag(UUID?.some(account.id))
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                        DateField(label: "Data", date: $date)
                    }

                    if editing != nil {
                        Button(role: .destructive) {
                            showingDeleteConfirm = true
                        } label: {
                            Label("Excluir lançamento", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .destructiveButton()
                        .accessibilityLabel("Excluir este lançamento")
                    }
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        .safeAreaInset(edge: .bottom) {
            SheetFooter(
                primaryTitle: editing != nil ? "Salvar alterações"
                    : kind == .despesa ? "Adicionar despesa"
                    : "Adicionar receita",
                primaryDisabled: amount <= 0,
                onCancel: { dismiss() },
                onPrimary: { save() })
        }
        .onAppear {
            if let editing, !loaded {
                loaded = true
                kind = editing.kind
                desc = editing.desc
                amountText = String(format: "%.2f", editing.amount)
                    .replacingOccurrences(of: ".", with: ",")
                category = editing.category
                date = editing.date
                accountID = editing.accountID
            } else if accountID == nil {
                accountID = accounts.first(where: \.isMain)?.id ?? accounts.first?.id
            }
        }
        .sheet(isPresented: $showingDeleteConfirm) {
            ConfirmSheet(
                title: "Excluir este lançamento?",
                message: "O valor sai do saldo e dos totais do mês. Não há como desfazer.",
                confirmTitle: "Excluir",
                onConfirm: {
                    if let editing { context.delete(editing) }
                    showingDeleteConfirm = false
                    dismiss()
                },
                onCancel: { showingDeleteConfirm = false })
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 460)
        #endif
    }

    private func save() {
        if let editing {
            editing.kindRaw = kind.rawValue
            editing.desc = desc.isEmpty
                ? (kind == .receita ? "Receita" : kind == .despesa ? "Despesa" : "Transferência")
                : desc
            editing.amount = amount
            if kind == .despesa { editing.category = category }
            editing.date = date
            editing.accountID = accountID
            dismiss()
            return
        }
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
    private var isValid: Bool {
        amount > 0 && fromID != nil && toID != nil && fromID != toID
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Transferir",
                        subtitle: "Entre suas contas",
                        eyebrow: "Contas", icon: "arrow.left.arrow.right",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    AmountCard(text: $amountText, accent: Theme.accentText)

                    GroupedCard {
                        FormRow(label: "De") {
                            Picker("De", selection: $fromID) {
                                Text("Selecionar").tag(UUID?.none)
                                ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                        HStack(spacing: DS.space3) {
                            Button {
                                let origin = fromID
                                fromID = toID
                                toID = origin
                            } label: {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(DS.iconFont)
                                    .foregroundStyle(Theme.accentText)
                                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                                    .background(Theme.surfaceFill, in: Circle())
                                    .overlay(Circle().strokeBorder(Theme.surfaceStroke,
                                                                   lineWidth: DS.hairline))
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Inverter contas de origem e destino")
                        }
                        .padding(.horizontal, DS.space4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        FormRow(label: "Para") {
                            Picker("Para", selection: $toID) {
                                Text("Selecionar").tag(UUID?.none)
                                ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                    }

                    // Linha reservada: o aviso não desloca o rodapé.
                    Text(fromID != nil && fromID == toID
                         ? "Escolha contas diferentes para origem e destino."
                         : " ")
                        .font(DS.caption)
                        .foregroundStyle(Theme.warningText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: DS.space4,
                               alignment: .leading)
                        .accessibilityHidden(!(fromID != nil && fromID == toID))
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        .safeAreaInset(edge: .bottom) {
            SheetFooter(primaryTitle: "Transferir",
                        primaryDisabled: !isValid,
                        onCancel: { dismiss() },
                        onPrimary: { save() })
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 340)
        #endif
    }

    private func save() {
        guard let fromID, let toID, fromID != toID else { return }
        context.insert(FinanceTransaction(
            kind: .transferencia, desc: "Transferência",
            amount: amount, category: "Transferência",
            accountID: fromID, toAccountID: toID))
        dismiss()
    }
}

/// Relatório simples do mês.
struct MonthReportView: View {
    @Environment(\.dismiss) private var dismiss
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
    private var balance: Double { income - expenses }
    private var byCategory: [(String, Double)] {
        Dictionary(grouping: monthTransactions.filter { $0.kind == .despesa }, by: \.category)
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }
    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        let name = formatter.monthSymbols[max(min(month, 12), 1) - 1].capitalized
        return "\(name) de \(year)"
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Relatório do mês",
                        subtitle: monthTitle,
                        eyebrow: "Resumo", icon: "doc.text") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    summaryCard
                    if !byCategory.isEmpty {
                        VStack(alignment: .leading, spacing: DS.space2) {
                            FormSectionLabel(text: "Despesas por categoria")
                            categoriesCard
                        }
                    }
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 480)
        #endif
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            VStack(alignment: .leading, spacing: DS.space2) {
                Eyebrow(text: "Saldo do mês")
                Text(money(balance, hidden: hideValues))
                    .valueStyle(large: true)
                    .foregroundStyle(balance >= 0 ? Color.primary : Theme.dangerText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Hairline()
            HStack(alignment: .top, spacing: DS.space4) {
                MetricColumn(label: "Receitas",
                             value: money(income, hidden: hideValues),
                             color: Theme.accentText)
                MetricColumn(label: "Despesas",
                             value: money(expenses, hidden: hideValues),
                             color: Theme.dangerText)
            }
        }
        .appCard()
        .elevation(.floating)
    }

    private var categoriesCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(byCategory.enumerated()), id: \.element.0) { index, item in
                if index > 0 { Hairline() }
                categoryRow(category: item.0, total: item.1)
            }
        }
        .appCard()
    }

    private func categoryRow(category: String, total: Double) -> some View {
        let share = expenses > 0 ? total / expenses * 100 : 0
        let fraction = byCategory.first.map { $0.1 > 0 ? total / $0.1 : 0 } ?? 0
        return VStack(alignment: .leading, spacing: DS.space3) {
            HStack(spacing: DS.space3) {
                Image(systemName: Theme.categoryIcon(category))
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.categoryColor(category))
                    .frame(width: 36, height: 36)
                    .background(Theme.categoryColor(category).opacity(0.14),
                                in: RoundedRectangle(cornerRadius: DS.radiusS,
                                                     style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(category)
                        .itemTitleStyle()
                        .lineLimit(1)
                    Text("\(share.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))% das despesas")
                        .captionStyle()
                }
                Spacer(minLength: DS.space2)
                Text(money(total, hidden: hideValues))
                    .itemTitleStyle()
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            ThinProgressBar(fraction: fraction,
                            color: Theme.categoryColor(category))
        }
        .padding(.vertical, DS.space3)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Componentes locais da tela

/// Valor em destaque: o número é o centro do formulário.
private struct AmountCard: View {
    @Binding var text: String
    let accent: Color
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: DS.space2) {
            Text("VALOR")
                .font(DS.chip)
                .tracking(0.8)
                .foregroundStyle(Theme.secondaryText)
            HStack(alignment: .firstTextBaseline, spacing: DS.space2) {
                Spacer(minLength: 0)
                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(accent)
                TextField("0,00", text: $text)
                    .font(DS.valueLarge)
                    .monospacedDigit()
                    .multilineTextAlignment(.leading)
                    .frame(width: 200)
                    .focused($focused)
                    .accessibilityLabel("Valor em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
        .appCard()
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous)
                .strokeBorder(focused ? Theme.vividGreen : Color.clear, lineWidth: DS.focusRing)
        )
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}

