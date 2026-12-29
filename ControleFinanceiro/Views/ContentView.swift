import SwiftUI
import SwiftData

enum AppTab: String, CaseIterable, Identifiable {
    case overview = "Visão geral"
    case accounts = "Contas"
    case card = "Cartão"
    case expenses = "Despesas"
    case fixed = "Fixas"
    case investments = "Investir"
    case loans = "Dívidas"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .overview: return "house.fill"
        case .accounts: return "building.columns.fill"
        case .card: return "creditcard.fill"
        case .expenses: return "chart.pie.fill"
        case .fixed: return "calendar.badge.clock"
        case .investments: return "chart.line.uptrend.xyaxis"
        case .loans: return "doc.text.fill"
        }
    }
}

struct ContentView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("appearance") private var appearance = "system" // system | light | dark
    @State private var selection: AppTab = .overview
    @State private var showingNewTransaction = false

    var body: some View {
        Group {
            if sizeClass == .compact {
                // iPhone: TabView padrão — no iOS 26 a tab bar já é
                // flutuante em Liquid Glass automaticamente.
                TabView(selection: $selection) {
                    ForEach(AppTab.allCases) { tab in
                        NavigationStack { screen(for: tab) }
                            .tabItem { Label(tab.rawValue, systemImage: tab.icon) }
                            .tag(tab)
                    }
                }
            } else {
                // iPad/Mac: barra lateral
                NavigationSplitView {
                    List(AppTab.allCases, selection: Binding(
                        get: { selection as AppTab? },
                        set: { if let value = $0 { selection = value } }
                    )) { tab in
                        Label(tab.rawValue, systemImage: tab.icon).tag(tab)
                    }
                    .navigationTitle("Controle Financeiro")
                    #if os(macOS)
                    .navigationSplitViewColumnWidth(min: 200, ideal: 230)
                    #endif
                } detail: {
                    NavigationStack { screen(for: selection) }
                }
            }
        }
        .tint(Theme.deepGreen)
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
        .overlay(alignment: .bottomTrailing) {
            // Botão flutuante + com vidro interativo (Liquid Glass no 26+)
            Button {
                showingNewTransaction = true
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
            }
            .glassPill(tinted: true)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .padding(.trailing, 20)
            .padding(.bottom, sizeClass == .compact ? 84 : 24)
            .accessibilityLabel("Novo lançamento")
        }
        .sheet(isPresented: $showingNewTransaction) {
            TransactionFormView()
        }
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .overview: OverviewView()
        case .accounts: AccountsView()
        case .card: CardView()
        case .expenses: ExpensesView()
        case .fixed: FixedBillsView()
        case .investments: InvestmentsView()
        case .loans: LoansView()
        }
    }
}

/// Toolbar padrão das telas: ocultar valores + tema.
/// No iOS/macOS 26 a toolbar adota Liquid Glass automaticamente.
struct AppToolbar: ToolbarContent {
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("appearance") private var appearance = "system"
    @State private var showingSettings = false

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .accessibilityLabel("Configurações")
            .sheet(isPresented: $showingSettings) { SettingsView() }
            Button {
                hideValues.toggle()
            } label: {
                Image(systemName: hideValues ? "eye.slash.fill" : "eye.fill")
            }
            .accessibilityLabel(hideValues ? "Mostrar valores" : "Ocultar valores")

            Menu {
                Picker("Tema", selection: $appearance) {
                    Label("Sistema", systemImage: "circle.lefthalf.filled").tag("system")
                    Label("Claro", systemImage: "sun.max.fill").tag("light")
                    Label("Escuro", systemImage: "moon.fill").tag("dark")
                }
            } label: {
                Image(systemName: "moon.fill")
            }
            .accessibilityLabel("Tema")
        }
    }
}

/// Estado vazio amigável.
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(Theme.vividGreen)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .glassCard()
    }
}
