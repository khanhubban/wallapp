// Owner: S3
//
//  LockPreviewOverlay.swift
//  Lock-screen preview for the viewer: today's date and "9:41" in large light sans over the
//  photo, so the user can judge how it will look. Tap anywhere to close. The viewer fades it
//  in and out (`SS.Motion.fade`).
//

import SwiftUI

struct LockPreviewOverlay: View {

    /// "Sat 14 November" (spec: `EEE d MMMM`).
    static func dateLabel(for date: Date = Date(), locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "EEE d MMMM"
        return formatter.string(from: date)
    }

    private let onDismiss: () -> Void

    init(onDismiss: @escaping () -> Void = {}) {
        self.onDismiss = onDismiss
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Light scrim so the clock reads like the system lock screen.
            LinearGradient(
                colors: [SwiftUI.Color.black.opacity(0.28), SwiftUI.Color.clear],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                SwiftUI.Text(Self.dateLabel())
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(SS.Palette.white.opacity(0.9))
                SwiftUI.Text("9:41")
                    .font(.system(size: 96, weight: .light))
                    .monospacedDigit()
                    .foregroundStyle(SS.Palette.white.opacity(0.92))
                    .shadow(color: SwiftUI.Color.black.opacity(0.18), radius: 12, y: 2)
                Spacer()
                SwiftUI.Text("Tap anywhere to close")
                    .font(SS.Typo.body(13))
                    .foregroundStyle(SS.Palette.onPhoto)
                    .padding(.bottom, 28)
            }
            .padding(.top, 54)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lock screen preview. \(Self.dateLabel()), 9:41")
        .accessibilityHint("Double-tap to close")
        .accessibilityAddTraits(.isButton)
    }
}
