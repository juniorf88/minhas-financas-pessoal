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
    /// Cartão de conteúdo translúcido (vidro regular no 26+, material antes).
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 20) -> some View {
        if #available(iOS 26, macOS 26, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08))
                )
        }
    }

    /// Controle flutuante em pílula/círculo com vidro interativo e tinta verde.
    @ViewBuilder
    func glassPill(tinted: Bool = false) -> some View {
        if #available(iOS 26, macOS 26, *) {
            if tinted {
                self.glassEffect(.regular.tint(Theme.vividGreen).interactive(), in: .capsule)
            } else {
                self.glassEffect(.regular.interactive(), in: .capsule)
            }
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
        }
    }

    /// Fundo da tela: gradiente sutil verde/grafite para o vidro aparecer,
    /// sem comprometer a legibilidade do conteúdo.
    func appBackground() -> some View {
        background {
            LinearGradient(
                colors: [
                    Theme.vividGreen.opacity(0.14),
                    Color.clear,
                    Theme.graphite.opacity(0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
    }
}

/// Botão primário: .glassProminent no 26+, .borderedProminent antes.
struct PrimaryButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.buttonStyle(.glassProminent).tint(Theme.deepGreen)
        } else {
            content.buttonStyle(.borderedProminent).tint(Theme.deepGreen)
        }
    }
}

/// Botão secundário: .glass no 26+, .bordered antes.
struct SecondaryButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.buttonStyle(.glass)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

extension View {
    func primaryButton() -> some View { modifier(PrimaryButtonModifier()) }
    func secondaryButton() -> some View { modifier(SecondaryButtonModifier()) }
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
