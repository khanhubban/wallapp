//
//  LoadingView.swift
//  WallApp
//
//  Loading state: the StillScenes mark fading in on the page background (replaces the
//  placeholder diamond Lottie). No added delay; it disappears as soon as content is ready.
//

import WallApp
import SwiftUI

struct LoadingView: View {
    let theme: Theme
    let render: RenderIos
    let imageSize: CGFloat = 72

    var body: some View {
        LaunchMarkView(size: imageSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.fade)
    }
}
