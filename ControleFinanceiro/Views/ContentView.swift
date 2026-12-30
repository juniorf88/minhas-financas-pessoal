import SwiftUI
import SwiftData

enum AppTab: String, CaseIterable, Identifiable {
    case overview = "Visão geral"
    case accounts = "Contas"
    case card = "Cartões"
    case expenses = "Despesas"
    case fixed = "Fixas"
    case investments = "Investimentos"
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
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("appearance") private var appearance = "system" // system | light | dark
    @AppStorage("userName") private var userName = ""
    @State private var selection: AppTab = .overview
    @State private var showingNewTransaction = false
    @State private var showingSettings = false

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
                // iPad/Mac: barra lateral no estilo do mockup —
                // marca com árvore no topo, navegação com seleção
                // em pílula escura e barra verde à esquerda, usuário
                // e ajustes no rodapé.
                NavigationSplitView {
                    VStack(alignment: .leading, spacing: DS.space2) {
                        HStack(spacing: DS.space3) {
                            Image(systemName: "tree.fill")
                                .font(DS.iconFontL)
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(
                                    LinearGradient(colors: [Theme.deepGreen, Theme.graphite],
                                                   startPoint: .topLeading,
                                                   endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                         style: .continuous))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: DS.space1) {
                                Text("Controle")
                                    .font(Font.system(size: 20, weight: .bold))
                                    .lineLimit(1)
                                Text("Financeiro")
                                    .font(DS.caption)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.bottom, DS.space4)

                        ForEach(AppTab.allCases) { tab in
                            sidebarItem(tab)
                        }

                        Spacer(minLength: DS.space4)
                        RowDivider()
                        HStack(spacing: DS.space3) {
                            ProfileAvatarView(size: 40)
                            VStack(alignment: .leading, spacing: DS.space1) {
                                Text(userName.isEmpty ? "Perfil" : userName)
                                    .font(DS.secondary.weight(.semibold))
                                    .lineLimit(1)
                                Text("Finanças pessoais")
                                    .font(DS.caption)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: DS.space2)
                            Button {
                                showingSettings = true
                            } label: {
                                Image(systemName: "gearshape")
                                    .font(DS.iconFont)
                                    .foregroundStyle(Theme.secondaryText)
                                    .frame(width: DS.iconButtonSize,
                                           height: DS.iconButtonSize)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Configurações")
                        }
                    }
                    .padding(DS.space4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .topLeading)
                    .background(colorScheme == .dark
                                ? Theme.trueBlack : Theme.sand)
                    .sheet(isPresented: $showingSettings) { SettingsView() }
                    #if os(macOS)
                    .navigationSplitViewColumnWidth(min: 220, ideal: 252)
                    #endif
                } detail: {
                    NavigationStack { screen(for: selection) }
                }
            }
        }
        .tint(Theme.accentText)
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
        .overlay(alignment: .bottomTrailing) {
            // Botão flutuante +: gradiente verde profundo → grafite.
            // Na Visão geral ele some: o cabeçalho já tem o botão
            // "Nova transação" (sem ação duplicada, como no mockup).
            if selection != .overview {
            Button {
                showingNewTransaction = true
            } label: {
                Image(systemName: "plus")
                    .font(Font.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: DS.fabSize, height: DS.fabSize)
                    .background(
                        LinearGradient(colors: [Theme.deepGreen, Theme.graphite],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing),
                        in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.20),
                                                   lineWidth: DS.hairline))
            }
            .buttonStyle(.plain)
            .elevation(.floating)
            .padding(.trailing, DS.space4)
            .padding(.bottom, sizeClass == .compact ? 84 : DS.space6)
            .accessibilityLabel("Adicionar lançamento")
            }
        }
        .sheet(isPresented: $showingNewTransaction) {
            TransactionFormView()
        }
        // Assinaturas do cartão: cobrança do mês gerada ao abrir
        // o app e ao voltar para ele (virada de mês incluída).
        // Idempotente, sem duplicar.
        .onAppear { SubscriptionService.generateCurrentMonth(context: context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                SubscriptionService.generateCurrentMonth(context: context)
            }
        }
    }

    /// Item da barra lateral: ícone semibold, seleção em pílula
    /// com barra verde vivo à esquerda (acento fino do mockup).
    private func sidebarItem(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            selection = tab
        } label: {
            HStack(spacing: DS.space3) {
                Image(systemName: tab.icon)
                    .font(DS.iconFont)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(tab.rawValue)
                    .font(isSelected
                          ? DS.secondary.weight(.bold)
                          : DS.secondary.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.space3)
            .frame(minHeight: 44)
            .foregroundStyle(isSelected ? Color.primary : Theme.secondaryText)
            .background(isSelected
                        ? (colorScheme == .dark
                           ? Color.white.opacity(0.10)
                           : Theme.deepGreen.opacity(0.12))
                        : Color.clear,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(alignment: .leading) {
                if isSelected {
                    RoundedRectangle(cornerRadius: DS.radiusXS,
                                     style: .continuous)
                        .fill(Theme.vividGreen)
                        .frame(width: 4, height: 24)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .overview: OverviewView(navigate: { selection = $0 })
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
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingSettings = false

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape.fill").font(DS.iconFont)
            }
            .accessibilityLabel("Configurações")
            .sheet(isPresented: $showingSettings) { SettingsView() }
            Button {
                hideValues.toggle()
            } label: {
                Image(systemName: hideValues ? "eye.slash.fill" : "eye.fill").font(DS.iconFont)
            }
            .accessibilityLabel(hideValues ? "Mostrar valores" : "Ocultar valores")

            // Toggle direto de 1 toque (claro <-> escuro), sem menu.
            // A opção "Sistema" continua nas Configurações.
            Button {
                appearance = colorScheme == .dark ? "light" : "dark"
            } label: {
                Image(systemName: colorScheme == .dark ? "sun.max.fill" : "moon.fill").font(DS.iconFont)
            }
            .accessibilityLabel(colorScheme == .dark
                                ? "Tema claro"
                                : "Tema escuro")
        }
    }
}

/// Estado vazio: ícone em tile, título, detalhe e ação opcional.
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: DS.space4) {
            Image(systemName: icon)
                .font(Font.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(width: 64, height: 64)
                .background(colorScheme == .dark
                            ? Theme.accentText.opacity(0.16)
                            : Theme.deepGreen.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: DS.radiusL,
                                                 style: .continuous))
                .accessibilityHidden(true)
            VStack(spacing: DS.space2) {
                Text(title)
                    .font(Font.system(size: 20, weight: .bold))
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(DS.bodyLineSpacing)
                    .frame(maxWidth: 420)
            }
            if let actionTitle, let action {
                Button(actionTitle) { action() }
                    .primaryButton()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(DS.space8)
        .glassCard()
    }
}
