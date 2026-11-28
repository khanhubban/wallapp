// Owner: S3
//
//  WallpaperInfoSheet.swift
//  Small dark sheet opened from the viewer's ⓘ: title, credit, resolution and the NASA photo ID.
//  (These rows used to sit on the main viewer screen.)
//

import SwiftUI

struct WallpaperInfoSheet: View {

    let title: String
    let credit: String?
    /// e.g. "1440 × 3120"; row hidden when nil.
    let resolution: String?
    /// NASA photo ID (e.g. "ISS074-E-0491096"); row hidden when nil.
    let photoId: String?
    let onShare: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var measuredHeight: CGFloat = 300

    init(title: String, credit: String?, resolution: String?, photoId: String?, onShare: (() -> Void)? = nil) {
        self.title = title
        self.credit = credit
        self.resolution = resolution
        self.photoId = photoId
        self.onShare = onShare
    }

    // MARK: - Helpers (pure; used by the viewer)

    /// `nasa_iss074e0491096` → `ISS074-E-0491096` (frame digits kept exactly). Nil for non-NASA ids.
    static func nasaPhotoId(fromWallpaperId id: String) -> String? {
        let prefix = "nasa_"
        guard id.lowercased().hasPrefix(prefix) else { return nil }
        let body = id.dropFirst(prefix.count).lowercased()
        // mission = letters + digits (iss074), then "e", then the frame digits.
        guard let match = body.range(of: "^[a-z]+[0-9]+e[0-9]+$", options: .regularExpression),
              match == body.startIndex..<body.endIndex else { return nil }
        let letters = body.prefix { $0.isLetter }
        let afterLetters = body.dropFirst(letters.count)
        let missionDigits = afterLetters.prefix { $0.isNumber }
        let rest = afterLetters.dropFirst(missionDigits.count)
        guard rest.first == "e" else { return nil }
        let frame = rest.dropFirst()
        guard !frame.isEmpty else { return nil }
        return "\(letters.uppercased())\(missionDigits)-E-\(frame)"
    }

    /// Pulls "W × H" out of a label such as "Full-Res • 1440 x 3120".
    static func resolution(fromLabel label: String) -> String? {
        guard let range = label.range(of: "[0-9]+\\s*[x×]\\s*[0-9]+", options: .regularExpression) else { return nil }
        let numbers = label[range].split(whereSeparator: { !$0.isNumber })
        guard numbers.count == 2 else { return nil }
        return "\(numbers[0]) × \(numbers[1])"
    }

    // MARK: - View

    var body: some View {
        content
            .background(
                GeometryReader { proxy in
                    SwiftUI.Color.clear.preference(key: InfoSheetHeightKey.self, value: proxy.size.height)
                }
            )
            .onPreferenceChange(InfoSheetHeightKey.self) { height in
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

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(SS.Palette.white.opacity(0.2))
                .frame(width: 44, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 18)
                .accessibilityHidden(true)

            KickerText("About this photo")
                .padding(.bottom, 8)

            SwiftUI.Text(title)
                .font(SS.Typo.display(26))
                .foregroundStyle(SS.Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let credit, !credit.isEmpty {
                SwiftUI.Text(credit)
                    .font(SS.Typo.body(15))
                    .foregroundStyle(SS.Palette.ink2)
                    .padding(.top, 4)
            }

            VStack(spacing: 0) {
                if let resolution {
                    row(label: "Resolution", value: resolution)
                }
                if let photoId {
                    row(label: "NASA photo ID", value: photoId)
                }
            }
            .padding(.top, 14)

            HStack(spacing: 10) {
                Button("Done") { dismiss() }
                    .buttonStyle(PillButtonStyle(kind: .primary, fullWidth: true))
                if let onShare {
                    Button("Share") {
                        dismiss()
                        // Let the sheet go before the share sheet appears.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { onShare() }
                    }
                    .buttonStyle(PillButtonStyle(kind: .glass, fullWidth: true))
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
    }

    private func row(label: String, value: String) -> some View {
        HStack {
            SwiftUI.Text(label)
                .font(SS.Typo.body(15))
                .foregroundStyle(SS.Palette.ink3)
            Spacer(minLength: 12)
            SwiftUI.Text(value)
                .font(SS.Typo.body(15))
                .monospacedDigit()
                .foregroundStyle(SS.Palette.ink)
                .textSelection(.enabled)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SS.Palette.hairline).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct InfoSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
