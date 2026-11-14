//
//  NavigationTabBarView.swift
//  StillScenes
//
//  Floating glass capsule tab bar (For You / Explore / Account), text labels only.
//

import WallApp
import SwiftUI

struct NavigationTabBarView: View {

    /// Capsule height of the floating bar.
    static let barHeight: CGFloat = 52

    let navigationBarItems: [NavBarItemState]
    let navigationBarItemHeight: CGFloat
    let theme: Theme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(navigationBarItems.indices, id: \.self) { index in
                NavBarItemView(state: navigationBarItems[index], theme: theme)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.barHeight)
        .glassBackground(cornerRadius: Self.barHeight / 2)
        .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 8)
    }
}
