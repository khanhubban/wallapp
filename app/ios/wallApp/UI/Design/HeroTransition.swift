// Owner: S5
//
//  HeroTransition.swift
//  StillScenes motion (Task 11).
//
//  The photo grows out of the tapped grid tile into the full-screen viewer, and shrinks
//  back into the tile on close. Everything is drawn in a short-lived overlay on top of the
//  app's window, so it works the same whether the screens underneath are SwiftUI or UIKit:
//
//    open  — freeze the grid (snapshot), call `push()` with no animation of its own, grow a
//            copy of the tile's photo to full screen with `SS.Motion` spring, wait until the
//            viewer's real image view is on screen, then cross-fade the overlay away.
//    close — cover the viewer with its photo, call `pop()` with no animation of its own and
//            shrink the photo back into the tile. If the tile is gone, scrolled away or less
//            than half visible (`sourceFrame == nil`), the viewer just fades out instead.
//
//  Reduce Motion: both directions become a plain cross-fade (`Timing.fadeDuration`).
//  `crossFade(_:)` gives any other navigation change the same soft fade.
//
//  The overlay never takes touches and is removed on every path: normal completion, a new
//  transition starting, the destination never appearing (timeout), the app going to the
//  background, and a watchdog as a last resort.
//
//  Pure UIKit: this file is also compiled into `wallAppTests`, so it may only use UIKit,
//  `SS` (SSTheme) and `HeroRegistry` — no Kotlin `WallApp` framework, no Router. Main thread only.
//

import UIKit

/// What the transition needs from the hero registry. `HeroRegistry` satisfies it; tests
/// inject a fake.
protocol HeroViewProviding: AnyObject {
    /// Tile frame in window coordinates, or nil when flying back to it would look wrong.
    func sourceFrame(id: String) -> CGRect?
    func sourceImage(id: String) -> UIImage?
    func destinationView(id: String) -> UIView?
}

extension HeroRegistry: HeroViewProviding {}

final class HeroTransition {

    static let shared = HeroTransition()

    enum Path: Equatable {
        /// Photo grows from / shrinks into the tile.
        case hero
        /// Plain cross-fade (Reduce Motion, no tile on screen, no image).
        case fade
    }

    struct Timing {
        /// SwiftUI-style spring (`response` / `dampingFraction`), same as `SS.Motion.spring`.
        var springResponse: TimeInterval
        var springDamping: CGFloat
        /// Cross-fades: Reduce Motion, the no-tile fallback, the final overlay → viewer reveal,
        /// and `crossFade(_:)`.
        var fadeDuration: TimeInterval
        /// After the grow, how long to wait for the viewer's image before revealing anyway.
        var destinationTimeout: TimeInterval
        /// On the fade path, how long to wait for the viewer before starting the fade.
        var fadeDestinationWait: TimeInterval
        /// Close: how long the viewer's title and buttons take to fade out as the shrink starts.
        var chromeFadeDuration: TimeInterval
        /// Hard cap on any transition; the overlay is force-removed after this.
        var watchdog: TimeInterval

        static let standard = Timing(
            springResponse: SS.Motion.springResponse,
            springDamping: SS.Motion.springDamping,
            fadeDuration: 0.35,
            destinationTimeout: 3,
            fadeDestinationWait: 0.25,
            chromeFadeDuration: 0.18,
            watchdog: 5
        )
    }

    /// Tile corner radius (globals: tiles 12 pt).
    static let tileCornerRadius: CGFloat = 12
    /// Above every sibling of the window's root (presented controllers live there too).
    static let overlayZPosition: CGFloat = 10_000

    // MARK: Dependencies

    private let registry: HeroViewProviding
    private let hostWindow: () -> UIWindow?
    private let reduceMotion: () -> Bool
    private let timing: Timing

    // MARK: State (tests read these)

    /// The path the most recent `open` / `close` took.
    private(set) var lastPath: Path?
    /// The overlay currently on screen, if any.
    var overlayView: UIView? { active?.container }
    var isAnimating: Bool { active != nil }

    private final class Active {
        let container: UIView
        var animators: [UIViewPropertyAnimator] = []
        var timers: [Timer] = []
        init(container: UIView) { self.container = container }
    }

    private var active: Active?
    private var backgroundObserver: NSObjectProtocol?

    /// - Parameters:
    ///   - registry: where tiles and the viewer image are registered.
    ///   - window: the window to draw the overlay in (default: the app's key window).
    ///   - reduceMotion: Reduce Motion switch (default: the system setting).
    init(
        registry: HeroViewProviding = HeroRegistry.shared,
        window: @escaping () -> UIWindow? = HeroTransition.appKeyWindow,
        reduceMotion: @escaping () -> Bool = { SS.Motion.reduceMotion },
        timing: Timing = .standard
    ) {
        self.registry = registry
        self.hostWindow = window
        self.reduceMotion = reduceMotion
        self.timing = timing
        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cancelInFlight()
        }
    }

    deinit {
        if let backgroundObserver {
            NotificationCenter.default.removeObserver(backgroundObserver)
        }
    }

    // MARK: Open

    /// Grows the tile registered under `id` into the viewer. `push` must show the viewer
    /// WITHOUT its own animation; it is always called exactly once, synchronously.
    func open(id: String, push: () -> Void) {
        cancelInFlight()
        guard let window = hostWindow() else {
            lastPath = nil
            push()
            return
        }
        let bounds = window.bounds
        // Frozen picture of the grid: the viewer appears underneath at once (no push
        // animation), so the overlay has to keep showing the grid until the photo has grown.
        let backdrop = window.snapshotView(afterScreenUpdates: false)
        let current = begin(in: window)
        if let backdrop {
            backdrop.frame = bounds
            current.container.addSubview(backdrop)
        }

        if !reduceMotion(),
           let frame = registry.sourceFrame(id: id),
           let image = registry.sourceImage(id: id) {
            lastPath = .hero
            let dim = UIView(frame: bounds)
            dim.backgroundColor = UIColor.ss.bg
            dim.alpha = 0
            current.container.addSubview(dim)
            let photo = Self.makePhotoView(image: image, frame: window.convert(frame, from: nil))
            photo.layer.cornerRadius = Self.tileCornerRadius
            current.container.addSubview(photo)

            push()

            let grow = springAnimator()
            grow.addAnimations {
                photo.frame = bounds
                photo.layer.cornerRadius = 0
                dim.alpha = 1
            }
            grow.addCompletion { [weak self, weak current] _ in
                guard let self, let current else { return }
                self.waitForDestination(id: id, timeout: self.timing.destinationTimeout, in: current) {
                    self.fadeOutAndFinish(current)
                }
            }
            current.animators.append(grow)
            grow.startAnimation()
        } else {
            lastPath = .fade
            push()
            waitForDestination(id: id, timeout: timing.fadeDestinationWait, in: current) { [weak self, weak current] in
                guard let self, let current else { return }
                self.fadeOutAndFinish(current)
            }
        }
    }

    // MARK: Close

    /// Shrinks the viewer's photo back into the tile registered under `id`, or fades the
    /// viewer out when the tile is not on screen. `pop` must dismiss the viewer WITHOUT its
    /// own animation; it is always called exactly once, synchronously.
    func close(id: String, pop: () -> Void) {
        cancelInFlight()
        guard let window = hostWindow() else {
            lastPath = nil
            pop()
            return
        }
        let bounds = window.bounds
        let destination = registry.destinationView(id: id)
        let target = reduceMotion() ? nil : registry.sourceFrame(id: id)
        let image = target == nil ? nil
            : (destination.flatMap(Self.firstImage(in:)) ?? registry.sourceImage(id: id))

        if let target, let image {
            lastPath = .hero
            // Picture of the viewer exactly as it is now (photo + title + buttons): shown on top
            // first so nothing pops, then faded out quickly while the photo shrinks.
            let chromeSnapshot = window.snapshotView(afterScreenUpdates: false)
            let current = begin(in: window)
            // Opaque backdrop that fades to the grid together with the shrink.
            let dim = UIView(frame: bounds)
            dim.backgroundColor = UIColor.ss.bg
            current.container.addSubview(dim)
            let start = destination.flatMap { Self.visibleFrame(of: $0, in: window) } ?? bounds
            let photo = Self.makePhotoView(image: image, frame: start)
            current.container.addSubview(photo)
            if let chromeSnapshot {
                chromeSnapshot.frame = bounds
                current.container.addSubview(chromeSnapshot)
            }
            // `pop` removes the viewer a little later (SwiftUI state change); hide it now so
            // the fading backdrop reveals the grid, not the viewer's title and buttons.
            if let destination, let root = Self.presentedRoot(of: destination, in: window) {
                root.isHidden = true
            }

            pop()

            let shrink = springAnimator()
            shrink.addAnimations {
                photo.frame = window.convert(target, from: nil)
                photo.layer.cornerRadius = Self.tileCornerRadius
                dim.alpha = 0
            }
            shrink.addCompletion { [weak self, weak current] _ in
                guard let self, let current else { return }
                self.finish(current)
            }
            current.animators.append(shrink)
            shrink.startAnimation()
            if let chromeSnapshot {
                let chromeFade = UIViewPropertyAnimator(duration: timing.chromeFadeDuration, curve: .easeOut) {
                    chromeSnapshot.alpha = 0
                }
                current.animators.append(chromeFade)
                chromeFade.startAnimation()
            }
        } else {
            lastPath = .fade
            crossFadeNow(in: window, change: pop)
        }
    }

    // MARK: Cross-fade for other navigation

    /// Soft fade for any other screen change: freezes the current screen, runs `change`
    /// (which must not animate itself), then fades the frozen picture away.
    /// If a transition is already running, `change` just runs underneath it.
    func crossFade(_ change: () -> Void) {
        guard active == nil, let window = hostWindow() else {
            change()
            return
        }
        crossFadeNow(in: window, change: change)
    }

    /// Removes any overlay immediately (no animation). Safe to call at any time.
    func cancelInFlight() {
        guard let current = active else { return }
        finish(current)
    }

    // MARK: Internals

    private func crossFadeNow(in window: UIWindow, change: () -> Void) {
        let current = begin(in: window)
        let cover: UIView
        if let snapshot = window.snapshotView(afterScreenUpdates: false) {
            cover = snapshot
        } else {
            cover = UIView()
            cover.backgroundColor = UIColor.ss.bg
        }
        cover.frame = window.bounds
        current.container.addSubview(cover)
        change()
        // Start on the next run-loop turn so the new screen has been laid out underneath.
        let start = Timer(timeInterval: 0, repeats: false) { [weak self, weak current] _ in
            guard let self, let current else { return }
            self.fadeOutAndFinish(current)
        }
        RunLoop.main.add(start, forMode: .common)
        current.timers.append(start)
    }

    private func begin(in window: UIWindow) -> Active {
        let container = UIView(frame: window.bounds)
        container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.isUserInteractionEnabled = false
        container.backgroundColor = .clear
        container.clipsToBounds = true
        container.layer.zPosition = Self.overlayZPosition
        container.accessibilityIdentifier = "HeroTransition.overlay"
        window.addSubview(container)
        let current = Active(container: container)
        active = current
        let watchdog = Timer(timeInterval: timing.watchdog, repeats: false) { [weak self, weak current] _ in
            guard let self, let current else { return }
            self.finish(current)
        }
        RunLoop.main.add(watchdog, forMode: .common)
        current.timers.append(watchdog)
        return current
    }

    private func fadeOutAndFinish(_ current: Active) {
        guard active === current else { return }
        let fade = UIViewPropertyAnimator(duration: timing.fadeDuration, curve: .easeOut) {
            current.container.alpha = 0
        }
        fade.addCompletion { [weak self, weak current] _ in
            guard let self, let current else { return }
            self.finish(current)
        }
        current.animators.append(fade)
        fade.startAnimation()
    }

    /// Ends `current`: stops its animators and timers and removes its overlay.
    private func finish(_ current: Active) {
        current.timers.forEach { $0.invalidate() }
        current.timers.removeAll()
        let animators = current.animators
        current.animators.removeAll()
        for animator in animators where animator.state == .active {
            animator.stopAnimation(true)
        }
        current.container.removeFromSuperview()
        if active === current {
            active = nil
        }
    }

    /// Calls `then` once the viewer's image view is on screen with an image, or after `timeout`.
    private func waitForDestination(id: String, timeout: TimeInterval, in current: Active, then: @escaping () -> Void) {
        guard active === current else { return }
        if isDestinationReady(id: id) {
            then()
            return
        }
        let deadline = Date().addingTimeInterval(timeout)
        let poll = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self, weak current] timer in
            guard let self, let current, self.active === current else {
                timer.invalidate()
                return
            }
            if self.isDestinationReady(id: id) || Date() >= deadline {
                timer.invalidate()
                then()
            }
        }
        RunLoop.main.add(poll, forMode: .common)
        current.timers.append(poll)
    }

    private func isDestinationReady(id: String) -> Bool {
        guard let view = registry.destinationView(id: id),
              view.window != nil,
              !view.bounds.isEmpty else {
            return false
        }
        return Self.firstImage(in: view) != nil
    }

    private func springAnimator() -> UIViewPropertyAnimator {
        // SwiftUI `.spring(response:dampingFraction:)` in UIKit terms (mass 1).
        let response = max(timing.springResponse, 0.01)
        let stiffness = pow(2 * .pi / response, 2)
        let damping = 4 * .pi * timing.springDamping / response
        let parameters = UISpringTimingParameters(
            mass: 1,
            stiffness: stiffness,
            damping: damping,
            initialVelocity: .zero
        )
        let animator = UIViewPropertyAnimator(duration: response, timingParameters: parameters)
        animator.isUserInteractionEnabled = false
        return animator
    }

    private static func makePhotoView(image: UIImage, frame: CGRect) -> UIImageView {
        let photo = UIImageView(image: image)
        photo.contentMode = .scaleAspectFill
        photo.clipsToBounds = true
        photo.layer.cornerCurve = .continuous
        photo.frame = frame
        return photo
    }

    /// The top-level view of the presented screen `view` lives in (the direct child of the window).
    private static func presentedRoot(of view: UIView, in window: UIWindow) -> UIView? {
        var node: UIView? = view
        while let current = node, current.superview !== window {
            node = current.superview
        }
        guard let root = node, root.accessibilityIdentifier != "HeroTransition.overlay" else { return nil }
        return root
    }

    /// The view's frame in window coordinates if at least part of it is on screen.
    private static func visibleFrame(of view: UIView, in window: UIWindow) -> CGRect? {
        guard view.window === window, !view.isHidden else { return nil }
        let frame = view.convert(view.bounds, to: nil)
        guard !frame.isEmpty, frame.intersects(window.bounds) else { return nil }
        return frame
    }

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

    /// The foreground scene's key window.
    static func appKeyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let ordered = scenes.filter { $0.activationState == .foregroundActive }
            + scenes.filter { $0.activationState != .foregroundActive }
        for scene in ordered {
            if let key = scene.windows.first(where: { $0.isKeyWindow }) {
                return key
            }
        }
        return ordered.first?.windows.first
    }
}
