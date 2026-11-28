// Owner: S1
//
//  LaunchMarkView.swift
//  StillScenes launch / loading mark: the planet-over-horizon tile from site/favicon.svg,
//  drawn in SwiftUI on the page background. Fades in over 0.4 s (a fade is allowed under
//  Reduce Motion) and adds no delay of its own: it is shown only while loading needs it.
//

import SwiftUI

struct LaunchMarkView: View {
    /// Side of the rounded tile, in points.
    var size: CGFloat = 72
    /// Fill the whole area with the page background (`SS.Palette.bg`).
    var fillsBackground: Bool = true

    @State private var visible = false

    init(size: CGFloat = 72, fillsBackground: Bool = true) {
        self.size = size
        self.fillsBackground = fillsBackground
    }

    var body: some View {
        ZStack {
            if fillsBackground {
                SS.Palette.bg.ignoresSafeArea()
            }
            StillScenesMark()
                .frame(width: size, height: size)
                .opacity(visible ? 1 : 0)
                .accessibilityLabel(Text("StillScenes"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(SS.Motion.fade) { visible = true }
        }
    }
}

/// The favicon mark: a rounded tile (radius 18/64 of its side) with a thin glowing horizon band
/// and a pale planet above it. Geometry and colours are copied from `site/favicon.svg`
/// (brand artwork, so its colours live here rather than in `SS.Palette`).
struct StillScenesMark: View {
    private enum Art {
        static let space = Color(uiColor: UIColor(ssHex: 0x0B1020))
        static let horizonDeep = Color(uiColor: UIColor(ssHex: 0x2A5F9E))
        static let horizonGlow = Color(uiColor: UIColor(ssHex: 0x8FC0FF))
        static let planet = Color(uiColor: UIColor(ssHex: 0xF7F3E6))
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let shape = RoundedRectangle(cornerRadius: side * 18 / 64, style: .continuous)
            ZStack(alignment: .topLeading) {
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Art.space, location: 0),
                            .init(color: Art.space, location: 0.55),
                            .init(color: Art.horizonDeep, location: 0.56),
                            .init(color: Art.horizonGlow, location: 0.64),
                            .init(color: Art.space, location: 0.72),
                            .init(color: Art.space, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                // Planet: centre (32, 19), radius 7 on the 64-unit grid.
                Circle()
                    .fill(Art.planet)
                    .frame(width: side * 14 / 64, height: side * 14 / 64)
                    .offset(x: side * (32 - 7) / 64, y: side * (19 - 7) / 64)
            }
            .frame(width: side, height: side)
            .clipShape(shape)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#if DEBUG
struct LaunchMarkView_Previews: PreviewProvider {
    static var previews: some View {
        LaunchMarkView()
    }
}
#endif
