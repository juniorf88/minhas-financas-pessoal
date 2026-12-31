import SwiftUI

// MARK: - Liquid Glass (iOS 26 / macOS Tahoe) com fallback
//
// Decisão: deployment target iOS 17 / macOS 14 para rodar também em
// aparelhos anteriores; onde o sistema é 26+, usamos as APIs reais de
// Liquid Glass (glassEffect, GlassEffectContainer, .glass/.glassProminent).
// Nas versões anteriores, caímos para materiais translúcidos equivalentes
// (.ultraThinMaterial) e botões padrão — sem mudar o layout.
//
// Seguindo as Human Interface Guidelines: vidro é camada de navegação e
// controles que flutuam sobre o conteúdo (barras, botões flutuantes,
// pílulas), nunca empilhado vidro sobre vidro; cartões de conteúdo usam
// material translúcido leve sobre o gradiente de fundo, mantendo contraste.

extension View {
    /// Cartão de conteúdo. No tema claro, vidro/material translúcido.
    /// No escuro, grafite sólido sobre preto profundo: o vidro regular
    /// clareava o fundo e lavava os textos (pedido do Junior: "o preto
    /// não parece preto e alguns textos estão ruins de ler").
    func glassCard(cornerRadius: CGFloat = DS.cardRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }

    /// Controle flutuante em pílula/círculo com vidro interativo e tinta verde.
    @ViewBuilder
    func glassPill(tinted: Bool = false) -> some View {
        if #available(iOS 26, macOS 26, *) {
            if tinted {
                self.glassEffect(.regular.tint(Theme.deepGreen).interactive(), in: .capsule)
            } else {
                self.glassEffect(.regular.interactive(), in: .capsule)
            }
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
        }
    }

    /// Fundo da tela: branco limpo no claro; preto verdadeiro no escuro.
    func appBackground() -> some View {
        modifier(AppBackgroundModifier())
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = DS.cardRadius
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        // Redesign 30/12/2026: card de conteúdo é superfície sólida
        // (branco levemente translúcido no claro, grafite #171719 no
        // escuro sobre preto verdadeiro), hairline e elevação sutil.
        // Vidro fica só nos controles flutuantes (glassPill/toolbar):
        // o vidro lavado nos cards apagava hierarquia e contraste.
        Group {
            if colorScheme == .dark {
                content
                    .background(Theme.darkCard, in: shape)
                    .overlay(shape.strokeBorder(
                        hovering ? Theme.vividGreen.opacity(0.45)
                                 : Theme.darkCardStroke,
                        lineWidth: DS.hairline))
                    .shadow(color: hovering
                            ? Theme.vividGreen.opacity(0.10) : Color.clear,
                            radius: 18, y: 6)
            } else {
                content
                    .background(Color.white, in: shape)
                    .overlay(shape.strokeBorder(
                        hovering ? Theme.deepGreen.opacity(0.35)
                                 : Color.primary.opacity(0.07),
                        lineWidth: DS.hairline))
                    .shadow(color: Color.black.opacity(hovering ? 0.10 : 0.06),
                            radius: 16, y: 4)
            }
        }
        // Ícone/card interativo do mockup: hover acende a borda em
        // verde vivo com transição suave (mouse/trackpad no Mac e
        // iPad; no iPhone o estado simplesmente não dispara).
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                   value: hovering)
        .onHover { hovering = $0 }
    }
}

struct AppBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        // Fundo plano como no mockup: preto verdadeiro no escuro,
        // branco limpo no claro. Sem gradiente bege/creme lavado.
        content.background {
            ZStack {
                (colorScheme == .dark ? Theme.trueBlack : Theme.lightBackground)
                if colorScheme == .light {
                    // Vida sutil no claro: brilho âmbar bem leve
                    // no topo e verde no rodapé, sem virar destaque.
                    RadialGradient(colors: [Theme.supportAccent.opacity(0.07), .clear],
                                   center: .topTrailing, startRadius: 0, endRadius: 560)
                    RadialGradient(colors: [Theme.vividGreen.opacity(0.06), .clear],
                                   center: .bottomLeading, startRadius: 0, endRadius: 560)
                }
            }
            .ignoresSafeArea()
        }
    }
}

/// Botão primário/secundário: sistema único em AppButtonStyle (abaixo).
extension View {
    func primaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .primary)) }
    func secondaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .secondary)) }
}

/// Agrupa elementos de vidro vizinhos (GlassEffectContainer no 26+).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

// MARK: - Sistema de design (padronização visual)
//
// Fonte única de verdade para espaçamentos, raios, tipografia e
// componentes repetidos. Nenhuma tela deve inventar padding, fonte de
// título ou estilo de botão próprios: tudo passa por aqui.

enum DS {
    // Espaçamento: escala estrita 4/8/12/16/24/32/48, sem exceções
    // de respiro óptico. Tamanhos de conteúdo fixo aprovados (altura
    // do hero/dashboard, donut) são dimensões, não espaçamento.
    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 16
    static let space6: CGFloat = 24
    static let space8: CGFloat = 32
    static let space12: CGFloat = 48
    // Apelidos semânticos (mesmos valores da escala)
    static let spaceXS = space1
    static let spaceS = space2
    static let spaceM = space4
    static let spaceL = space6
    /// Margem da tela: 16 no iPhone estreito (24 roubaria largura do
    /// conteúdo); telas largas centralizam em maxWidth ~1100.
    static let screenPadding = space4
    /// Largura máxima do conteúdo em TODAS as telas: uma só, para
    /// nenhuma tela parecer de outro app. A Visão geral usa a
    /// mesma; a grade dela cabe em 1120.
    static let contentMaxWidth: CGFloat = 1120
    /// Respiro entre blocos de tela: um só em todas as telas.
    static let screenSpacing = space4
    /// Respiro interno generoso dos cards de conteúdo (mockup).
    static let cardPadding = space6
    static let cardSpacing = space4
    /// Largura única do conteúdo de popups/folhas: cabeçalho,
    /// corpo e rodapé alinham nas mesmas bordas em todo popup.
    static let sheetContentWidth: CGFloat = 560
    /// Altura única das linhas selecionáveis de popup (conta,
    /// cartão): mesma em todas as opções, com ou sem detalhe.
    static let selectorRowHeight: CGFloat = 56
    // Raios: uma família, do menor ao maior
    static let radiusXS: CGFloat = 4    // barras, miniaturas
    static let radiusS: CGFloat = 8     // tiles de ícone, campos internos
    static let radiusM: CGFloat = 12    // botões, campos
    static let radiusL: CGFloat = 20    // cards
    static let sheetRadius: CGFloat = 24
    static let cardRadius = radiusL
    static let buttonRadius = radiusM
    static let chipRadius: CGFloat = 999
    static let iconTileRadius = radiusS
    // Bordas
    static let hairline: CGFloat = 1
    static let focusRing: CGFloat = 2
    // Alvos de toque e tamanhos de controle
    static let buttonHeight: CGFloat = 44
    static let iconButtonSize: CGFloat = 44
    static let fieldHeight: CGFloat = 60
    static let iconTileSize: CGFloat = 44
    // Ícones SF Symbols: um peso, três tamanhos. Semibold em tudo,
    // para o ícone ler como parte do texto, não como desenho solto.
    static let iconSize: CGFloat = 19
    static let iconFontS = Font.system(size: 14, weight: .semibold)
    static let iconFont = Font.system(size: iconSize, weight: .semibold)
    static let iconFontL = Font.system(size: 22, weight: .semibold)
    static let iconFontXL = Font.system(size: 26, weight: .semibold)
    // Estados de interação (únicos no app)
    static let pressedOpacity = 0.75
    static let disabledOpacity = 0.45
    static let pressedScale: CGFloat = 0.98
    // Tipografia: escala única sobre Dynamic Type. Tamanhos-base
    // (Large): display 34 · screenTitle 22 · cardTitle 17 ·
    // itemTitle/body/secondary/button 15 · caption/chip 12 · micro 11.
    // Pesos: bold só em título/valor; semibold em item/botão/chip;
    // regular no resto. Line-height via lineSpacing abaixo.
    static let display = Font.system(size: 34, weight: .heavy)
    static let screenTitle = Font.system(size: 34, weight: .heavy)  // display 34, peso da referência
    static let cardTitle = Font.headline               // 17 semibold
    static let cardTitleStrong = Font.headline.weight(.bold)
    static let itemTitle = Font.subheadline.weight(.semibold)
    static let body = Font.body
    static let secondary = Font.subheadline
    static let caption = Font.caption
    static let micro = Font.caption2
    static let chip = Font.caption.weight(.semibold)
    static let button = Font.subheadline.weight(.semibold)
    static let value = Font.title3.weight(.bold)
    static let valueLarge = Font.system(size: 38, weight: .heavy)
    /// Saldo dominante do hero da Visão geral (mockup Mac).
    static let valueDisplay = Font.system(size: 48, weight: .heavy)
    /// Entrelinha extra para texto corrido (legenda, ajuda, vazio).
    static let bodyLineSpacing: CGFloat = 4
    static let captionLineSpacing: CGFloat = 2
}

/// Elevação: só dois níveis. Card de conteúdo não flutua (vidro/material
/// já separa); sombra é para o que está acima do conteúdo.
enum Elevation {
    case floating   // botão +, card selecionado sobre o fundo
    case none
}

extension View {
    @ViewBuilder
    func elevation(_ level: Elevation) -> some View {
        switch level {
        case .floating:
            shadow(color: Color.black.opacity(0.24), radius: 16, y: DS.space2)
        case .none:
            self
        }
    }
}

extension View {
    func screenTitleStyle() -> some View { font(DS.screenTitle).tracking(-0.8) }
    func cardTitleStyle() -> some View { font(DS.cardTitle) }
    func itemTitleStyle() -> some View { font(DS.itemTitle) }
    func captionStyle() -> some View {
        font(DS.caption).foregroundStyle(Theme.secondaryText)
    }
    func secondaryStyle() -> some View {
        font(DS.secondary).foregroundStyle(Theme.secondaryText)
    }
    /// Valor monetário/numérico: dígitos monoespaçados (não dança).
    func valueStyle(large: Bool = false) -> some View {
        font(large ? DS.valueLarge : DS.value).monospacedDigit()
    }
    /// Card padrão do app: padding e raio únicos.
    func appCard() -> some View {
        padding(DS.cardPadding).glassCard(cornerRadius: DS.cardRadius)
    }
    /// Botão só de ícone: mesmo tamanho, peso e área de toque sempre.
    func iconActionStyle() -> some View {
        font(DS.iconFont)
            .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
            .contentShape(Rectangle())
    }
}

/// Eyebrow da referência (31/12/2026): caixa alta espaçada acima
/// do título grande, em verde de acento. Único no app.
struct Eyebrow: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        HStack(spacing: DS.space2) {
            if colorScheme == .light {
                Circle().fill(Theme.vividGreen)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(text.uppercased())
                .font(DS.caption.weight(.bold))
                .tracking(1.6)
                .foregroundStyle(Theme.accentText)
                .lineLimit(1)
        }
    }
}

/// Breadcrumb da referência: "Controle financeiro / Tela atual",
/// discreto no topo, acima do eyebrow e do título.
struct Breadcrumb: View {
    @Environment(\.colorScheme) private var colorScheme
    let current: String
    var body: some View {
        HStack(spacing: DS.space2) {
            Text("Controle financeiro")
                .foregroundStyle(Theme.secondaryText)
            Text("/").foregroundStyle(Theme.secondaryText.opacity(0.6))
            Text(current).fontWeight(.semibold)
        }
        .font(DS.secondary)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Controle financeiro, \(current)")
    }
}

/// Botão circular de tema claro/escuro do mockup, um por tela:
/// entra sozinho no ScreenHeader de todas as telas e na Visão
/// geral/entrada no mesmo formato. 1 toque, preferência salva.
struct ThemeToggleButton: View {
    @AppStorage("appearance") private var appearance = "system"
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                appearance = colorScheme == .dark ? "light" : "dark"
            }
        } label: {
            // Âmbar de lâmpada nos dois temas: a cor que o Junior
            // aprovou para este botão. Fundo em tinta âmbar suave
            // e borda âmbar; hover acende um passo.
            Image(systemName: colorScheme == .dark ? "sun.max.fill" : "moon.fill")
                .font(DS.iconFont)
                .foregroundStyle(Theme.lampAmber)
                .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                .background(Theme.lampAmber.opacity(hovering ? 0.22 : 0.14),
                            in: Circle())
                .overlay(Circle().strokeBorder(
                    Theme.lampAmber.opacity(hovering ? 0.75 : 0.45),
                    lineWidth: DS.hairline))
                .scaleEffect(hovering && !reduceMotion ? 1.05 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                           value: hovering)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .onHover { hovering = $0 }
        .accessibilityLabel(colorScheme == .dark ? "Tema claro" : "Tema escuro")
    }
}

/// Cabeçalho de tela único (forma da referência, paleta do Junior):
/// breadcrumb, eyebrow opcional, título grande pesado, subtítulo
/// leve e ação primária sempre no canto superior direito.
struct ScreenHeader<Action: View>: View {
    let title: String
    var breadcrumb: String? = nil
    var eyebrow: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space3) {
            HStack(alignment: .center, spacing: DS.spaceM) {
                Breadcrumb(current: breadcrumb ?? title)
                Spacer(minLength: DS.spaceS)
                ThemeToggleButton()
                action()
            }
            VStack(alignment: .leading, spacing: DS.space1) {
                // Linhas reservadas: cabeçalho com ou sem eyebrow/
                // subtítulo tem a mesma altura em todas as telas.
                if let eyebrow {
                    Eyebrow(text: eyebrow)
                } else {
                    Color.clear.frame(height: DS.space4)
                        .accessibilityHidden(true)
                }
                Text(title).screenTitleStyle()
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text(subtitle ?? " ").secondaryStyle().lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityHidden(subtitle == nil)
            }
        }
        .padding(.bottom, DS.space2)
    }
}

extension ScreenHeader where Action == EmptyView {
    init(title: String, breadcrumb: String? = nil,
         eyebrow: String? = nil, subtitle: String? = nil) {
        self.init(title: title, breadcrumb: breadcrumb,
                  eyebrow: eyebrow, subtitle: subtitle) { EmptyView() }
    }
}

/// Estrutura única de tela: rolagem, respiro, largura máxima e
/// fundo iguais em todas as telas. Cada tela entrega só os blocos
/// (cabeçalho, herói/resumo, conteúdo) nesta ordem; nenhuma tela
/// inventa padding, largura ou espaçamento próprios.
struct ScreenScaffold<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.screenSpacing) {
                content()
            }
            .padding(.horizontal, DS.screenPadding)
            .padding(.top, DS.space4)
            .padding(.bottom, DS.space6)
            .frame(maxWidth: DS.contentMaxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
    }
}

/// Cabeçalho de card único (forma da referência): título e
/// subtítulo à esquerda; ação terciária e ícone em quadrado
/// arredondado no canto superior direito.
struct CardHeader<Action: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var iconHovering = false
    let title: String
    var icon: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .center, spacing: DS.space3) {
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(title).cardTitleStyle().lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle).captionStyle().lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Spacer(minLength: DS.spaceS)
            action()
            if let icon {
                Image(systemName: icon)
                    .font(DS.iconFontS)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 36, height: 36)
                    .background(colorScheme == .dark
                                ? Theme.accentText.opacity(iconHovering ? 0.30 : 0.16)
                                : Theme.supportAccentFill,
                                in: RoundedRectangle(cornerRadius: DS.radiusS,
                                                     style: .continuous))
                    .scaleEffect(iconHovering && !reduceMotion ? 1.08 : 1)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                               value: iconHovering)
                    .onHover { iconHovering = $0 }
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 48)
    }
}

extension CardHeader where Action == EmptyView {
    init(title: String, icon: String? = nil, subtitle: String? = nil) {
        self.init(title: title, icon: icon, subtitle: subtitle) { EmptyView() }
    }
}

/// Ação de card no padrão do mockup aprovado: ícone em quadrado
/// arredondado com acento, hover que acende e escala, press de
/// 0.98. É onde vivem as ações secundárias (calendário, transferir,
/// relatório) — dentro do card a que pertencem, nunca soltas no
/// topo da tela.
struct CardIconButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let icon: String
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(DS.iconFontS)
                .foregroundStyle(Theme.accentText)
                .frame(width: 36, height: 36)
                .background(colorScheme == .dark
                            ? Theme.accentText.opacity(hovering ? 0.30 : 0.16)
                            : Theme.supportAccentFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusS,
                                                 style: .continuous))
                .scaleEffect(hovering && !reduceMotion ? 1.08 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                           value: hovering)
                .contentShape(RoundedRectangle(cornerRadius: DS.radiusS,
                                               style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .onHover { hovering = $0 }
        .accessibilityLabel(label)
    }
}

/// Card de métrica do mockup aprovado: rótulo pequeno no topo,
/// ícone em quadrado arredondado no canto superior direito, valor
/// grande pesado com legenda pequena ao lado e barra fina animada
/// embaixo. Toque opcional (navega/edita) com press de 0.98 e
/// hover no ícone. Altura fixa: trocar de mês nunca muda o
/// tamanho (layout shift zero).
struct MetricCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    let icon: String
    let value: Double
    let caption: String
    var hidden: Bool = false
    var iconColor: Color = Theme.accentText
    var valueColor: Color = .primary
    /// Fração 0...1 da barra fina; nil mantém a barra neutra.
    var progress: Double? = nil
    var progressColor: Color = Theme.vividGreen
    var action: (() -> Void)? = nil
    @State private var hovering = false

    var body: some View {
        Group {
            if let action {
                Button(action: action) { cardBody }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityHint("Toque para abrir")
            } else {
                cardBody
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hidden
            ? "\(label), valor oculto. \(caption)"
            : "\(label): \(money(value, hidden: false)). \(caption)")
    }

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: DS.space3) {
                Text(label)
                    .font(DS.secondary.weight(.medium))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: DS.spaceS)
                Image(systemName: icon)
                    .font(DS.iconFontS)
                    .foregroundStyle(iconColor)
                    .frame(width: 36, height: 36)
                    .background(iconColor.opacity(
                        colorScheme == .dark
                            ? (hovering ? 0.32 : 0.18)
                            : (hovering ? 0.24 : 0.12)),
                        in: RoundedRectangle(cornerRadius: DS.radiusS,
                                             style: .continuous))
                    .scaleEffect(hovering && !reduceMotion ? 1.08 : 1)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: DS.space2)
            HStack(alignment: .firstTextBaseline, spacing: DS.space2) {
                MoneyText(value: value, hidden: hidden)
                    .font(Font.system(size: 28, weight: .heavy))
                    .tracking(-0.5)
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .layoutPriority(1)
                Text(caption).captionStyle().lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            ThinProgressBar(fraction: progress, color: progressColor,
                            hidden: hidden)
                .padding(.top, DS.space3)
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
        .contentShape(RoundedRectangle(cornerRadius: DS.cardRadius,
                                       style: .continuous))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18),
                   value: hovering)
        .onHover { hovering = $0 }
    }
}

/// Barra de progresso fina do mockup: trilho discreto, preenchimento
/// verde vivo animado ao trocar de mês/valor. Valores ocultos: barra
/// neutra na metade e borrada, sem revelar proporção nem sinal.
struct ThinProgressBar: View {
    var fraction: Double?
    var color: Color = Theme.vividGreen
    var hidden: Bool = false
    var height: CGFloat = 6
    var trackColor: Color = Theme.surfaceFill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clamped: Double {
        guard let fraction, !hidden else { return 0.5 }
        return min(max(fraction, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor)
                Capsule()
                    .fill(hidden ? Theme.secondaryText.opacity(0.5) : color)
                    .frame(width: max(geo.size.width * clamped, height))
            }
        }
        .frame(height: height)
        .blur(radius: hidden ? 3 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.55),
                   value: clamped)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35),
                   value: hidden)
        .accessibilityHidden(true)
    }
}

/// Press dos cards/botões interativos: escala 0.98 suave, o mesmo
/// estado de interação em todo o app.
struct PressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion
                         ? DS.pressedScale : 1)
            .opacity(configuration.isPressed ? DS.pressedOpacity : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12),
                       value: configuration.isPressed)
    }
}

/// Selo/chip único (tipo, principal, status, quitado...).
struct StatusChip: View {
    let text: String
    var icon: String? = nil
    var color: Color = Theme.accentText

    var body: some View {
        HStack(spacing: DS.spaceXS) {
            if let icon {
                Image(systemName: icon).accessibilityHidden(true)
            }
            Text(text)
        }
        .font(DS.chip)
        .foregroundStyle(color)
        .padding(.horizontal, DS.spaceS)
        .padding(.vertical, DS.spaceXS)
        .background(color.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.20),
                                        lineWidth: DS.hairline))
        .lineLimit(1)
    }
}

// MARK: - Métricas e separadores (redesign 30/12/2026)
//
// Hierarquia valor > título > detalhe: rótulo discreto em caixa alta,
// valor grande em negrito com dígitos monoespaçados, detalhe em
// caption. Disponíveis para todas as telas.

/// Bloco de métrica: rótulo, valor e detalhe opcional.
struct MetricBlock: View {
    let label: String
    let value: String
    var detail: String? = nil
    var color: Color = .primary
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: DS.space1) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(value)
                .font(DS.value)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            // Linha reservada: métricas lado a lado terminam no
            // mesmo nível com ou sem detalhe.
            Text(detail ?? " ").captionStyle().lineLimit(1)
                .accessibilityHidden(detail == nil)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rótulo de seção dentro de um card (caixa alta, discreto).
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(DS.caption.weight(.semibold))
            .textCase(.uppercase)
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
    }
}

/// Hairline com recuo inicial, para separar linhas sem peso visual.
struct RowDivider: View {
    var inset: CGFloat = 0
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: DS.hairline)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// Faixa de métricas lado a lado, larguras iguais, sem divisórias.
struct SummaryStrip: View {
    struct Item: Identifiable {
        let id = UUID()
        let label: String
        let value: String
        var detail: String? = nil
        var color: Color = .primary
    }
    let items: [Item]

    var body: some View {
        HStack(alignment: .top, spacing: DS.space4) {
            ForEach(items) { item in
                MetricBlock(label: item.label, value: item.value,
                            detail: item.detail, color: item.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Componentes de formulário e lista agrupada
//
// Únicos no módulo: antes existiam cópias privadas idênticas em
// Forms, InvestmentsView, LoansView e SettingsView, o que gerava
// "Invalid redeclaration" no Xcode. FormSectionLabel é a variante
// de formulário (caixa alta com recuo horizontal); SectionLabel
// acima é a de card.

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.surfaceStroke)
            .frame(height: DS.hairline)
            .accessibilityHidden(true)
    }
}

struct FormSectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(DS.caption.weight(.semibold))
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
    }
}

struct MetricColumn: View {
    let label: String
    let value: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(label).captionStyle().lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(value)
                .itemTitleStyle()
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Card de lista agrupada: linhas separadas por hairline, respiro
/// horizontal de 24pt (mesmo inset do appCard).
struct GroupedCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        // Card sólido do mockup com campos em caixa dentro:
        // respiro de 24 nas laterais e entre os campos.
        VStack(spacing: DS.space4) { content() }
            .padding(.horizontal, DS.space6)
            .padding(.vertical, DS.space6)
            .glassCard()
    }
}

struct FormRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        HStack(spacing: DS.space3) {
            Text(label).itemTitleStyle()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: DS.space2)
            content()
        }
        .padding(.horizontal, DS.space4)
        .frame(minHeight: DS.fieldHeight)
        .background(Theme.surfaceFill,
                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                .strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline)
        )
    }
}

struct FieldRow: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var decimal: Bool = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
            TextField(placeholder, text: $text)
                .font(DS.body)
                .textFieldStyle(.plain)
                .focused($focused)
                .accessibilityLabel(label)
                #if os(iOS)
                .keyboardType(decimal ? .decimalPad : .default)
                #endif
                .padding(.horizontal, DS.space4)
                .frame(minHeight: DS.fieldHeight)
                .background(Theme.surfaceFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusM,
                                     style: .continuous)
                        .strokeBorder(focused ? Theme.vividGreen
                                      : Theme.surfaceStroke,
                                      lineWidth: focused ? DS.focusRing
                                      : DS.hairline)
                )
                .animation(.easeInOut(duration: 0.18), value: focused)
        }
    }
}

/// Cabeçalho único de popup/folha, no padrão do mockup aprovado:
/// ícone em quadrado arredondado (ou marca própria via `leading`),
/// breadcrumb pequeno, eyebrow verde em caixa alta, título pesado,
/// subtítulo leve e fechar circular discreto. Folhas com rodapé de
/// Cancelar/Salvar usam `showsClose: false` para não duplicar a
/// função de cancelar.
struct SheetHeader: View {
    let title: String
    var subtitle: String? = nil
    var eyebrow: String? = nil
    var icon: String? = nil
    var leading: AnyView? = nil
    var breadcrumb: String? = nil
    var showsClose: Bool = true
    var onClose: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: DS.space4) {
            if let leading {
                leading.frame(width: 56, height: 56)
            } else if let icon {
                Image(systemName: icon)
                    .font(DS.iconFontL)
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Theme.mainGradient,
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14),
                                          lineWidth: DS.hairline)
                    )
                    .accessibilityHidden(true)
            } else {
                // Espaço reservado: título começa na mesma coluna
                // com ou sem ícone/marca no cabeçalho.
                Color.clear.frame(width: 56, height: 56)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: DS.space1) {
                Breadcrumb(current: breadcrumb ?? title)
                if let eyebrow {
                    Eyebrow(text: eyebrow)
                } else {
                    Color.clear.frame(height: DS.space4)
                        .accessibilityHidden(true)
                }
                // Uma linha sempre: título longo reduz a fonte em
                // vez de empurrar o corpo do popup para baixo.
                Text(title).screenTitleStyle()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(subtitle ?? " ").secondaryStyle()
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityHidden(subtitle == nil)
            }
            Spacer(minLength: DS.space2)
            if showsClose {
                Button(action: onClose) {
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
                .accessibilityLabel("Fechar")
            } else {
                // Espaço reservado: a largura do título não muda
                // entre popup com fechar e popup com rodapé.
                Color.clear
                    .frame(width: DS.iconButtonSize,
                           height: DS.iconButtonSize)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DS.space6)
        .padding(.top, DS.space6)
        .padding(.bottom, DS.space4)
        .frame(maxWidth: DS.sheetContentWidth)
        .frame(maxWidth: .infinity)
    }
}

/// Rodapé único de popup: Cancelar discreto e ação primária verde
/// vivo sólida com texto escuro, lado a lado, sobre fundo sólido do
/// tema (sem material translúcido). Largura alinhada ao conteúdo.
struct SheetFooter: View {
    let primaryTitle: String
    var primaryDisabled: Bool = false
    var onCancel: () -> Void
    var onPrimary: () -> Void

    var body: some View {
        HStack(spacing: DS.space3) {
            Button(action: onCancel) {
                Text("Cancelar")
                    .frame(maxWidth: .infinity)
            }
            .secondaryButton()
            .frame(maxWidth: .infinity)
            Button(action: onPrimary) {
                Text(primaryTitle)
                    .frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(primaryDisabled)
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, DS.space6)
        .padding(.vertical, DS.space3)
        .frame(maxWidth: DS.sheetContentWidth)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(Theme.sheetBackground)
                .overlay(alignment: .top) { Hairline() }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// Confirmação no padrão do mockup, no lugar do diálogo cru do
/// sistema: ícone em quadrado, breadcrumb, eyebrow, título pesado,
/// mensagem leve, ação destrutiva vermelha sólida e Cancelar
/// discreto. `extraTitle` cobre o caso com duas exclusões.
struct ConfirmSheet: View {
    let title: String
    let message: String
    let confirmTitle: String
    var extraTitle: String? = nil
    var onConfirm: () -> Void
    var onExtra: (() -> Void)? = nil
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: title, eyebrow: "Atenção",
                        icon: "exclamationmark.triangle.fill",
                        breadcrumb: "Confirmação",
                        showsClose: false) { onCancel() }
            VStack(alignment: .leading, spacing: DS.space6) {
                Text(message)
                    .font(DS.body)
                    .foregroundStyle(Theme.secondaryText)
                    .lineSpacing(DS.bodyLineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appCard()
                VStack(spacing: DS.space3) {
                    Button(action: onConfirm) {
                        Text(confirmTitle)
                            .frame(maxWidth: .infinity)
                    }
                    .destructiveButton()
                    if let extraTitle, let onExtra {
                        Button(action: onExtra) {
                            Text(extraTitle)
                                .frame(maxWidth: .infinity)
                                .multilineTextAlignment(.center)
                        }
                        .destructiveButton()
                    }
                    Button(action: onCancel) {
                        Text("Cancelar")
                            .frame(maxWidth: .infinity)
                    }
                    .secondaryButton()
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, DS.space6)
            .padding(.bottom, DS.space6)
            .frame(maxWidth: DS.sheetContentWidth)
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .sheetSurface(detents: [.medium, .large])
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 420)
        #endif
    }
}

extension View {
    /// Superfície única de popup/folha: fundo sólido do tema
    /// (branco limpo no claro, preto verdadeiro no escuro), cantos
    /// grandes de 24 e indicador de arrasto no iPhone/iPad.
    func sheetSurface(detents: [PresentationDetent] = [.large]) -> some View {
        modifier(SheetSurfaceModifier(detents: detents))
    }
}

struct SheetSurfaceModifier: ViewModifier {
    var detents: [PresentationDetent] = [.large]
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(Theme.sheetBackground.ignoresSafeArea())
            #if os(iOS)
            .presentationDetents(Set(detents))
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(DS.sheetRadius)
            .presentationBackground(Theme.sheetBackground)
            #endif
    }
}

/// Seletor segmentado do mockup: cápsula sólida, opção ativa em
/// verde vivo com texto escuro, press de 0.98. Substitui o
/// segmented cru do sistema nos formulários.
struct AppSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: String)]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: DS.space1) {
            ForEach(options, id: \.value) { option in
                let selected = selection == option.value
                Button {
                    withAnimation(reduceMotion ? nil
                                  : .easeInOut(duration: 0.18)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(DS.button)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(selected ? Theme.graphite
                                         : Theme.secondaryText)
                        .frame(maxWidth: .infinity,
                               height: DS.buttonHeight)
                        .background {
                            if selected {
                                Capsule().fill(Theme.vividGreen)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .padding(DS.space1)
        .background(Theme.surfaceFill, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.surfaceStroke,
                                        lineWidth: DS.hairline))
    }
}

// MARK: - Botões (sistema único)
//
// Primário: verde vivo sólido com texto escuro, como o botão
// "+ Nova transação" do mockup aprovado — exceção aprovada à regra
// do acento fino, aplicada em todo o app (todas as telas, folhas e
// formulários) para o estilo ser um só.
// Secundário: contorno grafite sobre fundo translúcido.
// Terciário: só texto, para ações de cabeçalho de card.
// Destrutivo: vermelho. Todos com altura mínima de 44pt, mesmo raio
// e mesma fonte. Nomenclatura: verbo no infinitivo + objeto
// ("Adicionar conta", "Editar meta", "Pagar fatura") em todo o app.

struct AppButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, tertiary, destructive }
    let kind: Kind
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.button)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, kind == .tertiary ? DS.spaceS : DS.spaceM)
            .frame(minHeight: DS.buttonHeight)
            .foregroundStyle(foreground)
            .background(backgroundStyle, in: RoundedRectangle(
                cornerRadius: DS.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
                    .strokeBorder(border, lineWidth: DS.hairline)
            )
            .shadow(color: kind == .primary
                    ? Color.black.opacity(0.14) : Color.clear,
                    radius: 8, y: 2)
            .opacity(isEnabled ? (configuration.isPressed ? DS.pressedOpacity : 1)
                     : DS.disabledOpacity)
            .scaleEffect(configuration.isPressed && isEnabled ? DS.pressedScale : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: DS.buttonRadius,
                                           style: .continuous))
    }

    private var foreground: Color {
        switch kind {
        case .primary: return Theme.graphite
        case .secondary: return colorScheme == .dark ? .white : Theme.graphite
        case .tertiary: return Theme.accentText
        case .destructive: return Color.white // texto sobre vermelho vivo
        }
    }

    private var backgroundStyle: AnyShapeStyle {
        switch kind {
        case .primary:
            return AnyShapeStyle(Theme.vividGreen)
        case .secondary:
            return AnyShapeStyle(Theme.surfaceFill)
        case .tertiary:
            return AnyShapeStyle(Color.clear)
        case .destructive:
            return AnyShapeStyle(Theme.dangerRed)
        }
    }

    private var border: Color {
        switch kind {
        case .secondary:
            return Theme.secondaryButtonStroke
        default:
            return Color.clear
        }
    }
}

extension View {
    func tertiaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .tertiary)) }
    func destructiveButton() -> some View { buttonStyle(AppButtonStyle(kind: .destructive)) }
}

/// Seletor de mês do mockup: cápsula com ícone de calendário,
/// "Janeiro de 2027" e chevron para baixo; o toque abre o menu de
/// meses (6 para trás, 6 para frente) com atalho "Hoje". Largura
/// mínima fixa: trocar de mês não desloca os botões vizinhos.
struct MonthSelector: View {
    @Binding var monthOffset: Int
    let text: String

    var body: some View {
        Menu {
            ForEach(-6...6, id: \.self) { delta in
                Button {
                    withAnimation(.snappy) { monthOffset = delta }
                } label: {
                    if delta == monthOffset {
                        Label(monthLabel(offset: delta),
                              systemImage: "checkmark")
                    } else {
                        Text(monthLabel(offset: delta))
                    }
                }
            }
            if monthOffset != 0 {
                Divider()
                Button("Hoje") {
                    withAnimation(.snappy) { monthOffset = 0 }
                }
            }
        } label: {
            HStack(spacing: DS.space2) {
                Image(systemName: "calendar")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(text)
                    .font(DS.button)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.down")
                    .font(DS.iconFontS)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.space4)
            .frame(width: 216, height: DS.buttonHeight)
            .background(Theme.surfaceFill, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.surfaceStroke,
                                            lineWidth: DS.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Mês exibido: \(text). Toque para trocar de mês")
    }

    private func monthLabel(offset: Int) -> String {
        (Calendar.current.date(byAdding: .month, value: offset, to: Date())
         ?? Date()).monthYearText
    }
}

// MARK: - Data completa e dia do mês
//
// Componentes únicos do design system, usados em todo o app:
// DateField (data completa, abre calendário) e DayField (dia 1–31 de
// cada mês, digitável — pedido do Junior: calendário nesse campo ficou
// estranho, digitar o dia é mais direto).

/// Campo de data completa: toque abre calendário do app em sheet.
struct DateField: View {
    let label: String
    @Binding var date: Date
    @State private var showingCalendar = false

    private var dateText: String {
        date.formatted(.dateTime.day().month(.abbreviated).year()
            .locale(Locale(identifier: "pt_BR")))
    }
    private var fullText: String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()
            .locale(Locale(identifier: "pt_BR")))
    }

    var body: some View {
        Button { showingCalendar = true } label: {
            HStack(spacing: DS.spaceM) {
                Image(systemName: "calendar")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(label).itemTitleStyle().lineLimit(1)
                Spacer(minLength: DS.spaceS)
                Text(dateText)
                    .font(DS.button)
                    .foregroundStyle(Theme.accentText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.down")
                    .font(DS.iconFontS)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM,
                                 style: .continuous)
                    .strokeBorder(Theme.surfaceStroke,
                                  lineWidth: DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("\(label): \(fullText). Toque para abrir o calendário.")
        .sheet(isPresented: $showingCalendar) {
            CalendarSheet(title: label, subtitle: fullText) {
                AppCalendarView(selection: $date) {
                    showingCalendar = false
                }
            }
        }
    }
}


/// Calendário único do app para data completa. Grade fixa de seis
/// semanas: trocar de mês não muda a altura nem empurra o conteúdo.
private struct AppCalendarView: View {
    @Binding var selection: Date
    var onSelect: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var displayedMonth: Date

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "pt_BR")
        calendar.firstWeekday = 1 // domingo
        return calendar
    }

    init(selection: Binding<Date>, onSelect: @escaping () -> Void) {
        _selection = selection
        self.onSelect = onSelect
        let calendar = Calendar(identifier: .gregorian)
        let month = calendar.dateInterval(of: .month,
                                          for: selection.wrappedValue)?.start
            ?? selection.wrappedValue
        _displayedMonth = State(initialValue: month)
    }

    private var monthTitle: String {
        let text = displayedMonth.formatted(
            .dateTime.month(.wide).year()
                .locale(Locale(identifier: "pt_BR")))
        return text.prefix(1).uppercased() + String(text.dropFirst())
    }

    private var gridDates: [Date] {
        guard let interval = calendar.dateInterval(of: .month,
                                                   for: displayedMonth) else {
            return []
        }
        let first = interval.start
        let offset = calendar.component(.weekday, from: first) - 1
        guard let gridStart = calendar.date(byAdding: .day,
                                            value: -offset,
                                            to: first) else { return [] }
        return (0..<42).compactMap {
            calendar.date(byAdding: .day, value: $0, to: gridStart)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceM) {
            monthHeader
            weekdayHeader
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(),
                                                          spacing: DS.spaceXS),
                                     count: 7),
                      spacing: DS.spaceXS) {
                ForEach(gridDates, id: \.self) { date in
                    dayButton(date)
                }
            }
            footer
        }
        .appCard()
    }

    private var monthHeader: some View {
        HStack(alignment: .center, spacing: DS.spaceS) {
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(monthTitle)
                    .font(DS.cardTitle)
                    .lineLimit(1)
                Text("Toque em um dia.")
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.spaceS)
            monthButton(icon: "chevron.left", label: "Mês anterior") {
                moveMonth(by: -1)
            }
            monthButton(icon: "chevron.right", label: "Próximo mês") {
                moveMonth(by: 1)
            }
        }
        .frame(minHeight: DS.iconButtonSize)
    }

    private func monthButton(icon: String, label: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .iconActionStyle()
                .background(Theme.surfaceFill, in: Circle())
                .overlay(Circle().strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
        }
        .buttonStyle(PressScaleButtonStyle())
        .foregroundStyle(Theme.accentText)
        .accessibilityLabel(label)
    }

    private var weekdayHeader: some View {
        HStack(spacing: DS.spaceXS) {
            ForEach(["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"],
                    id: \.self) { day in
                Text(day)
                    .font(DS.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 24)
                    .accessibilityHidden(true)
            }
        }
    }

    private func dayButton(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selection)
        let today = calendar.isDateInToday(date)
        let inMonth = calendar.isDate(date, equalTo: displayedMonth,
                                      toGranularity: .month)
        return Button {
            select(date)
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(DS.body.weight(selected || today ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(selected ? Theme.graphite
                                 : inMonth ? Color.primary
                                 : Theme.secondaryText.opacity(0.55))
                .frame(width: 44, height: 44)
                .background {
                    if selected {
                        Circle().fill(Theme.vividGreen)
                    }
                }
                .overlay {
                    if today && !selected {
                        Circle().strokeBorder(Theme.accentText, lineWidth: DS.focusRing)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(fullDateText(date))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var footer: some View {
        HStack(alignment: .center, spacing: DS.spaceM) {
            Spacer(minLength: DS.spaceS)
            Button("Hoje") {
                select(Date())
            }
            .tertiaryButton()
            .accessibilityLabel("Selecionar hoje")
        }
        .frame(minHeight: DS.buttonHeight)
    }

    private func moveMonth(by value: Int) {
        guard let month = calendar.date(byAdding: .month, value: value,
                                        to: displayedMonth) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            displayedMonth = calendar.dateInterval(of: .month,
                                                   for: month)?.start ?? month
        }
    }

    private func select(_ date: Date) {
        let time = calendar.dateComponents([.hour, .minute, .second],
                                           from: selection)
        selection = calendar.date(bySettingHour: time.hour ?? 12,
                                  minute: time.minute ?? 0,
                                  second: time.second ?? 0,
                                  of: date) ?? date
        onSelect()
    }

    private func fullDateText(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()
            .locale(Locale(identifier: "pt_BR")))
    }


}

/// Campo de dia do mês (vencimento/fechamento): digitável, 1–31.
/// Valor fora do intervalo mostra erro e marca `isValid` como falso,
/// para o formulário bloquear o salvar. O binding só recebe dia válido.
struct DayField: View {
    let label: String
    var icon: String = "calendar.badge.clock"
    @Binding var day: Int
    /// Opcional: formulário observa para desabilitar o salvar.
    var isValid: Binding<Bool>? = nil

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focused: Bool
    @State private var text = ""
    @State private var touched = false

    /// Altura total do campo (rótulo + caixa + legenda reservada).
    static let height: CGFloat = 108

    private var parsed: Int? {
        guard let value = Int(text), (1...31).contains(value) else { return nil }
        return value
    }
    private var valid: Bool { parsed != nil }
    private var showError: Bool { touched && !valid }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            Text(label.uppercased())
                .font(DS.chip)
                .tracking(0.8)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
                .accessibilityHidden(true)
            HStack(spacing: DS.spaceS) {
                Image(systemName: icon)
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text("Dia")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField("Ex.: 10", text: $text)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .submitLabel(.done)
                    .accessibilityLabel("\(label), dia do mês, de 1 a 31")
                    .accessibilityValue(valid ? "Dia \(parsed ?? day)" : "Valor inválido")
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .onChange(of: text) { _, newValue in
                        let filtered = String(newValue.filter(\.isNumber).prefix(2))
                        if filtered != newValue { text = filtered; return }
                        touched = true
                        if let value = parsed { day = value }
                        isValid?.wrappedValue = valid
                    }
                    .onChange(of: focused) { _, isFocused in
                        if isFocused { touched = true }
                    }
                Spacer(minLength: 0)
                Text("de cada mês")
                    .font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.spaceM)
            .frame(height: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius,
                                 style: .continuous)
                    .strokeBorder(showError ? Theme.dangerText
                                  : focused ? Theme.vividGreen : Theme.surfaceStroke,
                                  lineWidth: focused || showError ? 2 : 1)
            )
            // Altura reservada: erro não move o restante do formulário.
            Text(showError
                 ? "Informe um dia de 1 a 31."
                 : "Em meses curtos, vale o último dia do mês.")
                .font(DS.caption)
                .foregroundStyle(showError ? Theme.dangerText : Theme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(height: DS.space4, alignment: .leading)
        }
        .frame(height: DayField.height, alignment: .top)
        .onAppear {
            text = "\(day)"
            isValid?.wrappedValue = true
        }
        .onChange(of: day) { _, newDay in
            // Valor carregado pelo formulário (editar): reflete no campo
            // sem apagar o que a pessoa está digitando.
            if Int(text) != newDay && !focused {
                text = "\(newDay)"
                isValid?.wrappedValue = true
            }
        }
    }


}

/// Folha padrão do calendário: título, data atual, fechar e fundo
/// do app. Maior que a folha antiga para leitura e toque confortáveis.
private struct CalendarSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: title, subtitle: subtitle,
                        eyebrow: "Data", icon: "calendar") { dismiss() }
            ScrollView {
                content()
                    .padding(.horizontal, DS.space6)
                    .padding(.bottom, DS.space6)
                    .frame(maxWidth: DS.sheetContentWidth)
                    .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 680)
        #endif
    }
}


// MARK: - Donut de orçamento (3D / plano)
//
// Efeito recriado em SwiftUI puro a partir do modelo visual pedido
// pelo Junior (anel que deita com profundidade ou fica plano, fatias
// suaves com respiro). Interativo: passar o mouse/trackpad sobre a
// fatia ou a legenda destaca a categoria (fatia avança, outras
// cinza, centro com valor e percentual) e sair limpa; clique/toque
// fixa o destaque e clicar de novo (ou no centro) limpa. Nenhum
// código do modelo foi copiado. Sem som.
// Reduce Motion: sem giro, sem spring e sem entrada em sequência —
// troca de modo e destaque acontecem de forma direta.

struct DonutSlice: Identifiable, Equatable {
    let id: String
    let label: String
    let value: Double
    let color: Color

    static func == (lhs: DonutSlice, rhs: DonutSlice) -> Bool {
        lhs.id == rhs.id && lhs.label == rhs.label && lhs.value == rhs.value
    }
}

struct BudgetDonutView: View {
    let slices: [DonutSlice]
    let total: Double
    let hidden: Bool
    @Binding var is3D: Bool
    /// Tamanho do anel: 176 na tela de Despesas, menor no card da
    /// Visão geral para caber ao lado da legenda na grade.
    var donutSize: CGFloat = 176
    var legendMinWidth: CGFloat = 128
    var legendRowHeight: CGFloat = 40
    var showLegendPercent: Bool = true
    /// Linha fixa sob o total no centro (ex.: "em dezembro").
    var centerSubtitle: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Categoria fixada pelo clique/toque (clique de novo limpa).
    @State private var selectedID: String?
    /// Categoria sob o mouse/trackpad (hover): destaca enquanto o
    /// ponteiro está sobre a fatia ou a linha da legenda e limpa ao
    /// sair, sem apagar um destaque fixado pelo clique.
    @State private var hoverID: String?

    private var ringWidth: CGFloat { donutSize * 0.16 }
    private var depth: CGFloat { donutSize * 0.085 }

    /// Destaque vigente: hover manda enquanto o ponteiro está sobre
    /// o anel/legenda; fora dele, vale o clique fixado.
    private var highlightedID: String? { hoverID ?? selectedID }

    /// Fatias exibidas: no máximo 5. Acima disso as menores somam
    /// em "Outras" no anel e na legenda, para a legenda caber
    /// inteira sem rolagem interna e sem salto de altura.
    private var displaySlices: [DonutSlice] {
        guard slices.count > 5 else { return slices }
        var top = Array(slices.prefix(4))
        top.append(DonutSlice(
            id: "__outras", label: "Outras",
            value: slices.dropFirst(4).reduce(0) { $0 + $1.value },
            color: Theme.secondaryText))
        return top
    }

    private var signature: String {
        displaySlices.map { "\($0.id):\(Int($0.value.rounded()))" }.joined(separator: "|")
    }

    /// Frações de início/fim de cada fatia (0 no topo, sentido horário).
    private func fractions() -> [(slice: DonutSlice, start: Double, end: Double)] {
        guard total > 0 else { return [] }
        var cursor = 0.0
        return displaySlices.map { slice in
            let share = max(slice.value, 0) / total
            defer { cursor += share }
            return (slice, cursor, cursor + share)
        }
    }

    /// Altura fixa da legenda: 5 linhas sempre reservadas (as
    /// menores somam em "Outras"). O quadro nunca aumenta nem
    /// diminui ao trocar de mês ou interagir — o foco fica no
    /// gráfico (pedido do Junior).
    private var legendHeight: CGFloat {
        legendRowHeight * 5 + DS.space1 * 4
    }
    /// Empilhado só quando o anel é pequeno (iPhone): decisão do
    /// tamanho fixo recebido, nunca do conteúdo nem da largura
    /// disponível no momento.
    private var stacked: Bool { donutSize < 160 }

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .center, spacing: DS.spaceM) {
                    donut
                    legend
                }
                .frame(height: donutSize + DS.spaceM + legendHeight)
            } else {
                HStack(alignment: .center, spacing: DS.space3) {
                    donut
                    legend.frame(width: legendMinWidth)
                }
                .frame(height: max(donutSize, legendHeight))
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: signature) { _, _ in
            if selectedID != nil,
               !displaySlices.contains(where: { $0.id == selectedID }) {
                selectedID = nil
            }
            if hoverID != nil,
               !displaySlices.contains(where: { $0.id == hoverID }) {
                hoverID = nil
            }
        }
    }

    // MARK: Anel

    private var donut: some View {
        ZStack {
            ring
                .scaleEffect(x: is3D ? 1.04 : 1, y: is3D ? 0.84 : 1)
                .animation(reduceMotion ? nil
                           : .easeInOut(duration: 0.3),
                           value: is3D)
            centerLabel
        }
        .frame(width: donutSize, height: donutSize)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap(at: $0.location) })
        // Hover do mouse/trackpad (Mac e iPad com ponteiro): passar
        // sobre a fatia destaca; sair do anel limpa. No iPhone sem
        // ponteiro nada dispara e o toque segue como antes. O
        // destaque é só cor/posição da fatia dentro do frame fixo,
        // então não há layout shift.
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let location):
                setHover(sliceID(at: location))
            case .ended:
                setHover(nil)
            }
        }
        .accessibilityHidden(true)
    }

    private var ring: some View {
        ZStack {
            // Paredes do modo 3D: mesma fatia repetida para baixo,
            // escurecida, atrás da face superior.
            if is3D {
                ForEach(Array(stride(from: depth, through: 2, by: -2)), id: \.self) { step in
                    arcs(wall: true)
                        .offset(y: step)
                }
            }
            arcs(wall: false)
        }
        .frame(width: donutSize, height: donutSize)
    }

    private func arcs(wall: Bool) -> some View {
        let items = fractions()
        let gap = 0.006 // respiro entre fatias, em fração do círculo
        return ZStack {
            ForEach(items, id: \.slice.id) { item in
                let start = item.start + gap
                let end = max(start, item.end - gap)
                let shownEnd = end
                let dimmed = highlightedID != nil && highlightedID != item.slice.id
                Circle()
                    .trim(from: start, to: shownEnd)
                    .stroke(
                        wall
                            ? item.slice.color.opacity(dimmed ? 0.18 : 0.55)
                            : item.slice.color.opacity(dimmed ? 0.30 : 1),
                        style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                    )
                    .overlay {
                        if wall {
                            Circle()
                                .trim(from: start, to: shownEnd)
                                .stroke(Color.black.opacity(0.32),
                                        style: StrokeStyle(lineWidth: ringWidth,
                                                           lineCap: .round))
                        }
                    }
                    .rotationEffect(.degrees(-90))
                    .padding(ringWidth / 2 + 6)
            }
        }
    }



    // MARK: Centro e legenda

    private var centerLabel: some View {
        // Centro limpo e fixo: só o total do mês, sem caixa atrás
        // e sem alternar texto no destaque (pedido do Junior: a
        // caixa com texto trocando tirava a atenção do gráfico).
        // A categoria em destaque aparece na legenda, que já tem
        // nome, valor e percentual de cada fatia.
        VStack(spacing: DS.space1) {
            Text("Total")
                .font(DS.secondary.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(money(total, hidden: hidden))
                .font(Font.system(size: 22, weight: .heavy))
                .tracking(-0.4)
                .monospacedDigit()
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let centerSubtitle {
                Text(centerSubtitle)
                    .font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: donutSize - ringWidth * 2 - 6)
        .allowsHitTesting(false)
    }

    private var legend: some View {
        // Legenda estável: 5 linhas sempre reservadas, sem rolagem
        // interna e sem salto. Fonte do mesmo tamanho em repouso e
        // em destaque (só o peso muda); as demais linhas esmaecem.
        VStack(alignment: .leading, spacing: DS.space1) {
            ForEach(displaySlices) { slice in
                let dimmed = highlightedID != nil && highlightedID != slice.id
                Button {
                    toggle(slice.id)
                } label: {
                    HStack(spacing: DS.space3) {
                        Circle()
                            .fill(slice.color.opacity(dimmed ? 0.35 : 1))
                            .frame(width: 10, height: 10)
                        Text(slice.label)
                            .font(DS.secondary.weight(
                                highlightedID == slice.id ? .bold : .medium))
                            .lineLimit(1)
                        Spacer(minLength: DS.space2)
                        Text(money(slice.value, hidden: hidden))
                            .font(DS.secondary.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if showLegendPercent {
                            Text(total > 0
                                 ? "\(Int((slice.value / total * 100).rounded()))%"
                                 : "0%")
                                .font(DS.secondary.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(Color.primary)
                                .frame(width: 48, alignment: .trailing)
                        }
                    }
                    .frame(minHeight: legendRowHeight)
                    .contentShape(Rectangle())
                    .opacity(dimmed ? 0.55 : 1)
                }
                .buttonStyle(PressScaleButtonStyle())
                // Hover na linha da legenda destaca a fatia; sair
                // da linha limpa (o clique continua fixando).
                .onHover { hovering in
                    if hovering {
                        setHover(slice.id)
                    } else if hoverID == slice.id {
                        setHover(nil)
                    }
                }
                .accessibilityLabel(accessibilityText(for: slice))
                .accessibilityAddTraits(highlightedID == slice.id ? .isSelected : [])
            }
            // Linhas vazias reservadas: altura igual com 1 ou 5
            // categorias, em qualquer mês.
            ForEach(0..<max(0, 5 - displaySlices.count), id: \.self) { _ in
                Color.clear.frame(minHeight: legendRowHeight)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: legendHeight)
    }

    private func accessibilityText(for slice: DonutSlice) -> String {
        let percent = total > 0
            ? Int((slice.value / total * 100).rounded()) : 0
        if hidden {
            return "\(slice.label), \(percent)% do mês, valor oculto"
        }
        return "\(slice.label), \(money(slice.value, hidden: false)), \(percent)% do mês"
    }

    // MARK: Toque

    private func toggle(_ id: String) {
        // Sem animação: destaque discreto e imediato, nada
        // piscando nem saltando no gráfico.
        selectedID = selectedID == id ? nil : id
    }

    private func setHover(_ id: String?) {
        guard hoverID != id else { return }
        hoverID = id
    }

    /// Fatia sob um ponto do anel; nil no centro ou fora do anel.
    private func sliceID(at location: CGPoint) -> String? {
        let center = donutSize / 2
        var dx = location.x - center
        var dy = location.y - center
        // Desfaz o achatamento do modo 3D para achar a fatia certa.
        if is3D {
            dx /= 1.04
            dy /= 0.84
        }
        let radius = (dx * dx + dy * dy).squareRoot()
        let outer = donutSize / 2 - 6
        let inner = outer - ringWidth
        guard radius >= inner - 6, radius <= outer + 12 else { return nil }
        var angle = atan2(dy, dx) + Double.pi / 2
        if angle < 0 { angle += 2 * Double.pi }
        let fraction = angle / (2 * Double.pi)
        return fractions().first(where: {
            fraction >= $0.start && fraction < $0.end
        })?.slice.id
    }

    private func tap(at location: CGPoint) {
        if let hit = sliceID(at: location) {
            toggle(hit)
        } else if selectedID != nil {
            // Toque no centro (ou fora das fatias) limpa o fixado.
            toggle(selectedID!)
        }
    }
}

/// Alternância discreta 3D / plano do donut, no padrão visual do app.
struct DonutModeToggle: View {
    @Binding var is3D: Bool

    var body: some View {
        HStack(spacing: DS.space1) {
            option(title: "3D", active: is3D) { withAnimation(.snappy) { is3D = true } }
            option(title: "Plano", active: !is3D) { withAnimation(.snappy) { is3D = false } }
        }
        .padding(DS.space1)
        .background(Theme.secondaryText.opacity(0.14), in: Capsule())
    }

    private func option(title: String, active: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.chip)
                .foregroundStyle(active ? Theme.graphite : Theme.secondaryText)
                .lineLimit(1)
                .frame(width: 64, height: 28)
                .background {
                    if active {
                        Capsule().fill(Theme.vividGreen)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Gráfico \(title)")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}


// MARK: - Lixeira animada (pedido do Junior, 31/12/2026)
//
// Botão de excluir bonito, vermelho vivo: ao tocar, uma bolinha de
// papel cai dentro da lixeira, a tampa fecha e só então a ação de
// exclusão roda (o card some depois da animação). Reduce Motion:
// sem queda, ação imediata.

struct TrashDeleteButton: View {
    var label: String = "Excluir"
    /// true mostra o texto ao lado do ícone (botão largo).
    var showsTitle: Bool = false
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropping = false
    @State private var lidOpen = false
    @State private var ballOffset: CGFloat = -22
    @State private var ballOpacity: Double = 0
    @State private var hovering = false

    var body: some View {
        Button {
            guard !dropping else { return }
            if reduceMotion { action(); return }
            dropping = true
            ballOffset = -22
            ballOpacity = 1
            withAnimation(.easeOut(duration: 0.18)) { lidOpen = true }
            withAnimation(.easeIn(duration: 0.42).delay(0.10)) {
                ballOffset = 2
            }
            withAnimation(.easeIn(duration: 0.14).delay(0.44)) {
                ballOpacity = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeIn(duration: 0.16)) { lidOpen = false }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.78) {
                dropping = false
                withAnimation(.snappy) { action() }
            }
        } label: {
            HStack(spacing: DS.space2) {
                ZStack {
                    Image(systemName: lidOpen ? "trash" : "trash.fill")
                        .font(DS.iconFont)
                        .rotationEffect(.degrees(lidOpen ? -8 : 0),
                                        anchor: .topLeading)
                    // Bolinha de papel caindo na lixeira.
                    Circle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                        .offset(y: ballOffset)
                        .opacity(ballOpacity)
                        .accessibilityHidden(true)
                }
                .frame(width: 24, height: 24)
                if showsTitle {
                    Text(label).font(DS.button).lineLimit(1)
                }
            }
            .foregroundStyle(showsTitle ? Color.white : Theme.dangerRed)
            .padding(.horizontal, showsTitle ? DS.space4 : 0)
            .frame(minWidth: showsTitle ? nil : 44,
                   maxWidth: showsTitle ? .infinity : nil,
                   minHeight: DS.buttonHeight)
            .background(showsTitle ? Theme.dangerRed : Theme.dangerRedFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DS.radiusM,
                                      style: .continuous)
                .strokeBorder(Theme.dangerRed.opacity(hovering ? 0.55 : 0.25),
                              lineWidth: DS.hairline))
            .scaleEffect(hovering && !reduceMotion ? 1.04 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16),
                       value: hovering)
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .onHover { hovering = $0 }
        .accessibilityLabel(label)
    }
}

/// Card de saldo do topo (Contas, Cartões, Dívidas): moderno e
/// proporcional, no formato do mockup — gradiente verde profundo →
/// grafite, eyebrow, valor dominante e métricas secundárias em
/// linha. Altura contida, sem dominar a tela.
struct BalanceHeroCard: View {
    let eyebrow: String
    let value: Double
    var hidden: Bool = false
    var caption: String? = nil
    var metrics: [(label: String, value: String)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space3) {
            HStack(spacing: DS.space2) {
                Circle().fill(Theme.vividGreen)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(eyebrow.uppercased())
                    .font(DS.caption.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(Color.white.opacity(0.75))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            MoneyText(value: value, hidden: hidden)
                .font(Font.system(size: 36, weight: .heavy))
                .tracking(-0.6)
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            // Linha reservada: herói com ou sem legenda tem a
            // mesma altura em Contas, Cartões e Dívidas.
            Text(caption ?? " ")
                .font(DS.secondary)
                .foregroundStyle(Color.white.opacity(0.75))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityHidden(caption == nil)
            if !metrics.isEmpty {
                Hairline().opacity(0.35)
                HStack(alignment: .top, spacing: DS.space4) {
                    ForEach(Array(metrics.enumerated()), id: \.offset) { _, metric in
                        VStack(alignment: .leading, spacing: DS.space1) {
                            Text(metric.label)
                                .font(DS.caption)
                                .foregroundStyle(Color.white.opacity(0.65))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(metric.value)
                                .font(DS.secondary.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        // Colunas de largura igual: a posição de
                        // cada métrica não depende do valor vizinho.
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.mainGradient,
                    in: RoundedRectangle(cornerRadius: DS.cardRadius,
                                         style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.cardRadius,
                                  style: .continuous)
            .strokeBorder(Theme.vividGreen.opacity(0.35),
                          lineWidth: DS.hairline))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hidden ? "\(eyebrow), valor oculto"
                                   : "\(eyebrow): \(money(value, hidden: false))")
    }
}
