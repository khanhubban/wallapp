// Owner: S5
//
//  HeroTransition.swift
//  Stage 0 stub. Grow-from-tile / shrink-to-tile viewer transition.
//  Registered in the Xcode project by scripts/add_design_files.rb; S5 fills it in.
//  Until then `open` / `close` just run the plain push / pop.
//

import UIKit

final class HeroTransition {

    static let shared = HeroTransition()

    init() {}

    func open(id: String, push: () -> Void) {
        push()
    }

    func close(id: String, pop: () -> Void) {
        pop()
    }
}
