// Owner: S3
//
//  HowToSetSheet.swift
//  "Set it as your wallpaper": three numbered steps and a Got it button.
//
//  Presented from the "Saved to Photos" toast (UIKit, see `HowToSetSheet.present()`) and from
//  Account › About (S4, SwiftUI `.sheet { HowToSetSheet() }`). The presentation modifiers in
//  `body` give the SwiftUI path the right height, corners and background.
//

import SwiftUI
import UIKit

struct HowToSetSheet: View {

    static let title = "Set it as your wallpaper"
    static let steps = [
        "Open the photo in Photos",
        "Tap Share, then \u{201C}Use as Wallpaper\u{201D}",
        "Pinch to frame it and tap Add",
    ]
    /// Height used before the content has been measured.
    static let estimatedHeight: CGFloat = 330

    @Environment(\.dismiss) private var dismiss
    @State private var measuredHeight: CGFloat = HowToSetSheet.estimatedHeight
    private let onDone: (() -> Void)?

    /// Public no-arg init (S4 presents it from Account).
    init() {
        self.onDone = nil
    }

    /// Used when presented from UIKit, where `dismiss` does not reach the presenter.
    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
    }

    var body: some View {
        HowToSetSheetContent(onDone: { if let onDone { onDone() } else { dismiss() } })
            .background(
                GeometryReader { proxy in
                    SwiftUI.Color.clear.preference(key: HowToSetSheetHeightKey.self, value: proxy.size.height)
                }
            )
            .onPreferenceChange(HowToSetSheetHeightKey.self) { height in
                if height > 0 { measuredHeight = height }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(SS.Palette.sheet.ignoresSafeArea())
            .presentationDetents([.height(measuredHeight)])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(SS.Radius.sheet)
            .presentationBackground(SS.Palette.sheet)
            .environment(\.colorScheme, .dark)
    }

    // MARK: - UIKit presentation

    /// Presents the sheet over whatever is on screen (used by the Saved toast).
    static func present() {
        guard let presenter = UIApplication.shared.topViewController() else { return }
        if presenter is HowToSetSheetHostingController { return }
        let controller = HowToSetSheetHostingController()
        presenter.present(controller, animated: true)
    }
}

/// The sheet's content without presentation styling (also used to measure the UIKit detent).
private struct HowToSetSheetContent: View {
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(SS.Palette.white.opacity(0.2))
                .frame(width: 44, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 18)
                .accessibilityHidden(true)

            SwiftUI.Text(HowToSetSheet.title)
                .font(SS.Typo.display(26))
                .foregroundStyle(SS.Palette.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)

            ForEach(Array(HowToSetSheet.steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: 14) {
                    SwiftUI.Text("\(index + 1)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SS.Palette.sky)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(SS.Palette.sky.opacity(0.16)))
                    SwiftUI.Text(step)
                        .font(SS.Typo.body(16))
                        .foregroundStyle(SS.Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 9)
                .accessibilityElement(children: .combine)
            }

            Button("Got it") {
                onDone()
            }
            .buttonStyle(PillButtonStyle(kind: .primary, fullWidth: true))
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
    }

}

private struct HowToSetSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// UIKit host for `HowToSetSheet` with the sheet styling (24 pt corners, dark, own grabber).
final class HowToSetSheetHostingController: UIHostingController<HowToSetSheet> {

    init() {
        super.init(rootView: HowToSetSheet(onDone: {}))
        rootView = HowToSetSheet(onDone: { [weak self] in self?.dismiss(animated: true) })
        modalPresentationStyle = .pageSheet
        view.backgroundColor = UIColor.ss.sheet
        overrideUserInterfaceStyle = .dark
        if let sheet = sheetPresentationController {
            let height = Self.fittingHeight()
            sheet.detents = [.custom(identifier: .init("howToSet")) { _ in height }]
            sheet.prefersGrabberVisible = false
            sheet.preferredCornerRadius = SS.Radius.sheet
        }
    }

    @MainActor required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Content height for the current screen width (the custom detent excludes the bottom inset).
    private static func fittingHeight() -> CGFloat {
        let width = UIApplication.shared.keyWindow?.bounds.width ?? 390
        let probe = UIHostingController(rootView: HowToSetSheetContent(onDone: {}))
        let size = probe.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let height = size.height.isFinite && size.height > 100 && size.height < 700 ? size.height : HowToSetSheet.estimatedHeight
        return height
    }
}
