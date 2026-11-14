//
//  HeroRegistry.swift
//  StillScenes design kit (Stage 0).
//
//  Remembers which on-screen view shows which photo, so the viewer can grow out
//  of the tapped tile and shrink back into it. Views are held weakly. Main thread only.
//
//  `sourceFrame` returns nil whenever flying back would look wrong (tile not
//  registered, gone, off the window, hidden, or less than half visible) — the
//  caller must then fall back to a plain fade.
//

import UIKit

final class HeroRegistry {

    static let shared = HeroRegistry()

    /// Minimum visible fraction of a source tile for the shrink-back to target it.
    static let minimumVisibleFraction: CGFloat = 0.5

    private final class WeakView {
        weak var view: UIView?
        init(_ view: UIView) { self.view = view }
    }

    private var sources: [String: WeakView] = [:]
    private var destinations: [String: WeakView] = [:]

    /// Internal so tests can use a fresh instance; app code uses `shared`.
    init() {}

    // MARK: Sources (grid tiles)

    /// Grid cells call this on configure. A reused cell re-registering under a new id
    /// drops its old id, so a stale id never points at a recycled cell.
    func registerSource(id: String, view: UIView) {
        sources = sources.filter { key, box in
            guard let existing = box.view else { return false }
            return key == id || existing !== view
        }
        sources[id] = WeakView(view)
    }

    func unregisterSource(id: String) {
        sources[id] = nil
    }

    /// Frame of the source tile in window coordinates, or nil if it is not registered,
    /// deallocated, detached from a window, hidden (itself or any ancestor), or less
    /// than 50 % on screen.
    func sourceFrame(id: String) -> CGRect? {
        guard let view = sources[id]?.view, let window = view.window else {
            return nil
        }
        // The tile and every ancestor must be visible (a hidden parent hides the tile too).
        var node: UIView? = view
        while let current = node {
            if current.isHidden || current.alpha < 0.01 { return nil }
            node = current.superview
        }
        let frame = view.convert(view.bounds, to: nil)
        let area = frame.width * frame.height
        guard area > 0 else { return nil }
        let visible = frame.intersection(window.bounds)
        guard !visible.isNull else { return nil }
        let visibleArea = visible.width * visible.height
        guard visibleArea >= area * Self.minimumVisibleFraction else { return nil }
        return frame
    }

    /// The image the source tile is showing (its own image if it is a `UIImageView`,
    /// otherwise the first image view inside it), or nil.
    func sourceImage(id: String) -> UIImage? {
        guard let view = sources[id]?.view else { return nil }
        return Self.firstImage(in: view)
    }

    // MARK: Destinations (viewer image)

    func registerDestination(id: String, view: UIView) {
        destinations = destinations.filter { _, box in box.view != nil }
        destinations[id] = WeakView(view)
    }

    func unregisterDestination(id: String) {
        destinations[id] = nil
    }

    func destinationView(id: String) -> UIView? {
        destinations[id]?.view
    }

    // MARK: Helpers

    private static func firstImage(in view: UIView) -> UIImage? {
        if let imageView = view as? UIImageView, let image = imageView.image {
            return image
        }
        for subview in view.subviews {
            if let image = firstImage(in: subview) {
                return image
            }
        }
        return nil
    }
}
