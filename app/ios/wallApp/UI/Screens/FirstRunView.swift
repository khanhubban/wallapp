//
//  FirstRunView.swift
//  WallApp
//
//  Hosts the Compose first run (welcome + consent). Before the Compose screen draws, it hands
//  the welcome screen what Compose cannot reach on its own (see `WelcomeConfig` in SignUp.kt):
//  the three bundled welcome photos and the iOS Reduce Motion setting.
//

import WallApp
import SwiftUI
import UIKit

struct FirstRunView: View {
    let viewState: FirstRunViewState
    let theme: Theme
    let render: RenderIos

    var body: some View {
        let _ = Self.configureWelcome
        ZStack {
            SS.Palette.bg.ignoresSafeArea()
            if viewState is FirstRunViewState.Success {
                ContentViewCompose(screenArgument: ScreenArgument.FirstRunScreenArgument())
            } else {
                LoadingView(theme: theme, render: render)
            }
        }
        // Start downloading the "Pick what you love" covers now, so they are ready when the
        // grid opens after consent.
        .onAppear { SSCategoryCovers.prefetchEarly() }
        .onReceive(
            NotificationCenter.default.publisher(for: UIAccessibility.reduceMotionStatusDidChangeNotification)
        ) { _ in
            WelcomeConfig.shared.reduceMotion = UIAccessibility.isReduceMotionEnabled
        }
    }

    /// Runs once, the first time the first run is shown.
    private static let configureWelcome: Void = {
        let config = WelcomeConfig.shared
        config.photos = WelcomePhotos.shared.all
        config.reduceMotion = UIAccessibility.isReduceMotionEnabled
    }()
}
