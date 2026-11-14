import XCTest

/// Walks the main screens of the app and saves a screenshot of each.
/// Output dir: env SCREEN_TOUR_DIR (pass as TEST_RUNNER_SCREEN_TOUR_DIR); also kept as XCTAttachments.
final class ScreenTourUITests: XCTestCase {
    let app = XCUIApplication()
    var outDir: URL?

    override func setUpWithError() throws {
        continueAfterFailure = true
        if let p = ProcessInfo.processInfo.environment["SCREEN_TOUR_DIR"], !p.isEmpty {
            outDir = URL(fileURLWithPath: p, isDirectory: true)
            try? FileManager.default.createDirectory(at: outDir!, withIntermediateDirectories: true)
        }
    }

    func shot(_ name: String, wait: TimeInterval = 3) {
        Thread.sleep(forTimeInterval: wait)
        let s = XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: s)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        if let d = outDir {
            try? s.pngRepresentation.write(to: d.appendingPathComponent("\(name).png"))
        }
    }

    func tap(_ x: Double, _ y: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    func dumpTree(_ label: String) {
        let a = XCTAttachment(string: app.debugDescription)
        a.name = "tree-\(label)"
        a.lifetime = .keepAlways
        add(a)
        if let d = outDir {
            try? app.debugDescription.write(to: d.appendingPathComponent("tree-\(label).txt"), atomically: true, encoding: .utf8)
        }
    }

    func allowNotificationsIfShown() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = sb.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 6) { allow.tap() }
    }

    // Bottom tabs (Compose UI is not in the accessibility tree, so we use normalized coordinates).
    func tabForYou() { tap(0.27, 0.94) }
    func tabExplore() { tap(0.49, 0.94) }
    func tabAccount() { tap(0.72, 0.94) }
    func back() { tap(0.05, 0.09) }

    func testScreenTour() throws {
        app.launchArguments += ["resetData"]
        app.launch()
        shot("01-welcome", wait: 12)
        tap(0.5, 0.923)                       // Skip for now
        shot("02-consent", wait: 4)
        tap(0.87, 0.77)                       // Accept Terms toggle
        tap(0.5, 0.87)                        // Continue
        allowNotificationsIfShown()
        shot("03-artist-picker", wait: 3)
        tap(0.26, 0.32)                       // pick first artist
        shot("04-artist-selected", wait: 1)
        Thread.sleep(forTimeInterval: 5)
        tabForYou()
        shot("05-for-you-suggested", wait: 6)
        tap(0.5, 0.175)                       // Liked sub-tab
        shot("06-for-you-liked", wait: 3)
        tap(0.84, 0.175)                      // Library sub-tab
        shot("07-for-you-library", wait: 3)
        tabExplore()
        shot("08-explore", wait: 6)
        tap(0.5, 0.40)                        // carousel item -> collection / wallpaper
        shot("09-collection-detail", wait: 6)
        tap(0.26, 0.45)                       // first wallpaper in the grid
        shot("10-wallpaper-detail", wait: 6)
        tap(0.5, 0.72)                        // Get Collection
        shot("11-download-options", wait: 3)
        tap(0.12, 0.76)                       // close Download Options sheet
        Thread.sleep(forTimeInterval: 3)
        let handle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.073))
        handle.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)))
        Thread.sleep(forTimeInterval: 3)
        shot("11b-after-dismiss", wait: 1)
        tap(0.05, 0.09)                       // back from collection
        Thread.sleep(forTimeInterval: 2)
        tabAccount()
        shot("12-account", wait: 5)
        // scroll down to the About section
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)))
        shot("13-account-about", wait: 3)
    }

    // TEMP (S3, not committed): viewer / save / toast / sheets tour.
    func allowPhotosIfShown() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow Full Access", "Allow Access to All Photos", "Allow"] {
            let b = sb.alerts.buttons[label]
            if b.waitForExistence(timeout: 4) { b.tap(); return }
        }
    }

    func openViewer() {
        app.launchArguments += ["resetData"]
        app.launch()
        Thread.sleep(forTimeInterval: 12)
        tap(0.5, 0.923)
        Thread.sleep(forTimeInterval: 4)
        tap(0.87, 0.77)
        tap(0.5, 0.87)
        allowNotificationsIfShown()
        Thread.sleep(forTimeInterval: 3)
        tap(0.26, 0.32)
        Thread.sleep(forTimeInterval: 6)
        tabExplore()
        Thread.sleep(forTimeInterval: 6)
        tap(0.5, 0.40)
        Thread.sleep(forTimeInterval: 6)
        tap(0.26, 0.45)
    }

    func testS3ViewerAllowed() throws {
        openViewer()
        shot("s3-viewer", wait: 6)
        dumpTree("s3-viewer")
        app.buttons["Preview"].tap()
        shot("s3-lock-preview", wait: 2)
        tap(0.5, 0.5)
        Thread.sleep(forTimeInterval: 1)
        app.buttons["Photo info"].tap()
        shot("s3-info-sheet", wait: 2)
        app.buttons["Done"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["Save"].tap()
        allowPhotosIfShown()
        let toastLink = app.buttons["How to set it"]
        _ = toastLink.waitForExistence(timeout: 20)
        shot("s3-toast-saved", wait: 0.6)
        dumpTree("s3-toast")
        if toastLink.exists { toastLink.tap() }
        shot("s3-howto-sheet", wait: 2)
        app.buttons["Got it"].tap()
        shot("s3-after-sheet", wait: 2)
        // swipe to the next photo and favourite it
        app.swipeLeft()
        shot("s3-viewer-page2", wait: 3)
    }

    func testS3ViewerDenied() throws {
        openViewer()
        shot("s3d-viewer", wait: 6)
        app.buttons["Save"].tap()
        shot("s3d-after-save", wait: 5)
        dumpTree("s3d-after-save")
    }
}
