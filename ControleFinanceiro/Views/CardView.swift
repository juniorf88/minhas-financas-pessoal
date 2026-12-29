import SwiftUI
import SwiftData

struct CardView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query private var configs: [CardConfig]
    @Query(sort: \CardPurchase.purchaseDate, order: .reverse) private var purchases: [CardPurchase]
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var showingConfig = false
    @State private var showingNewPurchase = false
    @State private var showingPay = false

    private var config: CardConfig? { configs.first }
    private var invoice: Double { Calc.currentInvoice(purchases: purchases) }
    private var committed: Double { Calc.cardCommitted(purchases: purchases) }
    private var availableLimit: Double {
        guard let config else { return 0 }
        return max(config.limit - committed, 0)
    }
    private var limitUsage: Double {
        guard let config, config.limit > 0 else { return 0 }
        return min(committed / config.limit, 1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cartão").font(.title2.weight(.bold))
                    Text("Fatura e limite do seu cartão de crédito")
                        .foregroundStyle(.secondary)
                }

                if let config {
                    cardVisual(config)
                    GlassGroup(spacing: 12) {
                        HStack(spacing: 12) {
                            Button { showingConfig = true } label: {
                                Label("Configurar", systemImage: "gearshape")
                                    .frame(maxWidth: .infinity)
                            }
                            .secondaryButton()
                            Button { showingPay = true } label: {
                                Label("Pagar fatura", systemImage: "checkmark.circle")
                                    .frame(maxWidth: .infinity)
                            }
                            .primaryButton()
                            .disabled(invoice <= 0)
                        }
                    }
                } else {
                    EmptyStateView(icon: "creditcard",
                                   title: "Configure seu cartão",
                                   message: "Informe nome, limite, dia de fechamento e vencimento para acompanhar a fatura.")
                    Button { showingConfig = true } label: {
                        Label("Configurar cartão", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryButton()
                }

                HStack {
                    Text("Compras parceladas").font(.headline)
                    Spacer()
                    Button { showingNewPurchase = true } label: {
                        Label("Nova compra", systemImage: "plus")
                    }
                    .secondaryButton()
                }

                if purchases.isEmpty {
                    EmptyStateView(icon: "creditcard",
                                   title: "Nenhuma compra parcelada",
                                   message: "Cadastre uma compra no cartão para acompanhar as parcelas mês a mês.")
                } else {
                    ForEach(purchases) { purchase in
                        purchaseRow(purchase)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Cartão")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingConfig) { CardConfigFormView(config: config) }
        .sheet(isPresented: $showingNewPurchase) { CardPurchaseFormView() }
        .sheet(isPresented: $showingPay) {
            PayInvoiceView(invoice: invoice, purchases: purchases, accounts: accounts)
        }
    }

    private func cardVisual(_ config: CardConfig) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "creditcard.fill")
                Spacer()
                Text(config.name)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.white.opacity(0.22), in: Capsule())
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Fatura atual").font(.subheadline).opacity(0.85)
                Text(money(invoice, hidden: hideValues))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
            }
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: limitUsage)
                    .tint(.white)
                HStack {
                    Text("Limite disponível: \(money(availableLimit, hidden: hideValues))")
                    Spacer()
                    Text("Limite: \(money(config.limit, hidden: hideValues))")
                }
                .font(.caption).opacity(0.9)
            }
            Text("Fecha dia \(config.closingDay) · Vencimento dia \(config.dueDay)")
                .font(.subheadline).opacity(0.9)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(colors: [Theme.graphite, Theme.deepGreen],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: Theme.graphite.opacity(0.35), radius: 14, y: 6)
    }

    private func purchaseRow(_ purchase: CardPurchase) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "bag.fill")
                .foregroundStyle(Theme.deepGreen)
                .frame(width: 40, height: 40)
                .background(Theme.vividGreen.opacity(0.16),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(purchase.desc).fontWeight(.medium)
                Text(purchase.isFinished
                     ? "Quitado · \(purchase.installments)x de \(money(purchase.installmentValue, hidden: hideValues))"
                     : "Parcela \(purchase.paidInstallments + 1) de \(purchase.installments) · \(money(purchase.installmentValue, hidden: hideValues))/mês")
                    .font(.caption).foregroundStyle(.secondary)
                ProgressView(value: Double(purchase.paidInstallments),
                             total: Double(max(purchase.installments, 1)))
                    .tint(Theme.vividGreen)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(money(purchase.totalAmount, hidden: hideValues)).fontWeight(.semibold)
                Text(purchase.purchaseDate.shortText)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Menu {
                Button("Excluir", systemImage: "trash", role: .destructive) {
                    context.delete(purchase)
                }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .padding(14)
        .glassCard()
    }
}

struct CardConfigFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let config: CardConfig?
    @State private var name = ""
    @State private var limitText = ""
    @State private var closingDay = 17
    @State private var dueDay = 24

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome do cartão (ex.: Nubank, Itaú)", text: $name)
                TextField("Limite (R$)", text: $limitText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Stepper("Fecha dia \(closingDay)", value: $closingDay, in: 1...31)
                Stepper("Vencimento dia \(dueDay)", value: $dueDay, in: 1...31)
            }
            .navigationTitle("Configurar cartão")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        let limit = Double(limitText.replacingOccurrences(of: ",", with: ".")) ?? 0
                        if let config {
                            config.name = name.isEmpty ? "Cartão" : name
                            config.limit = limit
                            config.closingDay = closingDay
                            config.dueDay = dueDay
                        } else {
                            context.insert(CardConfig(name: name.isEmpty ? "Cartão" : name,
                                                      limit: limit,
                                                      closingDay: closingDay, dueDay: dueDay))
                        }
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let config {
                    name = config.name
                    limitText = String(config.limit).replacingOccurrences(of: ".", with: ",")
                    closingDay = config.closingDay
                    dueDay = config.dueDay
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
}

struct CardPurchaseFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var desc = ""
    @State private var amountText = ""
    @State private var installments = 1
    @State private var date = Date()

    private var amount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Descrição da compra", text: $desc)
                TextField("Valor total (R$)", text: $amountText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Stepper("Parcelas: \(installments)x", value: $installments, in: 1...48)
                if amount > 0 {
                    LabeledContent("Valor da parcela",
                                   value: money(amount / Double(installments), hidden: false))
                }
                DatePicker("Data da compra", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Nova compra no cartão")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        context.insert(CardPurchase(
                            desc: desc.isEmpty ? "Compra no cartão" : desc,
                            totalAmount: amount, installments: installments,
                            purchaseDate: date))
                        dismiss()
                    }
                    .disabled(amount <= 0)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 400)
        #endif
    }
}

struct PayInvoiceView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let invoice: Double
    let purchases: [CardPurchase]
    let accounts: [Account]
    @State private var accountID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Fatura atual", value: money(invoice, hidden: false))
                Picker("Pagar com a conta", selection: $accountID) {
                    Text("Sem conta").tag(UUID?.none)
                    ForEach(accounts) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                Text("Ao confirmar, uma parcela de cada compra ativa é marcada como paga e o valor sai da conta escolhida.")
                    .font(.caption).foregroundStyle(.secondary)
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
                            kind: .despesa, desc: "Pagamento de fatura do cartão",
                            amount: invoice, category: "Dívidas", accountID: accountID))
                        dismiss()
                    }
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
