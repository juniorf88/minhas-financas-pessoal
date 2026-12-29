import SwiftUI
import SwiftData

struct AccountsView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @State private var editing: Account?
    @State private var showingNew = false

    private var total: Double {
        accounts.reduce(0) { $0 + Calc.balance(of: $1, transactions: transactions) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Contas").font(.title2.weight(.bold))
                        Text("Total em contas: \(money(total, hidden: hideValues))")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { showingNew = true } label: {
                        Label("Nova conta", systemImage: "plus")
                    }
                    .primaryButton()
                }

                if accounts.isEmpty {
                    EmptyStateView(icon: "building.columns",
                                   title: "Nenhuma conta ainda",
                                   message: "Cadastre suas contas (corrente, poupança, dinheiro) com o saldo inicial.")
                } else {
                    ForEach(accounts) { account in
                        accountCard(account)
                    }
                    Button { showingNew = true } label: {
                        Label("Adicionar conta", systemImage: "plus.circle")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .secondaryButton()
                }

                Label("O saldo é o saldo inicial mais entradas, menos saídas e transferências.",
                      systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Contas")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { AccountFormView(account: nil) }
        .sheet(item: $editing) { account in AccountFormView(account: account) }
    }

    private func accountCard(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(Theme.vividGreen).frame(width: 10, height: 10)
                Text(account.name).font(.headline)
                Text(account.type.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Theme.vividGreen.opacity(0.16), in: Capsule())
                if account.isMain {
                    Label("Principal", systemImage: "star.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.deepGreen.opacity(0.16), in: Capsule())
                }
                Spacer()
                Text(money(Calc.balance(of: account, transactions: transactions), hidden: hideValues))
                    .font(.headline)
                Menu {
                    Button("Editar", systemImage: "pencil") { editing = account }
                    if !account.isMain {
                        Button("Tornar principal", systemImage: "star") {
                            for a in accounts { a.isMain = (a.id == account.id) }
                        }
                    }
                    Button("Excluir", systemImage: "trash", role: .destructive) {
                        context.delete(account)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            Text("Saldo inicial \(money(account.initialBalance, hidden: hideValues)) · Entradas \(money(Calc.entries(of: account, transactions: transactions), hidden: hideValues)) · Saídas \(money(Calc.exits(of: account, transactions: transactions), hidden: hideValues))")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .glassCard()
    }
}

struct AccountFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var accounts: [Account]
    let account: Account?

    @State private var name = ""
    @State private var type: AccountType = .corrente
    @State private var balanceText = ""
    @State private var isMain = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome (ex.: Itaú, Carteira)", text: $name)
                Picker("Tipo", selection: $type) {
                    ForEach(AccountType.allCases) { Text($0.rawValue).tag($0) }
                }
                TextField("Saldo inicial (R$)", text: $balanceText)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Toggle("Conta principal", isOn: $isMain)
            }
            .navigationTitle(account == nil ? "Nova conta" : "Editar conta")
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
                if let account {
                    name = account.name
                    type = account.type
                    balanceText = String(account.initialBalance).replacingOccurrences(of: ".", with: ",")
                    isMain = account.isMain
                } else if accounts.isEmpty {
                    isMain = true
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }

    private func save() {
        let balance = Double(balanceText.replacingOccurrences(of: ",", with: ".")) ?? 0
        if isMain {
            for a in accounts where a.id != account?.id { a.isMain = false }
        }
        if let account {
            account.name = name
            account.typeRaw = type.rawValue
            account.initialBalance = balance
            account.isMain = isMain
        } else {
            context.insert(Account(name: name, type: type, initialBalance: balance, isMain: isMain))
        }
        dismiss()
    }
}
