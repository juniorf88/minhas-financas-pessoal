import SwiftUI
import SwiftData

enum AppTab: String, CaseIterable, Identifiable {
    case overview = "Visão geral"
    case accounts = "Contas"
    case card = "Cartões"
    case expenses = "Extrato"
    /// Sem item próprio na navegação: Extrato e Fixas vivem na
    /// mesma tela, com seletor segmentado. O caso fica só para a
    /// Visão geral, que navega pelo destino `.fixed`; a ContentView
    /// traduz o destino para Extrato já na seção Fixas.
    case fixed = "Fixas"
    case investments = "Investimentos"
    case loans = "Dívidas"
    /// Sem tela própria: Ajuda e Configurações abrem o painel
    /// lateral (folha no iPhone) e nunca viram `selection`.
    /// Os casos ficam como destino de navegação e fonte única
    /// de rótulo e ícone do painel.
    case help = "Ajuda"
    case settings = "Configurações"

    var id: String { rawValue }
    /// Telas reais da navegação, na ordem da barra lateral e
    /// das abas do iPhone. Fixas vive dentro de Extrato;
    /// Ajuda e Configurações vivem no painel lateral.
    static var mainTabs: [AppTab] {
        [.overview, .accounts, .card, .expenses, .investments, .loans]
    }
    var icon: String {
        switch self {
        // Ícones do mockup aprovado, um por item da barra lateral.
        case .overview: return "chart.bar.fill"
        case .accounts: return "wallet.pass.fill"
        case .card: return "creditcard"
        case .expenses: return "list.bullet.rectangle"
        case .fixed: return "repeat"
        case .investments: return "chart.line.uptrend.xyaxis"
        case .loans: return "clock"
        case .help: return "questionmark.circle"
        case .settings: return "gearshape"
        }
    }
}

/// Painel lateral de Ajuda e Configurações: estado separado da
/// seleção de tela. No iPad/Mac surge como segunda barra ao lado
/// da principal, sem troca da tela atual; no iPhone o mesmo
/// estado apresenta a folha com o mesmo conteúdo.
enum SidePanel: String, Identifiable, Equatable {
    case settings
    case help

    var id: String { rawValue }
    /// Rótulo e ícone vêm do destino, sem cópia.
    var tab: AppTab { self == .settings ? .settings : .help }
    var title: String { tab.rawValue }
    var icon: String { tab.icon }
    var eyebrow: String { self == .settings ? "Ajustes" : "Suporte" }
    var subtitle: String {
        self == .settings
            ? "Perfil, acesso e dados neste aparelho."
            : "Feedback e respostas sobre o app."
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance") private var appearance = "system" // system | light | dark
    /// Tela atual. Só recebe telas reais (`AppTab.mainTabs`);
    /// Ajuda e Configurações nunca entram aqui.
    @State private var selection: AppTab = .overview
    /// Painel aberto ao lado da barra principal (folha no
    /// iPhone). Nil = fechado. Troca entre Ajuda e
    /// Configurações troca o painel, sem troca de tela.
    @State private var sidePanel: SidePanel?
    /// Seção ativa da tela unificada Extrato/Fixas. Fica aqui para
    /// a Visão geral abrir direto em Fixas e para a escolha valer
    /// nas trocas de aba.
    @State private var expensesSection: ExpensesSection = .extrato
    /// Tópico ativo do painel de Ajuda.
    @State private var helpTopic: HelpTopic = .feedback
    @State private var hoveredTab: AppTab?

    var body: some View {
        Group {
            if sizeClass == .compact {
                // iPhone: TabView padrão — no iOS 26 a tab bar já é
                // flutuante em Liquid Glass automaticamente. Só
                // telas reais têm aba; Ajuda e Configurações sem
                // aba própria: dois botões na barra de navegação
                // (um único lugar, neste laço) abrem a folha com o
                // mesmo conteúdo do painel do iPad/Mac.
                TabView(selection: $selection) {
                    ForEach(AppTab.mainTabs) { tab in
                        NavigationStack {
                            screen(for: tab)
                                .toolbar {
                                    ToolbarItemGroup(placement: .primaryAction) {
                                        panelButton(.help)
                                        panelButton(.settings)
                                    }
                                }
                        }
                        .tabItem { Label(tab.rawValue, systemImage: tab.icon) }
                        .tag(tab)
                    }
                }
                .sheet(item: $sidePanel) { panel in
                    panelSheet(panel)
                }
            } else {
                // iPad/Mac: barra lateral do mockup aprovado —
                // marca com folha no topo, navegação em cápsula,
                // Ajuda abaixo de Dívidas e Configurações no
                // rodapé (pedidos do Junior). Ajuda e
                // Configurações abrem a segunda barra lateral;
                // a tela atual continua a mesma.
                NavigationSplitView {
                    VStack(alignment: .leading, spacing: DS.space2) {
                        HStack(spacing: DS.space3) {
                            // Marca exata do mockup aprovado:
                            // quadrado verde vivo com folha,
                            // "Finanças / Controle pessoal".
                            Image(systemName: "leaf.fill")
                                .font(DS.iconFontXL)
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Theme.vividGreen,
                                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                                 style: .continuous))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: DS.space1) {
                                Text("Finanças")
                                    .font(Font.system(size: 17, weight: .heavy))
                                    .tracking(-0.3)
                                    .lineLimit(1)
                                Text("Controle pessoal")
                                    .font(DS.caption)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.bottom, DS.space4)

                        ForEach(AppTab.mainTabs) { tab in
                            sidebarItem(tab, isActive: selection == tab) {
                                navigate(to: tab)
                            }
                        }
                        // Ajuda abaixo de Dívidas: abre/fecha o
                        // painel, sem virar seleção de tela.
                        sidebarItem(.help, isActive: sidePanel == .help,
                                    isPanel: true) {
                            togglePanel(.help)
                        }
                        Spacer(minLength: DS.space4)
                        // Rodapé da sidebar: Configurações no lugar
                        // do card do mês (pedido do Junior) — um
                        // acesso só, no padrão dos itens da barra.
                        // Sem folha: abre/fecha a segunda barra
                        // lateral no detalhe.
                        sidebarItem(.settings,
                                    isActive: sidePanel == .settings,
                                    isPanel: true) {
                            togglePanel(.settings)
                        }
                    }
                    .padding(DS.space4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .topLeading)
                    .background(Theme.screenBackground)
                    #if os(macOS)
                    .navigationSplitViewColumnWidth(min: 240, ideal: 272, max: 300)
                    #endif
                } detail: {
                    NavigationStack { detailScreen }
                }
                #if os(macOS)
                // Sem título duplicado na barra da janela (só o
                // breadcrumb, como no mockup) e sem botão de
                // recolher a barra lateral.
                .modifier(RemoveWindowTitle())
                #endif
            }
        }
        .tint(Theme.accentText)
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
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

    /// Troca de destino única da navegação. O destino antigo
    /// `.fixed` (Visão geral) cai na tela unificada, seção Fixas.
    /// Ajuda e Configurações não trocam de tela: alternam o
    /// painel lateral (folha no iPhone).
    private func navigate(to tab: AppTab) {
        switch tab {
        case .fixed:
            withAnimation(.snappy) {
                expensesSection = .fixas
                selection = .expenses
            }
        case .help:
            togglePanel(.help)
        case .settings:
            togglePanel(.settings)
        default:
            withAnimation(.snappy) { selection = tab }
        }
    }

    /// Clique no item do painel já aberto fecha; clique no outro
    /// troca o painel. A tela atual não muda em nenhum caso.
    private func togglePanel(_ panel: SidePanel) {
        withAnimation(.snappy) {
            sidePanel = sidePanel == panel ? nil : panel
        }
    }

    private func closePanel() {
        withAnimation(.snappy) { sidePanel = nil }
    }

    /// Botão de Ajuda/Configurações da barra de navegação do
    /// iPhone: abre a folha com o conteúdo do painel.
    private func panelButton(_ panel: SidePanel) -> some View {
        Button {
            sidePanel = panel
        } label: {
            Label(panel.title, systemImage: panel.icon)
        }
        .accessibilityLabel(panel.title)
    }

    /// Item da barra lateral no mockup: cápsula escura com borda
    /// verde fina quando ativo, ícone em verde vivo e texto branco;
    /// hover acende o fundo, troca de item anima. `isActive` é a
    /// tela atual nos itens de tela e o painel aberto nos itens
    /// de painel (`isPanel`), que ganham chevron de abre/fecha e
    /// nunca viram seleção de tela.
    private func sidebarItem(_ tab: AppTab, isActive: Bool,
                             isPanel: Bool = false,
                             action: @escaping () -> Void) -> some View {
        let isHovered = hoveredTab == tab
        return Button(action: action) {
            HStack(spacing: DS.space3) {
                Image(systemName: tab.icon)
                    .font(DS.iconFont)
                    .foregroundStyle(isActive || isHovered
                                     ? Theme.accentText
                                     : Theme.secondaryText)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                Text(tab.rawValue)
                    .font(isActive
                          ? DS.secondary.weight(.bold)
                          : DS.secondary.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
                // Coluna do chevron reservada em todos os itens:
                // o texto trunca no mesmo ponto com ou sem painel.
                Group {
                    if isPanel {
                        Image(systemName: isActive
                              ? "chevron.left" : "chevron.right")
                            .font(DS.iconFontS)
                            .foregroundStyle(isActive
                                             ? Theme.accentText
                                             : Theme.secondaryText)
                    }
                }
                .frame(width: DS.space4)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.space3)
            .frame(height: DS.buttonHeight)
            .foregroundStyle(isActive ? Color.primary
                             : Theme.secondaryText)
            .background(isActive
                        ? (colorScheme == .dark
                           ? Theme.darkCard
                           : Theme.deepGreen.opacity(0.10))
                        : (isHovered ? Theme.surfaceFill : Color.clear),
                        in: RoundedRectangle(cornerRadius: DS.radiusL,
                                             style: .continuous))
            .overlay {
                if isActive {
                    RoundedRectangle(cornerRadius: DS.radiusL,
                                     style: .continuous)
                        .strokeBorder(Theme.vividGreen.opacity(0.45),
                                      lineWidth: DS.hairline)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusL,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(.easeInOut(duration: 0.18), value: isHovered)
        .animation(.snappy, value: isActive)
        .onHover { hoveredTab = $0 ? tab : nil }
        .accessibilityLabel(tab.rawValue)
        .accessibilityValue(isPanel ? (isActive ? "Painel aberto"
                                      : "Painel fechado") : "")
        .accessibilityAddTraits(!isPanel && isActive
                                ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Detalhe do iPad/Mac e segunda barra lateral

    /// Detalhe do iPad/Mac: a tela atual sempre à direita e, com
    /// painel aberto, a segunda barra lateral entre a principal
    /// e a tela. Abrir, fechar ou trocar o painel não troca a
    /// tela; trocar de tela não fecha o painel.
    private var detailScreen: some View {
        HStack(spacing: 0) {
            if let sidePanel {
                panelView(sidePanel)
                    .frame(width: 300)
                    .overlay(alignment: .trailing) {
                        Rectangle()
                            .fill(Theme.surfaceStroke)
                            .frame(width: DS.hairline)
                            .accessibilityHidden(true)
                    }
                    .transition(.move(edge: .leading)
                        .combined(with: .opacity))
            }
            screen(for: selection)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(.snappy, value: sidePanel)
    }

    /// Painel de Ajuda/Configurações: cabeçalho fixo com título
    /// e botão de fechar, conteúdo rolável abaixo e fundo
    /// `Theme.screenBackground`, igual ao da barra principal.
    /// O mesmo painel vira folha no iPhone (panelSheet).
    private func panelView(_ panel: SidePanel) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: DS.space3) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Eyebrow(text: panel.eyebrow)
                    Text(panel.title)
                        .font(Font.system(size: 20, weight: .bold))
                        .lineLimit(1)
                    Text(panel.subtitle)
                        .font(DS.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(2)
                        // Duas linhas reservadas: Ajuda e
                        // Configurações têm o mesmo cabeçalho.
                        .frame(height: 32, alignment: .topLeading)
                }
                Spacer(minLength: DS.space2)
                Button { closePanel() } label: {
                    Image(systemName: "xmark")
                        .font(DS.iconFont)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: DS.iconButtonSize,
                               height: DS.iconButtonSize)
                        .background(Theme.surfaceFill, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.surfaceStroke,
                                                       lineWidth: DS.hairline))
                        .contentShape(Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Fechar \(panel.title)")
            }
            .padding(DS.space4)
            Hairline()
            switch panel {
            case .settings:
                // Opções atuais, roláveis dentro do painel.
                SettingsView(embedded: true)
            case .help:
                helpPanelContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: .topLeading)
        .background(Theme.screenBackground)
    }

    /// Conteúdo do painel de Ajuda: lista de tópicos e, abaixo
    /// dela, o conteúdo do tópico ativo — tudo dentro do painel,
    /// sem troca da tela principal.
    private var helpPanelContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space4) {
                HelpTopicList(selection: $helpTopic)
                HelpTopicContent(topic: helpTopic)
            }
            .padding(DS.space4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(.snappy, value: helpTopic)
    }

    /// Folha do iPhone com o mesmo conteúdo do painel.
    /// Configurações usa o modo folha próprio do SettingsView
    /// (cabeçalho e fechar inclusos); Ajuda usa o painel como
    /// está, com o X a fechar a folha.
    @ViewBuilder
    private func panelSheet(_ panel: SidePanel) -> some View {
        switch panel {
        case .settings:
            SettingsView()
        case .help:
            panelView(.help)
                .sheetSurface()
        }
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .overview: OverviewView(navigate: { navigate(to: $0) })
        case .accounts: AccountsView()
        case .card: CardView()
        // Tela unificada: Extrato e Fixas com seletor segmentado.
        // `.fixed` não recebe seleção (navigate traduz o destino);
        // o caso fica só para a exaustão do switch.
        case .expenses, .fixed: ExpensesView(section: $expensesSection)
        case .investments: InvestmentsView()
        case .loans: LoansView()
        // Sem tela própria: navigate abre o painel. Os casos
        // ficam só para a exaustão do switch e nunca recebem
        // seleção.
        case .help, .settings: EmptyView()
        }
    }
}

// MARK: - Ajuda

/// Tópicos do painel de Ajuda. Para publicar um tópico
/// novo: caso novo aqui, linha na lista e conteúdo no
/// HelpTopicContent — a estrutura já comporta o acréscimo.
enum HelpTopic: String, CaseIterable, Identifiable {
    case feedback = "Enviar feedback"
    case faq = "Perguntas frequentes"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .feedback: return "envelope"
        case .faq: return "questionmark.circle"
        }
    }
    var detail: String {
        switch self {
        case .feedback: return "E-mail direto para o desenvolvedor"
        case .faq: return "Respostas sobre o uso do app"
        }
    }
}

/// Tópicos da Ajuda dentro do painel (folha no iPhone). O
/// cabeçalho é do painel; aqui ficam só as opções, com o
/// conteúdo do tópico ativo logo abaixo na mesma rolagem.
struct HelpTopicList: View {
    @Binding var selection: HelpTopic
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredTopic: HelpTopic?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            ForEach(HelpTopic.allCases) { topic in
                topicRow(topic)
            }
        }
    }

    private func topicRow(_ topic: HelpTopic) -> some View {
        let isSelected = selection == topic
        let isHovered = hoveredTopic == topic
        return Button {
            withAnimation(.snappy) { selection = topic }
        } label: {
            HStack(spacing: DS.space3) {
                Image(systemName: topic.icon)
                    .font(DS.iconFont)
                    .foregroundStyle(isSelected || isHovered
                                     ? Theme.accentText
                                     : Theme.secondaryText)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(topic.rawValue)
                        .font(isSelected
                              ? DS.secondary.weight(.bold)
                              : DS.secondary.weight(.medium))
                        .lineLimit(1)
                    Text(topic.detail)
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.space3)
            .frame(height: 52)
            .foregroundStyle(isSelected ? Color.primary
                             : Theme.secondaryText)
            .background(isSelected
                        ? (colorScheme == .dark
                           ? Theme.darkCard
                           : Theme.deepGreen.opacity(0.10))
                        : (isHovered ? Theme.surfaceFill : Color.clear),
                        in: RoundedRectangle(cornerRadius: DS.radiusL,
                                             style: .continuous))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: DS.radiusL,
                                     style: .continuous)
                        .strokeBorder(Theme.vividGreen.opacity(0.45),
                                      lineWidth: DS.hairline)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusL,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(.easeInOut(duration: 0.18), value: isHovered)
        .animation(.snappy, value: isSelected)
        .onHover { hoveredTopic = $0 ? topic : nil }
        .accessibilityLabel(topic.rawValue)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Conteúdo do tópico ativo da Ajuda, dentro do próprio painel
/// (folha no iPhone), abaixo da lista de tópicos.
struct HelpTopicContent: View {
    let topic: HelpTopic
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            switch topic {
            case .feedback: feedbackCard
            case .faq: faqPlaceholder
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var feedbackCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Fale com o desenvolvedor", icon: "envelope",
                       subtitle: "Sugestões, erros e dúvidas sobre o app.")
            Text("O e-mail abre no seu aplicativo de correio, com o endereço já preenchido. Nada sai do aparelho sem o seu toque em Enviar.")
                .font(DS.secondary)
                .foregroundStyle(Theme.secondaryText)
                .lineSpacing(DS.bodyLineSpacing)
            Text("contato@juniorferreira.dev.br")
                .font(DS.secondary.weight(.semibold))
                .textSelection(.enabled)
            Button {
                if let url = URL(string: "mailto:contato@juniorferreira.dev.br?subject=Feedback%20-%20Controle%20Financeiro") {
                    openURL(url)
                }
            } label: {
                Label("Enviar e-mail de feedback", systemImage: "envelope")
            }
            .primaryButton()
            .accessibilityLabel("Enviar e-mail de feedback para contato@juniorferreira.dev.br")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    /// Espaço da central de ajuda: estrutura pronta, conteúdo
    /// ainda sem publicação. Sem resposta inventada.
    private var faqPlaceholder: some View {
        EmptyStateView(icon: "questionmark.circle",
                       title: "Em breve",
                       message: "As perguntas frequentes ainda não têm conteúdo publicado. Por ora, use Enviar feedback para falar com o desenvolvedor.")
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
                .font(Font.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(width: 72, height: 72)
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
        .padding(DS.cardPadding)
        .glassCard()
    }
}

#if os(macOS)
/// Remove título e botão de recolher a sidebar da barra da janela
/// (só o breadcrumb, como no mockup). `toolbar(removing:)` exige
/// macOS 15; abaixo disso a barra fica como o sistema entrega.
struct RemoveWindowTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .toolbar(removing: .title)
                .toolbar(removing: .sidebarToggle)
        } else {
            content
        }
    }
}
#endif
