//
//  NavBarItemView.swift
//  StillScenes
//
//  One label in the floating tab bar: active = white semibold, inactive = secondary ink (readable over photos).
//

import WallApp
import SwiftUI

struct NavBarItemView: View {

    let state: NavBarItemState
    let theme: Theme

    var body: some View {
        let label = state.text?.string ?? ""
        Text(label)
            .font(.system(size: 13, weight: state.isSelected ? .semibold : .regular))
            .foregroundStyle(state.isSelected ? SS.Palette.white : SS.Palette.ink2)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                state.onClick()
            }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(state.isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
