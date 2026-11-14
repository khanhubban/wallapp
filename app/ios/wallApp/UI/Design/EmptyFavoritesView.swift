// Owner: S2
//
//  EmptyFavoritesView.swift
//  StillScenes — empty state for the Liked / Favourites list (upgrade 8).
//
//  A quiet heart, one line, and a dismissible "Sign in to sync across devices" card.
//  Favourites work without an account (they stay on the phone); the card is only an offer.
//  The card is hidden once dismissed (UserDefaults `ss.favSyncHintDismissed`) or when signed in.
//

import SwiftUI

struct EmptyFavoritesView: View {

    static let syncHintDismissedKey = "ss.favSyncHintDismissed"

    /// Show the sync card at all (false when the user is already signed in).
    var showsSyncHint: Bool
    /// Tapping the card (opens the sign-in choices on the Account tab).
    var onSyncTap: (() -> Void)?

    @AppStorage(EmptyFavoritesView.syncHintDismissedKey) private var syncHintDismissed = false

    init(showsSyncHint: Bool = true, onSyncTap: (() -> Void)? = nil) {
        self.showsSyncHint = showsSyncHint
        self.onSyncTap = onSyncTap
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "heart")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(SS.Palette.ink3)
                .padding(.bottom, 14)
                .accessibilityHidden(true)

            Text("Tap ♡ on any photo to keep it here.")
                .font(SS.Typo.body(15))
                .foregroundStyle(SS.Palette.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if showsSyncHint && !syncHintDismissed {
                syncCard
                    .padding(.top, 28)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .animation(SS.Motion.fade, value: syncHintDismissed)
    }

    private var syncCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "icloud")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(SS.Palette.sky)
                .accessibilityHidden(true)

            Button {
                onSyncTap?()
            } label: {
                Text("Sign in to sync across devices")
                    .font(SS.Typo.body(14, weight: .medium))
                    .foregroundStyle(SS.Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                syncHintDismissed = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SS.Palette.ink3)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous)
                .fill(SS.Palette.sheet)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous)
                .strokeBorder(SS.Palette.hairline, lineWidth: 1)
        )
    }
}
