# StillScenes iPhone redesign + App Store fixes — design

Date: 2026-11-14 · Branch base: `feat/ios-app-store` · Status: awaiting owner approval

## Why

StillScenes is about to be submitted to the App Store. Today the app looks like the generic template it
came from (light grey, heavy black Montserrat headings, "WallApp" name, paid-model leftovers) while the
live site, stillscenes.app, has a calm, dark "night sky" look. The owner wants the app to **look like the
site**, fix everything a reviewer or new user would trip on, and feel smooth (animations). The owner saw
clickable mockups (Today / Option A "Match the website" / Option B "Polish") and picked **Option A**.
Mockup file: `.superpowers/brainstorm/4587-1794621838/content/look-options-v2.html`; screenshots in
`~/reports/stillscenes-app-look-2026-11-14/`.

The owner also asked that the work be split so **several agents build in parallel**, and chose
**iPhone first**; Android gets the same look in a follow-up project, copying the finished iPhone look.

## Goals

1. iPhone app visually matches stillscenes.app (Option A mockup): dark everywhere, serif display headings,
   photos edge-to-edge, glass floating tab bar, warm off-white text.
2. All App Store must-fixes A–H from `docs/LAUNCH_POLISH_PLAN.md` are done.
3. The five owner-approved design upgrades are done: welcome promise line + "Start browsing" primary,
   iPhone "how to set it" sheet, photo credit under each photo, "Saved to Photos" message linking to the
   sheet, friendly empty Favourites.
4. Motion: photo grows from the tapped tile into full screen (and shrinks back), soft fades between
   screens, toast slides in, sheet slides up, welcome photos drift slowly.
5. Fresh App Store screenshots (6.9", 1320 × 2868) that look like the mockup.

## Non-goals

- Android redesign (next project). Shared-Kotlin fixes still reach Android automatically; that's fine.
- Billing / Plus, new content, new collections, browse-by-colour, settings credits page beyond a simple list.
- Changing app icons (the existing alternate icons stay as they are).
- Light mode. The app becomes dark-only on iPhone.

## Anti-goals (fails even if it "works")

- Any other app's branding, artwork or exact look (Apple Photos, Calm, etc. are pattern references only).
- Account walls: nothing that works without an account may ask for sign-in.
- Pre-ticked consent, pop-ups that block the screen on launch, banners, streaks.
- Breaking existing behaviour: downloads, favourites, sign-in, delete account, catalog loading.
- Shipping Compose-drawn text that looks different from the SwiftUI screens next to it.

## Visual language (from the site, `site/style.css`)

| Token | Value |
|---|---|
| Background | `#0a0b0d` (bg), `#121418` / `#15171b` (raised cards/sheets) |
| Text | `#eeece7` primary, `#b5b3ad` secondary, `#7d7c78` tertiary |
| Accent | `#9cc0ff` (kicker labels, links, step numbers); success tick `#8fe3a8` |
| Primary button | pill, `#f3f1ec` fill, `#0a0b0d` text; secondary pill = white 12% glass |
| Display / headings | serif. SwiftUI: system serif (`.fontDesign(.serif)` → New York, same as the site's `ui-serif` on Apple devices). Compose-drawn iOS screens: bundled open-licence serif (see Decisions) |
| Body / UI | system sans (SF Pro) on SwiftUI; Montserrat stays only where Compose needs it until Android pass |
| Kicker labels | 11pt, semibold, uppercase, 0.14em tracking, accent colour |
| Corners | tiles ~12pt, cards ~18pt, sheets 24pt top, pills full |
| Motion curve | ease-out `cubic-bezier(.16,1,.3,1)` ≈ SwiftUI `.spring(response: 0.5, dampingFraction: 0.9)`; fades 0.35–0.45 s |
| Reduce Motion | respected everywhere: grow/shrink becomes a cross-fade, drift stops |

## How the app is built today (facts that shape the design)

- iOS screens are mostly **SwiftUI/UIKit** (`app/ios/wallApp/UI/**`), navigation is a SwiftUI
  `NavigationStack` + sheets (`UI/App/WallApp.swift`, `Navigation/Router.swift`). Only **FirstRun
  (welcome + consent)** is drawn by Compose on iOS (`shared/presentation/wallapp-ui/.../signup/SignUp.kt`,
  `dataconsent/DataConsent.kt`, hosted by `Screens/FirstRunView.swift`).
- Shared Kotlin builds view states (`ViewStateFactoryDefault.kt`, `WallpaperShowcaseViewStateFactory.kt`,
  `SettingViewStateFactory.kt`); strings in `shared/data/resources/.../string/StringsEn.kt`.
- Colours are hard-coded Kotlin themes (`shared/domain/content-state/.../theme/Themes.kt`); iOS reads
  `theme.themeColors.*` via `Extensions/ColorExtensions.swift`. Theme choice = `ThemeType` pref, default System.
- Deployment target iOS 16.4 → SwiftUI `matchedGeometryEffect` is available; iOS 18 zoom transitions are not
  (can be used behind `if #available(iOS 18, *)`, but the 16.4 path must also look right).
- Nothing is shown when a save finishes today (the "Completed" branch in
  `ActiveWallpaperDownloadManagerDefault.kt` is commented out).
- No UI/screenshot tests exist; the iOS screen tour (`app/ios/wallAppUITests/ScreenTourUITests.swift`)
  taps by coordinates and will need its coordinates updated after the redesign.

## Approaches considered

1. **Match the website (chosen by owner).** Restyle every iPhone screen to the site's dark serif look,
   plus all fixes and motion. Bigger, but app, site and store screenshots read as one brand.
2. **Polish what's there.** Keep the light template look, do fixes + motion. Faster, but the app would not
   match the site. Rejected by owner after seeing mockups.
3. **Move all iOS screens to Compose so one redesign serves both platforms.** Rejected (my call): huge
   rewrite of working native iOS screens right before submission; native iOS feel would get worse.

## The design, screen by screen (iPhone)

**Global**
- Dark-only: iOS always uses the dark theme (force in theme arbitration for iOS, or set
  `UIUserInterfaceStyle=Dark` and pin `ThemeType.Dark`); the Theme picker is removed from Account.
  `Themes.Dark` colour values are retuned to the tokens above (this also affects Android dark mode, acceptable).
- Strings: every user-visible "WallApp" → "StillScenes" (`appName`, `photoAlbumName`,
  `remoteDataFetchErrorMessage1`, `welcomeLabel`).
- Tab bar: floating glass pill (blur + 8% white hairline), labels For You / Explore / Account, active label white.
- Screen changes: soft fade (no hard slides) for pushes/sheets where SwiftUI allows.

**Splash / launch (fix E)** — no placeholder diamond. Plain `#0a0b0d` launch screen with the StillScenes
mark (favicon-style planet + horizon from `site/favicon.svg`), and the loading Lottie replaced by a quiet
fade. Keep the splash only as long as loading needs.

**Welcome (Compose on iOS; upgrade #1)** — three NASA photos float behind, drifting slowly, fading into the
background; serif title "Earth, *from orbit.*"; one line "Calm wallpapers, photographed by astronauts on
the space station."; chips Free · No ads · No account; primary pill **Start browsing** (= today's Skip);
secondary text link "Sign in to sync favourites" (opens the existing Apple/Google sign-in choices). No ATT.

**Consent (Compose; fix F)** — same dark style. "Accept Terms" required; **Newsletter and Notifications
default OFF**.

**Artist picker** — restyled dark; avatars show photo crops (fix G).

**For You / Explore (fixes C, H)** — dark, serif page titles, kicker label "FROM ORBIT · 46 PHOTOS".
Photo tiles: rounded, edge-to-edge image, no grey footer bar; heart becomes a small glass circle on the
tile (title moves to the viewer). Library tab ("No purchases found") hidden under `FreeLaunch.ENABLED`.
Search row: wire to the existing search screen if it exists and works; otherwise remove the row.
Empty Favourites (upgrade #8): quiet heart, one line "Tap ♡ on any photo to keep it here.", dismissible
"Sign in to sync across devices" card.

**Collection detail (fixes A, C)** — dark header with collection photo, serif title, "Don Pettit / NASA"
style credit line; "Get Collection" hidden under FreeLaunch. "Download All" must never require sign-in:
reproduce the screen-tour web view first; if it's a mis-tap, record that; if real, remove the gate.

**Wallpaper viewer (fixes C, D; upgrades #3, #6)** — photo fills the whole screen; top: round glass ✕
and ♡; bottom gradient with serif title, credit line ("Jessica Meir / NASA"), pills **Save** (primary)
and **Preview** (secondary). Preview overlays a lock-screen date + 9:41 clock on the photo (tap to dismiss).
"(to be classified)" row removed (hide when unclassified). Resolution/copyright rows move into a small
info sheet (ⓘ) rather than the main screen. After Save completes: **"✓ Saved to Photos · How to set it"**
glass toast slides down from the top, auto-hides after ~4 s.

**How-to sheet (upgrade #2)** — dark sheet, serif title "Set it as your wallpaper", 3 numbered steps
(Open the photo in Photos → Share → "Use as Wallpaper" → pinch to frame, tap Add), "Got it" pill.
Reachable from the toast and from Account › About › "How to set a wallpaper".

**Account (fix B)** — serif "Account" title; card explaining sign-in is only for syncing favourites, with
Continue with Apple / Continue with Google pills; App icon row (existing icons); About list: Photo credits,
Privacy, Terms (open stillscenes.app pages), How to set a wallpaper; Sign out / Delete account when signed
in (existing delete flow, verified working); version number at the bottom.

**Motion (goal 4)** — tile → viewer uses `matchedGeometryEffect` (or a custom hero overlay) so the photo
grows from the tapped tile and shrinks back on close; on iOS 18+ the native zoom transition may be used
if it looks the same. Toast/sheet use spring slide; welcome drift is a slow 9 s loop. All respect Reduce Motion.

## Decisions (mine — owner can override)

- iPhone serif = system New York via SwiftUI (no font file, matches the site exactly on Apple devices).
- Compose-drawn screens on iOS (welcome, consent) need a font file: bundle an open-licence serif close to
  New York (e.g. Source Serif 4 or Newsreader, SIL OFL). Builder picks one and records the licence.
- Preview (lock-screen clock overlay) is included because it's in the approved mockup.
- Theme picker removed; dark only.
- **Viewer and grids stay UIKit** (they are UIKit today: `WallpaperShowcaseViewController`, `FeedGridViewController`,
  `UIKitCells`). The grow/shrink is a custom `UINavigationController` / modal transition (zoom animator next to
  the existing `FadeAnimator`), not a SwiftUI rewrite. Stream 5 owns the animator; streams 2 and 3 only expose
  "source tile view/frame" and "destination image view" through a small protocol defined in Stage 0.
- **Photo data comes from the existing live catalog, no catalog change.** Measured 2026-11-14 on
  `20261104-01`: each wallpaper has `label` (title), `artistId`, and metadata `artistNames`
  (e.g. "Chris Williams / NASA"); each artist has a `profileImagePath`. There is **no place or date**
  field, so the info sheet shows title, credit, size (1440 × 3120) and the NASA photo ID (from the
  wallpaper id, e.g. ISS074-E-491096). Kicker counts come from the loaded list.
- **Fix G:** prod artists have profile images, so the blank circles are probably the old debug catalog or
  a rendering bug. Verify on a Release build first; fix rendering only if still blank.
- **Saved event:** Stage 0 only emits a typed result (Saved / Failed / PermissionDenied) from the download
  manager; stream 3 owns how it is shown. Failed → "Couldn't save. Try again." PermissionDenied →
  "Allow Photos access to save" with an "Open Settings" link. The existing "Downloading x of y" message bar stays.
- **Welcome photos are bundled** (3 small NASA public-domain JPEGs: Orbital Sunset, Aurora Under the
  Milky Way, Turquoise Bahamas, same as the site) so first run works offline and before the catalog loads.
- The old 4-wallpaper debug catalog makes screenshots wrong. Store screenshots come from a **Release**
  build (reads the live NASA catalog). Flipping `catalog_version_staging` needs the owner's OK and is not assumed.

## How the work is split (parallel agents)

Stage 0 — **Foundation** (one agent, must land first): dark-only switch, colour tokens in `Themes.Dark`
and a SwiftUI `Theme` helper (colours, serif/sans text styles, pill button styles, glass background,
kicker label, motion constants), bundled serif for Compose, shared string fixes (B, "WallApp"), FreeLaunch
hides (C), "(to be classified)" removal (D), consent defaults (F), "Saved" event emitted from the download
manager so iOS can show the toast.

Stage 1 — **in parallel, each in its own git worktree off the foundation commit**:
1. Welcome + consent (Compose) + splash/launch (E).
2. Browse: For You, Explore (H), collection detail (A), artist picker + avatars (G), tile style, tab bar,
   empty Favourites.
3. Viewer: full-screen layout, Save/Preview, info sheet, toast, how-to sheet.
4. Account screen.
5. Motion: tile→viewer grow/shrink transition and screen fades (touches nav code; coordinates with 2 and 3
   through agreed view identifiers defined in Stage 0).

**Mobbin (owner request):** every Stage 1 agent, before building, checks Mobbin (the Mobbin MCP tools:
search_screens / search_flows) for its own screens and flows, starting from the existing research in
`docs/research/mobbin-research-2026-11-14.md` (images in `~/reports/stillscenes-mobbin-research-2026-11-14/`).
It notes the 2–4 references it used in its hand-back. Pattern ideas only: no other app's branding,
artwork, copy or exact look. Where Mobbin and the approved mockup disagree, the mockup wins.

Stage 2 — **one at a time**: merge streams, full-diff review, build + run on iPhone 17 Pro Max simulator,
update screen-tour coordinates, capture screenshots, compare with the mockup, fix gaps.

## Done means

- Release build runs on the simulator; every screen matches the Option A mockup in look.
- A–H verified on the running app (screens captured), including Download All without sign-in.
- Toast appears after a real save; how-to sheet opens from it.
- Grow/shrink transition works; Reduce Motion falls back to fades.
- Existing logic test set passes (`docs/HANDOFF.md` gradle command); iOS builds clean.
- New store screenshots in `~/reports/`; nothing pushed except to the `private` remote; nothing deployed.

## Left to the builder

Exact spacing and sizes, the specific open-licence serif, how to force dark on iOS, toast implementation
(SwiftUI overlay vs existing message bar), whether to use iOS 18 zoom transition behind availability,
and the Search row decision after checking whether search works.
