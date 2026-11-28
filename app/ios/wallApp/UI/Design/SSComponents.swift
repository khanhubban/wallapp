//
//  SSComponents.swift
//  StillScenes design kit (Stage 0): pill buttons, glass background, kicker label.
//

import SwiftUI

// MARK: - Pill button

/// Capsule button. `.primary` = light fill with dark text (main action);
/// `.glass` = white 12 % + blur with light text (secondary action over photos).
struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, glass }

    let kind: Kind
    /// Stretch to the available width (welcome / sheet buttons).
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(kind == .primary ? SS.Palette.pillInk : SS.Palette.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 22)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(background)
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed && !SS.Motion.reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }

    @ViewBuilder
    private var background: some View {
        switch kind {
        case .primary:
            Capsule().fill(SS.Palette.pill)
        case .glass:
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(SS.Palette.glass))
                .overlay(Capsule().strokeBorder(SS.Palette.hairline, lineWidth: 1))
                .environment(\.colorScheme, .dark)
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pillPrimary: PillButtonStyle { PillButtonStyle(kind: .primary) }
    static var pillGlass: PillButtonStyle { PillButtonStyle(kind: .glass) }
}

// MARK: - Glass background

/// Blurred glass panel: `.ultraThinMaterial` (dark) + white 12 % fill + white 8 % hairline.
struct GlassBackground: ViewModifier {
    var cornerRadius: CGFloat
    /// Fill over the blur. Defaults to the spec's glass (white 12 %); pass e.g.
    /// `SS.Palette.toast` or `.clear` to override.
    var tint: Color = SS.Palette.glass

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(tint))
                    .environment(\.colorScheme, .dark)
            )
            .overlay(shape.strokeBorder(SS.Palette.hairline, lineWidth: 1))
    }
}

extension View {
    func glassBackground(cornerRadius: CGFloat, tint: Color = SS.Palette.glass) -> some View {
        modifier(GlassBackground(cornerRadius: cornerRadius, tint: tint))
    }
}

// MARK: - Kicker

/// Small uppercase accent label, e.g. "FROM ORBIT · 46 PHOTOS".
struct KickerText: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(SS.Typo.kicker)
            .tracking(SS.Typo.kickerTracking)
            .foregroundStyle(SS.Palette.sky)
    }
}
