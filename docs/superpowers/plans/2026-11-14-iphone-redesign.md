# StillScenes iPhone Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the iPhone app look and move like stillscenes.app (approved Option A mockup), with all App Store must-fixes A–H and the five owner-approved upgrades, ready for store screenshots.

**Architecture:** Stage 0 (one agent, sequential) lands every shared change, a Swift design kit, and *all new Swift files as registered stubs* so later agents never touch `project.pbxproj`. Stage 1 runs five agents in parallel, each in its own git worktree off the Stage 0 commit, each owning a disjoint set of files. Stage 2 merges, reviews the full diff, builds, runs the screen tour and captures screenshots.

**Tech Stack:** Kotlin Multiplatform 2.0.21, Compose Multiplatform 1.7.1 (only FirstRun on iOS), SwiftUI + UIKit (iOS 16.4 target), Kingfisher, CocoaPods, xcodeproj gem 1.27 (bundled with Homebrew CocoaPods).

**Spec:** `docs/superpowers/specs/2026-11-14-iphone-redesign-design.md` (read it first; it has the screen-by-screen design and the decisions). Visual reference: `.superpowers/brainstorm/4587-1794621838/content/look-options-v2.html` (open with any static server) and `~/reports/stillscenes-app-look-2026-11-14/*.png`.

## Global Constraints

- Colours: bg `#0a0b0d`; raised `#121418`; sheet/card `#15171b`; text `#eeece7` / `#b5b3ad` / `#7d7c78`; accent `#9cc0ff`; success `#8fe3a8`; primary pill fill `#f3f1ec` with `#0a0b0d` text; glass = white 12% + blur.
- Headings: system serif (New York) on SwiftUI/UIKit; bundled OFL serif only for Compose (FirstRun). Body: system sans.
- Kicker labels: 11pt semibold uppercase, 0.14em tracking, accent colour.
- Corners: tiles 12pt, cards 18pt, sheets 24pt top, pills capsule.
- Motion: spring(response 0.5, damping 0.9); fades 0.35–0.45 s; welcome drift 9 s loop. Every animation respects Reduce Motion (grow/shrink → cross-fade, drift off).
- Copy is fixed as in the spec ("Earth, *from orbit.*", "Start browsing", "Sign in to sync favourites", "✓ Saved to Photos · How to set it", "Couldn't save. Try again.", "Allow Photos access to save" + "Open Settings", "Set it as your wallpaper", the three steps, "Got it", "Tap ♡ on any photo to keep it here.").
- User-visible "WallApp" must not appear anywhere on iPhone.
- Nothing that works without an account may ask for sign-in. Consent toggles default OFF.
- No other app's branding, artwork, copy or exact look. Mobbin = patterns only; where Mobbin and the mockup disagree, the mockup wins.
- Git: `git add` explicit paths only (never `-A`; `:memory:.ses`, `.superpowers/`, `node_modules/` must stay out). Push only to remote `private`. Never deploy, never change Remote Config.
- Build traps (from `docs/HANDOFF.md` / memory): build with `CODE_SIGN_IDENTITY=-`; delete `Build/Products/Debug-iphonesimulator/wallApp.swiftmodule` before incremental builds; stale K/N cache → delete `shared/build/kotlin-native-ic-cache/debugFramework/*`; Xcode script needs Java 17.
- Lean testing (owner preference): new Kotlin tests only for logic below; iOS UI is verified by building and screenshots, not new UI tests.

## Review Focus

1. **Save while Photos access is denied or limited** → user sees "Allow Photos access to save" with Open Settings, never a silent no-op. Test: Task 4 `saveResultPermissionDenied`.
2. **Fresh install, offline, first launch** → welcome screen still shows its three photos and "Start browsing" works. Test: Task 6 bundles photos; Stage 2 Task 13 step runs the simulator with network off.
3. **Reduce Motion on** → no grow/shrink or drift, only fades. Test: Task 11 recording with Reduce Motion + Task 13 check.
4. **Closing the viewer after the grid scrolled or the tile left the screen** → shrink falls back to a fade instead of flying to a wrong/empty spot. Test: Task 5 `HeroRegistryTests` (nil for unregistered/detached) + Task 11 `HeroTransitionTests` (fade path).
5. **Signed-out user taps Download All / heart / Save** → works with no sign-in prompt (favourites stay local). Test: Task 8 Download All check on a fresh signed-out simulator, re-checked in Task 13.

---

## File ownership (prevents merge conflicts)

| Owner | Files (only this owner edits them in Stage 1) |
|---|---|
| S1 Welcome | `shared/presentation/wallapp-ui/.../signup/SignUp.kt`, `.../dataconsent/DataConsent.kt`, `.../firstrun/FirstRunScreen.kt`, `app/ios/wallApp/UI/Screens/FirstRunView.swift`, `UI/Widget/LoadingView.swift`, `UI/Widget/UIKit/LoadingViewController.swift`, `UI/Design/LaunchMarkView.swift` |
| S2 Browse | `UI/Index/*` (HomeScreenView, NavigationTabBarView, NavBarItemView, IndexView), `UI/Screens/ExploreScreenView.swift`, `UI/Screens/UIKit/ExploreViewController.swift`, `UI/Widget/UIKit/UIExploreHeaderView.swift`, `UI/Screens/Collection/*`, `UI/Screens/UIKit/HomeOnboardingViewController.swift`, `UI/Screens/UIKit/ArtistViewController.swift`, `UI/Screens/UIKit/ArtistHeaderView/*`, `UI/Feed/*`, `UI/Widget/UIKit/UIProfileImageView.swift`, `UI/Widget/ProfileImageView.swift`, `UI/Design/EmptyFavoritesView.swift`, `shared/domain/content-state/.../view/ViewStateFactoryDefault.kt` |
| S3 Viewer | `UI/Screens/UIKit/WallpaperView/*`, `UI/Screens/WallpaperShowcaseScreenView.swift`, `UI/Screens/CollectionActionScreenView.swift`, `UI/Widget/MessageBarView.swift`, `UI/Widget/UIKit/UIMessageBarView.swift`, `UI/Design/SavedToast.swift`, `UI/Design/HowToSetSheet.swift`, `UI/Design/LockPreviewOverlay.swift`, `UI/Design/WallpaperInfoSheet.swift` |
| S4 Account | `UI/Index/ProfileScreenView.swift` → **note: lives in Index; S2 must not edit it**, `UI/Screens/AccountScreenView.swift`, `UI/Widget/UIKit/UIProfileCuratorView.swift` |
| S5 Motion | `UI/Animation/*`, `UI/Design/HeroTransition.swift`, `UI/App/WallApp.swift`, `Navigation/Router.swift` |
| Stage 0 only | `UI/Design/SSTheme.swift`, `UI/Design/SSComponents.swift`, `UI/Design/HeroRegistry.swift`, `UI/Typography.swift`, `Extensions/ColorExtensions.swift`, `project.pbxproj`, `Info-*.plist`, all `shared/**` files not listed above |

All `UI/...` paths are under `app/ios/wallApp/`. If a Stage 1 agent needs a file it does not own, it stops and reports instead of editing.

---

## Stage 0 — Foundation (one agent, in order, on branch `feat/ios-redesign` from `feat/ios-app-store`)

### Task 1: Shared copy and consent fixes (B, D, F)

**Files:**
- Modify: `shared/data/resources/src/commonMain/kotlin/wallapp/resources/string/StringsEn.kt:43,219,241,334`
- Modify: `app/android/src/wallApp/res/values/strings.xml:3`
- Modify: `shared/data/toolkit/src/commonMain/kotlin/wallapp/prefs/PreferenceDefaultsProvider.kt:58-65`
- Modify: `shared/domain/content-state/.../wallpaper/WallpaperShowcaseViewStateFactory.kt:386-398`
- Test: `shared/app/app-adapter/src/commonTest/kotlin/wallapp/preferences/LaunchDefaultsTest.kt` (new)

- [ ] **Step 1: Write failing tests** `LaunchDefaultsTest`:
  - `consentTogglesDefaultOff`: `PreferenceDefaultsProviderDefault(...)` → `joinNewsletter == false`, `receiveNotifications == false`, `reportUsageStats == false`, `acceptedTerms == false`.
  - `noWallAppInEnglishStrings`: every value in the English strings map contains no `"WallApp"`.
  - `unclassifiedRowHidden`: building the showcase rows for a wallpaper with no classification yields no row whose text contains `"to be classified"`.
- [ ] **Step 2:** Run `./gradlew :shared:app:app-adapter:desktopTest --tests '*LaunchDefaultsTest*'` → FAIL.
- [ ] **Step 3:** Set the three consent defaults to `false`. Strings: `appName`/`photoAlbumName` = `"StillScenes"`, `remoteDataFetchErrorMessage1` = `"StillScenes needs an internet connection to get started."`, `welcomeLabel` = `"Welcome to StillScenes"`; Android `app_name` = `StillScenes`. Remove the hard-coded "(to be classified)" row (omit the row when classification is absent).
- [ ] **Step 4:** Re-run → PASS.
- [ ] **Step 5:** Commit `fix: StillScenes name, consent toggles off by default, drop placeholder row`.

### Task 2: Dark-only theme with site colours

**Files:**
- Modify: `shared/core/unit/.../graphics/Colors.kt` (add `NightBg 0xff0a0b0d`, `NightRaised 0xff121418`, `NightSheet 0xff15171b`, `Ink 0xffeeece7`, `Ink2 0xffb5b3ad`, `Ink3 0xff7d7c78`, `Sky 0xff9cc0ff`)
- Modify: `shared/domain/content-state/src/commonMain/kotlin/wallapp/theme/Themes.kt:38-62` (Dark/DarkAlt use the Night colours; `primary = Ink`, `secondary = Sky`, `onSurfaceVariant = Ink2`)
- Modify: `shared/domain/content-state/.../theme/ThemeManagerDefault.kt` (`arbitrateTheme`)
- Modify: `shared/domain/content-state/.../settings/SettingViewStateFactory.kt:588` (theme setting removed from the settings list when dark-only)
- Modify: `app/ios/wallApp/Info-Prod.plist`, `Info-Dev.plist` (`UIUserInterfaceStyle` = `Dark`)
- Test: `shared/domain/content-state/src/commonTest/kotlin/wallapp/theme/DarkOnlyThemeTest.kt` (new)

**Interfaces:** Produces `PlatformFeature.DarkOnly` (or an equivalent flag on the existing platform-feature mechanism; true on iOS, false on Android/desktop for now).

- [ ] **Step 1: Failing test** `DarkOnlyThemeTest`: with `DarkOnly` on, `arbitrateTheme(ThemeType.Light, isSystemThemeDark=false)` returns `Themes.Dark`; with it off, behaviour unchanged (`Light` → `lightTheme`). Assert `Themes.Dark.themeColors.background == Colors.NightBg`.
- [ ] **Step 2:** `./gradlew :shared:domain:content-state:desktopTest --tests '*DarkOnlyThemeTest*'` → FAIL.
- [ ] **Step 3:** Implement; hide the theme setting when `DarkOnly`.
- [ ] **Step 4:** Re-run → PASS.
- [ ] **Step 5:** Commit `feat: dark-only theme on iPhone with stillscenes.app colours`.

### Task 3: FreeLaunch hides paid wording (C)

**Files:**
- Modify: `shared/domain/content-state/.../wallpaper/WallpaperShowcaseViewModel.kt:382` (no "Get Collection" action when `FreeLaunch.ENABLED`; primary action becomes Save)
- Modify: `shared/domain/content-state/.../home/HomeFilterManager.kt:39`, `HomeViewStateFactory.kt:140-141` (Library tab omitted when `FreeLaunch.ENABLED`)
- Modify: collection toolbar "Get Collection" source (find via `strings.getCollection`; hide under FreeLaunch)
- Test: `shared/domain/content-state/src/commonTest/kotlin/wallapp/freelaunch/FreeLaunchUiTest.kt` (new)

- [ ] **Step 1: Failing test** `FreeLaunchUiTest`: home tabs contain no item labelled `strings.library`; showcase primary action label is not `strings.getCollection`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement with `// FreeLaunch:` comments like existing guards. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: hide Get Collection and Library under FreeLaunch`.

### Task 4: Save result event

**Files:**
- Modify: `shared/domain/content-state/src/commonMain/kotlin/wallapp/wallpaper/download/ActiveWallpaperDownloadManager.kt`
- Modify: `.../download/ActiveWallpaperDownloadManagerDefault.kt` (the commented-out `Completed` branch at ~line 30 is where completion is known)
- Create: `.../download/SaveResult.kt`
- Test: `shared/domain/content-state/src/commonTest/kotlin/wallapp/wallpaper/download/SaveResultTest.kt`

**Interfaces — Produces:**
```kotlin
sealed interface SaveResult {
    val wallpaperId: String
    data class Saved(override val wallpaperId: String) : SaveResult
    data class Failed(override val wallpaperId: String) : SaveResult
    data class PermissionDenied(override val wallpaperId: String) : SaveResult
}
// on ActiveWallpaperDownloadManager:
val saveResults: kotlinx.coroutines.flow.SharedFlow<SaveResult>   // replay = 0, extraBufferCapacity = 4
```
Swift sees it as `SaveResult` with `onEnum(of:)` (SKIE is already used, see `Typography.swift`).

- [ ] **Step 1: Failing tests** `saveResultSaved` (a completed download emits `Saved(id)` once), `saveResultFailed` (error status emits `Failed(id)`), `saveResultPermissionDenied` (permission refusal path emits `PermissionDenied(id)`). Use the existing fakes in commonTest for the download repository.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; leave the "Downloading x of y" status flow unchanged. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: emit save results for the Saved to Photos message`.

### Task 5: Swift design kit + all new Swift files registered

**Files:**
- Create (real code): `app/ios/wallApp/UI/Design/SSTheme.swift`, `UI/Design/SSComponents.swift`, `UI/Design/HeroRegistry.swift`
- Create (compiling stubs, `// Owner: S#` header, one empty `View`/class each): `UI/Design/LaunchMarkView.swift` (S1), `UI/Design/EmptyFavoritesView.swift` (S2), `UI/Design/SavedToast.swift`, `UI/Design/HowToSetSheet.swift`, `UI/Design/LockPreviewOverlay.swift`, `UI/Design/WallpaperInfoSheet.swift` (S3), `UI/Design/HeroTransition.swift` (S5), `app/ios/wallAppTests/HeroTransitionTests.swift` (S5, test target)
- Modify: `app/ios/wallApp.xcodeproj/project.pbxproj` via a script `app/ios/scripts/add_design_files.rb` (xcodeproj gem; run with `GEM_HOME` pointing at Homebrew CocoaPods' `libexec`) adding the `Design` group to the `wallApp` and `wallApp-dev` targets
- Modify: `app/ios/wallApp/UI/Typography.swift` (add serif helpers), `Extensions/ColorExtensions.swift` (no change unless needed)

**Interfaces — Produces:**
```swift
enum SS {
  enum Palette { static let bg, raised, sheet, ink, ink2, ink3, sky, success, pill: Color }   // + UIColor twins: UIColor.ss.bg …
  enum Type {
    static func display(_ size: CGFloat) -> Font            // .system(size:, design: .serif)
    static func uiDisplay(_ size: CGFloat) -> UIFont        // UIFontDescriptor.withDesign(.serif)
    static let kicker: Font                                 // 11pt semibold; apply .tracking(1.5) + uppercase
  }
  enum Motion {
    static let spring: Animation                            // .spring(response: 0.5, dampingFraction: 0.9)
    static let fade: Animation                              // .easeOut(duration: 0.4)
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }
  }
}
struct PillButtonStyle: ButtonStyle { enum Kind { case primary, glass }; let kind: Kind }
struct GlassBackground: ViewModifier { var cornerRadius: CGFloat }   // .ultraThinMaterial + white 8% hairline
struct KickerText: View { init(_ text: String) }
final class HeroRegistry {
  static let shared: HeroRegistry
  func registerSource(id: String, view: UIView)            // grid cells call on configure (weak ref)
  func sourceFrame(id: String) -> CGRect?                   // window coords; nil if not registered, detached, or < 50% on screen
  func sourceImage(id: String) -> UIImage?
  func registerDestination(id: String, view: UIView)        // viewer's main image view
  func destinationView(id: String) -> UIView?
}
```

- [ ] **Step 1:** Write `SSTheme.swift`, `SSComponents.swift`, `HeroRegistry.swift`, the stubs, and the Ruby script; run the script.
- [ ] **Step 2:** Add a tiny unit test in `app/ios/wallAppTests/HeroRegistryTests.swift` (registered by the same script): unregistered id → `sourceFrame == nil`; a view removed from its window → `nil`.
- [ ] **Step 3:** Build: `cd app/ios && xcodebuild -workspace wallApp.xcworkspace -scheme "WallApp - Debug" -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' CODE_SIGN_IDENTITY=- build` → `BUILD SUCCEEDED`; run `xcodebuild test ... -only-testing:wallAppTests/HeroRegistryTests` → pass.
- [ ] **Step 4:** Commit `feat(ios): design kit, hero registry, redesign file stubs`.

### Task 6: Compose serif + bundled welcome photos

**Files:**
- Add: `shared/data/resources/src/commonMain/resources/font/<serif>_regular.ttf`, `<serif>_italic.ttf` (Source Serif 4 or Newsreader, SIL OFL; licence text to `shared/data/resources/src/commonMain/resources/font/OFL-<serif>.txt`)
- Modify: `shared/data/resources/.../font/FontFamily.kt`, `Typographies.kt` (display/headline slots → serif, on iOS only via the `DarkOnly` platform flag or a new `SerifHeadings` flag)
- Modify: `project.pbxproj` + both plists `UIAppFonts` (same Ruby script approach)
- Add: `shared/data/resources/src/commonMain/resources/drawable/welcome_1.jpg`, `welcome_2.jpg`, `welcome_3.jpg` (from `site/img/iss072e757530`, `iss074e0491096`, `iss069e060929`, 480 px wide JPEG ≤ 80 KB each); add to Xcode resources if the iOS Compose image loader needs bundle files (mirror how `font/*.ttf` is loaded in `Font.ios.kt`)

- [ ] **Step 1:** Add files, wire fonts. **Step 2:** Build iOS (Task 5 command) → succeeds; run the app once on the simulator and screenshot FirstRun to confirm the serif renders (not a fallback). **Step 3:** Run the full logic set from `docs/HANDOFF.md` (the `desktopTest` list) → all pass. **Step 4:** Commit `feat: serif headings for Compose screens, bundled welcome photos`.

**Stage 0 gate:** push `feat/ios-redesign` to `private`; record the commit SHA as `BASE` for Stage 1.

---

## Stage 1 — five agents in parallel (each: `git worktree add ../wallapp-rd-sN -b feat/rd-sN BASE`)

Every Stage 1 agent: (a) reads the spec section for its screens and the mockup; (b) checks Mobbin (`search_screens` / `search_flows`) for its screens, starting from `docs/research/mobbin-research-2026-11-14.md`, and lists 2–4 references used in its hand-back; (c) edits only files it owns; (d) uses `SS.*`, `PillButtonStyle`, `GlassBackground`, `KickerText` — no new colour literals; (e) ends with an iOS build (Task 5 command) succeeding and simulator screenshots of each of its screens saved to `~/reports/stillscenes-redesign-2026-11-14/sN/`; (f) commits on its branch.

### Task 7 (S1): Welcome, consent, launch (fix E, upgrade 1)

- Welcome (`SignUp.kt`): three bundled photos as rotated rounded cards drifting 9 s alternate (off under Reduce Motion — read via the existing platform accessibility hook, or add an `expect fun isReduceMotionEnabled()` inside `SignUp.kt`'s module if none exists), gradient into bg, serif title "Earth, *from orbit.*", one-line promise, chips Free · No ads · No account, primary pill **Start browsing** (wired to today's Skip action), text link **Sign in to sync favourites** (opens today's Apple/Google choices). No ATT.
- Consent (`DataConsent.kt`): dark styling; toggles as shipped by Task 1 (off); "Accept Terms" still required.
- Launch: `LaunchMarkView` = the planet + horizon mark from `site/favicon.svg` drawn in SwiftUI on `SS.Palette.bg`; `LoadingView`/`LoadingViewController` show it with a 0.4 s fade instead of the diamond Lottie. No added delay.
- Verify: fresh simulator install (erase), network off → welcome photos visible; Start browsing reaches For You.

### Task 8 (S2): Browse screens, tab bar, avatars, empty favourites (fixes A, G, H; upgrade 8)

- Tab bar → floating glass capsule (`GlassBackground`), inset 6% sides, labels For You / Explore / Account.
- For You / Explore / Collection / Artist: bg `SS.Palette.bg`, serif titles via `SS.Type.display/uiDisplay`, kicker "FROM ORBIT · N PHOTOS" (N from the loaded list), tiles 12 pt corners, no grey footer; heart = small glass circle top-right on the tile.
- Every tile cell calls `HeroRegistry.shared.registerSource(id: wallpaperId, view: imageView)` when configured.
- Search row (H): if the existing search screen opens and returns results, wire the row to it; otherwise remove the row. Record which in the hand-back.
- Avatars (G): run a Release build; if prod artist `profileImagePath` images show, done; if blank, fix the image binding in `UIProfileImageView`/`ProfileImageView`.
- Download All (A): on a fresh, signed-out simulator, tap Download All on a collection and record what happens. If any sign-in appears, remove that gate in owned files (or report the file if not owned).
- Empty Favourites: `EmptyFavoritesView` (quiet heart, "Tap ♡ on any photo to keep it here.", dismissible "Sign in to sync across devices" card; dismissal stored in `UserDefaults` key `ss.favSyncHintDismissed`).

### Task 9 (S3): Viewer, Save, toast, how-to, preview, info (fixes C, D; upgrades 2, 3, 6)

- Viewer (`WallpaperShowcaseViewController` + cell): photo fills the screen; glass ✕ and ♡ (top); bottom gradient with serif title, credit from the catalog (`artistNames` / artist label, e.g. "Jessica Meir / NASA"), pills **Save** (primary) and **Preview** (glass); ⓘ opens `WallpaperInfoSheet` (title, credit, 1440 × 3120, NASA ID derived from the wallpaper id: `nasa_iss074e0491096` → `ISS074-E-491096`).
- Calls `HeroRegistry.shared.registerDestination(id:view:)` with the main image view.
- `SavedToast`: subscribes to `saveResults` (Task 4); `Saved` → "✓ Saved to Photos · How to set it" (link opens `HowToSetSheet`); `Failed` → "Couldn't save. Try again."; `PermissionDenied` → "Allow Photos access to save" + "Open Settings" (`UIApplication.openSettingsURLString`). Glass capsule, slides from top with `SS.Motion.spring`, auto-hides after 4 s, one at a time (newest replaces).
- `HowToSetSheet`: dark sheet, grabber, serif "Set it as your wallpaper", 3 numbered steps, **Got it**. Exposed as `HowToSetSheet()` so S4 can present it.
- `LockPreviewOverlay`: date ("EEE d MMMM") + "9:41" in large light sans over the photo, tap anywhere to dismiss, fade in/out.
- Verify on simulator: save once with Photos allowed, once after denying in Settings; screenshot all three toasts and the sheet.

### Task 10 (S4): Account (fix B)

- `ProfileScreenView`/`AccountScreenView`: serif "Account"; card "Sign in only to keep your favourites on all your devices. Everything else works without an account." with **Continue with Apple** (primary) / **Continue with Google** (glass) using the existing sign-in actions; App icon row (existing icons); About list: Photo credits, Privacy, Terms (open `https://stillscenes.app/privacy/`, `/terms/`, credits → `/` until a credits page exists), How to set a wallpaper (presents `HowToSetSheet()`); signed in: Sign out + Delete account (existing flow — run it once on simulator and record that it works); version at bottom in `SS.Palette.ink3`. No theme picker (removed in Task 2).

### Task 11 (S5): Motion — grow/shrink + fades

**Files:** `UI/Design/HeroTransition.swift`, `UI/Animation/*`, `UI/App/WallApp.swift`, `Navigation/Router.swift`

**Interfaces — Consumes:** `HeroRegistry` (Task 5). **Produces:** `HeroTransition.shared.open(id: String, push: () -> Void)` and `HeroTransition.shared.close(id: String, pop: () -> Void)`; Router calls these when the destination is a wallpaper showcase.

- Approach: window-level overlay, independent of SwiftUI vs UIKit navigation. On open: snapshot `sourceImage(id)` into an overlay `UIImageView` at `sourceFrame(id)` (12 pt corners), call `push()` without its own animation, animate the overlay to full-screen (`aspectFill`, corners → 0) with `SS.Motion.spring`, then cross-fade to the real viewer once `destinationView(id)` is laid out. On close: reverse to `sourceFrame(id)`; if `nil` (scrolled away), fade the viewer out instead. Reduce Motion → 0.35 s cross-fade both ways. Other pushes/sheets: soft fade (reuse `FadeAnimator`, 0.35 s) instead of slides.
- Test: `wallAppTests/HeroTransitionTests.swift` (stub registered in Task 5) — `close` with no source frame takes the fade path (inject a fake registry).
- Verify on simulator: record a screen video (`xcrun simctl io booted recordVideo`) of open/close from For You and from a collection, and with Reduce Motion on (`xcrun simctl ui booted ... ` or Settings toggle); save to `~/reports/stillscenes-redesign-2026-11-14/s5/`.


---

## Stage 2 — integrate (one at a time)

### Task 12: Merge and full-diff review

- [ ] Merge `feat/rd-s1` … `feat/rd-s5` into `feat/ios-redesign` in order S2, S3, S5, S4, S1 (S5 depends on S2/S3 registering views); resolve only true conflicts.
- [ ] Build iOS (Task 5 command) → `BUILD SUCCEEDED`; run `HeroRegistryTests`, `HeroTransitionTests`; run the `docs/HANDOFF.md` desktopTest list → all pass.
- [ ] Dispatch one reviewer on the **full cumulative diff** `feat/ios-app-store..feat/ios-redesign` against the spec and this plan's Global Constraints and Review Focus; fix findings.
- [ ] Commit fixes.

### Task 13: Verify on the running app + screenshots

- [ ] Update `app/ios/wallAppUITests/ScreenTourUITests.swift` coordinates for the new layout; run `cd app/ios && ./run-screen-tour.sh <dd> ~/reports/stillscenes-redesign-2026-11-14/tour` with a **Release** configuration build of the tour scheme (prod NASA catalog).
- [ ] Check each A–H item and each upgrade on the captured screens; repeat the toast/permission, offline-welcome, signed-out Download All, and Reduce Motion checks; build a side-by-side sheet (mockup vs app) at `~/reports/stillscenes-redesign-2026-11-14/compare.jpg`.
- [ ] Capture 6.9" store screenshots (1320 × 2868, iPhone 17 Pro Max) into `~/reports/stillscenes-appstore-screens-2026-11-14/`.
- [ ] Update `docs/LAUNCH_POLISH_PLAN.md` status; push `feat/ios-redesign` to `private`; update Todoist task "StillScenes: fix App Store must-fixes (A–H) + chosen design tweaks" (complete if all verified, else list what's left).
