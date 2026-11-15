// Owner: S5
//
//  HeroTransitionTests.swift
//  Review focus #3 / #4: Reduce Motion and a tile that left the screen must give a fade,
//  and the overlay must never be left behind.
//

import XCTest
import UIKit
// No `@testable import wallApp` (module name clashes with the Kotlin `WallApp`
// framework); the sources under test are compiled into this target instead.

private final class FakeHeroRegistry: HeroViewProviding {
    var frames: [String: CGRect] = [:]
    var images: [String: UIImage] = [:]
    var destinations: [String: UIView] = [:]

    func sourceFrame(id: String) -> CGRect? { frames[id] }
    func sourceImage(id: String) -> UIImage? { images[id] }
    func destinationView(id: String) -> UIView? { destinations[id] }
}

final class HeroTransitionTests: XCTestCase {

    private var registry: FakeHeroRegistry!
    private var window: UIWindow!
    private var reduceMotion = false

    /// Short timings so the tests finish quickly; the logic is the same.
    private let fastTiming = HeroTransition.Timing(
        springResponse: 0.05,
        springDamping: 0.9,
        fadeDuration: 0.05,
        destinationTimeout: 0.2,
        fadeDestinationWait: 0.05,
        chromeFadeDuration: 0.03,
        watchdog: 2
    )

    override func setUp() {
        super.setUp()
        registry = FakeHeroRegistry()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.isHidden = false
        reduceMotion = false
    }

    override func tearDown() {
        window.isHidden = true
        window = nil
        registry = nil
        super.tearDown()
    }

    private func makeTransition() -> HeroTransition {
        HeroTransition(
            registry: registry,
            window: { [weak self] in self?.window },
            reduceMotion: { [weak self] in self?.reduceMotion ?? false },
            timing: fastTiming
        )
    }

    private func overlayCount() -> Int {
        window.subviews.filter { $0.accessibilityIdentifier == "HeroTransition.overlay" }.count
    }

    private func tileImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 10, height: 20)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 10, height: 20))
        }
    }

    /// Adds a viewer image view to the window and registers it as the destination.
    private func showViewer(id: String) {
        let viewer = UIImageView(image: tileImage())
        viewer.frame = window.bounds
        window.addSubview(viewer)
        registry.destinations[id] = viewer
    }

    private func waitUntilOverlayGone(_ transition: HeroTransition, timeout: TimeInterval = 2) {
        let gone = expectation(description: "overlay removed")
        func check() {
            if transition.overlayView == nil && overlayCount() == 0 {
                gone.fulfill()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.02, execute: check)
            }
        }
        check()
        wait(for: [gone], timeout: timeout)
    }

    // MARK: Close

    func testCloseWithoutSourceFrameTakesFadePath() {
        let transition = makeTransition()
        showViewer(id: "a")
        registry.images["a"] = tileImage()   // image known, but tile not on screen
        var pops = 0

        transition.close(id: "a") { pops += 1 }

        XCTAssertEqual(pops, 1)
        XCTAssertEqual(transition.lastPath, .fade)
        XCTAssertEqual(overlayCount(), 1, "the viewer fades out under an overlay")
        waitUntilOverlayGone(transition)
    }

    func testCloseWithVisibleTileShrinksAndRemovesOverlay() {
        let transition = makeTransition()
        showViewer(id: "a")
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()
        var pops = 0

        transition.close(id: "a") { pops += 1 }

        XCTAssertEqual(pops, 1)
        XCTAssertEqual(transition.lastPath, .hero)
        waitUntilOverlayGone(transition)
    }

    func testCloseWithReduceMotionFades() {
        reduceMotion = true
        let transition = makeTransition()
        showViewer(id: "a")
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()

        transition.close(id: "a") {}

        XCTAssertEqual(transition.lastPath, .fade)
        waitUntilOverlayGone(transition)
    }

    // MARK: Open

    func testOpenGrowsAndRemovesOverlayWhenDone() {
        let transition = makeTransition()
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()
        var pushes = 0

        transition.open(id: "a") {
            pushes += 1
            showViewer(id: "a")
        }

        XCTAssertEqual(pushes, 1)
        XCTAssertEqual(transition.lastPath, .hero)
        XCTAssertNotNil(transition.overlayView, "the photo grows in an overlay")
        XCTAssertFalse(transition.overlayView?.isUserInteractionEnabled ?? true, "overlay never takes touches")
        waitUntilOverlayGone(transition)
    }

    func testOpenWhosePushIsCancelledStillRemovesOverlay() {
        // push() shows nothing (Router refused / viewer never registers): wait times out,
        // then the overlay fades away anyway.
        let transition = makeTransition()
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()

        transition.open(id: "a") {}

        XCTAssertEqual(transition.lastPath, .hero)
        waitUntilOverlayGone(transition)
    }

    func testOpenInterruptedByCloseLeavesNoOrphanOverlay() {
        let transition = makeTransition()
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()
        transition.open(id: "a") { showViewer(id: "a") }
        XCTAssertEqual(overlayCount(), 1)

        transition.close(id: "a") {}

        XCTAssertEqual(overlayCount(), 1, "the open overlay is replaced, not stacked")
        waitUntilOverlayGone(transition)
    }

    func testOpenWithoutSourceFrameFades() {
        let transition = makeTransition()

        transition.open(id: "a") { showViewer(id: "a") }

        XCTAssertEqual(transition.lastPath, .fade)
        waitUntilOverlayGone(transition)
    }

    func testOpenWithReduceMotionFades() {
        reduceMotion = true
        let transition = makeTransition()
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()

        transition.open(id: "a") { showViewer(id: "a") }

        XCTAssertEqual(transition.lastPath, .fade)
        waitUntilOverlayGone(transition)
    }

    // MARK: Other

    func testCancelInFlightRemovesOverlayAtOnce() {
        let transition = makeTransition()
        registry.frames["a"] = CGRect(x: 20, y: 40, width: 100, height: 150)
        registry.images["a"] = tileImage()
        transition.open(id: "a") {}
        XCTAssertNotNil(transition.overlayView)

        transition.cancelInFlight()

        XCTAssertNil(transition.overlayView)
        XCTAssertEqual(overlayCount(), 0)
    }

    func testCrossFadeRunsChangeOnceAndRemovesOverlay() {
        let transition = makeTransition()
        var changes = 0

        transition.crossFade { changes += 1 }

        XCTAssertEqual(changes, 1)
        waitUntilOverlayGone(transition)
    }

    func testNoWindowStillRunsPushAndPop() {
        let transition = HeroTransition(registry: registry, window: { nil }, reduceMotion: { false }, timing: fastTiming)
        var calls = 0

        transition.open(id: "a") { calls += 1 }
        transition.close(id: "a") { calls += 1 }

        XCTAssertEqual(calls, 2)
        XCTAssertNil(transition.overlayView)
    }
}
