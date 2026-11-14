//
//  SSTheme.swift
//  StillScenes design kit (Stage 0). Colour, type and motion tokens for the
//  iPhone redesign. Source of truth: site/style.css + the Option A mockup.
//
//  Use these instead of colour/font literals in redesigned screens.
//  Note: the type namespace is `SS.Typo` — Swift reserves `.Type` for metatypes.
//

import SwiftUI
import UIKit

enum SS {

    // MARK: - Colour

    enum Palette {
        /// Page background `#0a0b0d`.
        static let bg = Color(uiColor: UIColor.ss.bg)
        /// Raised surface (nav bars, tab bar base) `#121418`.
        static let raised = Color(uiColor: UIColor.ss.raised)
        /// Sheets and cards `#15171b`.
        static let sheet = Color(uiColor: UIColor.ss.sheet)
        /// Primary text `#eeece7`.
        static let ink = Color(uiColor: UIColor.ss.ink)
        /// Secondary text `#b5b3ad`.
        static let ink2 = Color(uiColor: UIColor.ss.ink2)
        /// Tertiary text / captions `#7d7c78`.
        static let ink3 = Color(uiColor: UIColor.ss.ink3)
        /// Accent (kickers, links) `#9cc0ff`.
        static let sky = Color(uiColor: UIColor.ss.sky)
        /// Success tick `#8fe3a8`.
        static let success = Color(uiColor: UIColor.ss.success)
        /// Primary pill fill `#f3f1ec` (text on it is `pillInk`).
        static let pill = Color(uiColor: UIColor.ss.pill)
        /// Text on the primary pill `#0a0b0d`.
        static let pillInk = Color(uiColor: UIColor.ss.pillInk)
        /// Glass fill: white 12 % (always paired with a blur).
        static let glass = Color(uiColor: UIColor.ss.glass)
        /// Hairline border: white 8 %.
        static let hairline = Color(uiColor: UIColor.ss.hairline)
        /// Pure white, for text and icons on glass / photos.
        static let white = Color(uiColor: UIColor.ss.white)
        /// Text over photos (credits, captions): white 75 %.
        static let onPhoto = Color(uiColor: UIColor.ss.onPhoto)
        /// Toast fill `rgba(28,30,34,.92)` (paired with a blur).
        static let toast = Color(uiColor: UIColor.ss.toast)
    }

    // MARK: - Type

    enum Typo {
        /// Serif display face (system New York), e.g. `display(34)` for page titles.
        static func display(_ size: CGFloat) -> Font {
            .system(size: size, weight: .regular, design: .serif)
        }

        /// Italic serif, for the emphasised half of titles ("Earth, *from orbit.*").
        static func displayItalic(_ size: CGFloat) -> Font {
            .system(size: size, weight: .regular, design: .serif).italic()
        }

        /// UIKit twin of `display(_:)`.
        static func uiDisplay(_ size: CGFloat, italic: Bool = false) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: .regular)
            var descriptor = base.fontDescriptor
            // Italic trait first, serif design last: the other order can drop the serif design.
            if italic, let slanted = descriptor.withSymbolicTraits(.traitItalic) {
                descriptor = slanted
            }
            if let serif = descriptor.withDesign(.serif) {
                descriptor = serif
            }
            return UIFont(descriptor: descriptor, size: size)
        }

        /// Sans body text (system SF).
        static func body(_ size: CGFloat = 15, weight: Font.Weight = .regular) -> Font {
            .system(size: size, weight: weight)
        }

        /// Kicker label: 11 pt semibold. Use `KickerText`, or apply
        /// `.tracking(SS.Typo.kickerTracking)` and uppercase the string yourself.
        static let kicker: Font = .system(size: 11, weight: .semibold)
        static let uiKicker: UIFont = .systemFont(ofSize: 11, weight: .semibold)
        /// 0.14 em at 11 pt.
        static let kickerTracking: CGFloat = 1.54
    }

    // MARK: - Shape

    enum Radius {
        static let tile: CGFloat = 12
        static let card: CGFloat = 18
        static let sheet: CGFloat = 24
    }

    // MARK: - Motion

    enum Motion {
        /// Grow/shrink and sheet motion.
        static let spring: Animation = .spring(response: 0.5, dampingFraction: 0.9)
        /// Fades (0.35–0.45 s band).
        static let fade: Animation = .easeOut(duration: fadeDuration)
        static let fadeDuration: TimeInterval = 0.4
        /// UIKit spring parameters matching `spring`.
        static let springResponse: TimeInterval = 0.5
        static let springDamping: CGFloat = 0.9
        /// Welcome photo drift loop length.
        static let driftDuration: TimeInterval = 9

        static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

        /// `spring`, or a plain fade when Reduce Motion is on.
        static var springOrFade: Animation { reduceMotion ? fade : spring }
    }
}

// MARK: - UIKit colours (`UIColor.ss.bg` …)

extension UIColor {
    enum ss {
        static let bg = UIColor(ssHex: 0x0A0B0D)
        static let raised = UIColor(ssHex: 0x121418)
        static let sheet = UIColor(ssHex: 0x15171B)
        static let ink = UIColor(ssHex: 0xEEECE7)
        static let ink2 = UIColor(ssHex: 0xB5B3AD)
        static let ink3 = UIColor(ssHex: 0x7D7C78)
        static let sky = UIColor(ssHex: 0x9CC0FF)
        static let success = UIColor(ssHex: 0x8FE3A8)
        static let pill = UIColor(ssHex: 0xF3F1EC)
        static let pillInk = UIColor(ssHex: 0x0A0B0D)
        static let glass = UIColor(white: 1, alpha: 0.12)
        static let hairline = UIColor(white: 1, alpha: 0.08)
        static let white = UIColor.white
        static let onPhoto = UIColor(white: 1, alpha: 0.75)
        static let toast = UIColor(red: 28 / 255, green: 30 / 255, blue: 34 / 255, alpha: 0.92)
    }

    convenience init(ssHex hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
