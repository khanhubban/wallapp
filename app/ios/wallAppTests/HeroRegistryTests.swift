//
//  HeroRegistryTests.swift
//  Review focus #4: closing the viewer after the tile left the screen must fall back
//  to a fade, so `sourceFrame` has to be nil for unregistered / detached / off-screen tiles.
//

import XCTest
import UIKit
// No `@testable import wallApp` (module name clashes with the Kotlin `WallApp`
// framework); the sources under test are compiled into this target instead.

final class HeroRegistryTests: XCTestCase {

    private var registry: HeroRegistry!
    private var window: UIWindow!

    override func setUp() {
        super.setUp()
        registry = HeroRegistry()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.isHidden = false
    }

    override func tearDown() {
        window.isHidden = true
        window = nil
        registry = nil
        super.tearDown()
    }

    func testUnregisteredIdHasNoFrame() {
        XCTAssertNil(registry.sourceFrame(id: "nope"))
        XCTAssertNil(registry.sourceImage(id: "nope"))
        XCTAssertNil(registry.destinationView(id: "nope"))
    }

    func testVisibleTileReturnsWindowFrame() {
        let tile = UIView(frame: CGRect(x: 20, y: 40, width: 100, height: 150))
        window.addSubview(tile)
        registry.registerSource(id: "a", view: tile)

        XCTAssertEqual(registry.sourceFrame(id: "a"), CGRect(x: 20, y: 40, width: 100, height: 150))
    }

    func testTileRemovedFromWindowHasNoFrame() {
        let tile = UIView(frame: CGRect(x: 20, y: 40, width: 100, height: 150))
        window.addSubview(tile)
        registry.registerSource(id: "a", view: tile)
        tile.removeFromSuperview()

        XCTAssertNil(registry.sourceFrame(id: "a"))
    }

    func testTileMostlyOffScreenHasNoFrame() {
        // 100 x 100 tile with only 30 % inside the 800 pt tall window.
        let tile = UIView(frame: CGRect(x: 20, y: 770, width: 100, height: 100))
        window.addSubview(tile)
        registry.registerSource(id: "a", view: tile)

        XCTAssertNil(registry.sourceFrame(id: "a"))
    }

    func testTileInsideHiddenParentHasNoFrame() {
        let parent = UIView(frame: window.bounds)
        let tile = UIView(frame: CGRect(x: 20, y: 40, width: 100, height: 150))
        parent.addSubview(tile)
        window.addSubview(parent)
        registry.registerSource(id: "a", view: tile)
        parent.isHidden = true

        XCTAssertNil(registry.sourceFrame(id: "a"))
    }

    func testReusedCellDropsOldId() {
        let cell = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.addSubview(cell)
        registry.registerSource(id: "old", view: cell)
        registry.registerSource(id: "new", view: cell)

        XCTAssertNil(registry.sourceFrame(id: "old"))
        XCTAssertNotNil(registry.sourceFrame(id: "new"))
    }
}
