# Launch polish plan: App Store readiness (2026-11-14)

Status: **PLANNED, not started.** The owner asked to record this and do it later.

Evidence:
- Current screens: `~/reports/stillscenes-screens-2026-11-14/` (14 PNGs from the screen tour).
- Re-capture the screens: `cd app/ios && ./run-screen-tour.sh <derivedData> <outdir>`. This uses the
  "WallApp - ScreenTour" scheme and `ScreenTourUITests`, and taps by coordinates because Compose
  content isn't in the accessibility tree.
- Design references: `docs/research/mobbin-research-2026-11-14.md`, with images in
  `~/reports/stillscenes-mobbin-research-2026-11-14/`.

Everything already done for the free launch: `docs/FREE_LAUNCH_PLAN.md`.

## A–H: must fix before App Store submission

| # | Problem (screen) | Why | Notes |
|---|---|---|---|
| A | Collection "Download All" opens a Google sign-in web view (11-download-options) | Guideline 5.1.1: don't require an account for features that don't need one | Allow anonymous downloads; sign-in stays optional, for syncing only |
| B | Account screen heading says **"WallApp"** (12-account) | Wrong app name in front of the reviewer | Find the string or resource that still says WallApp |
| C | "Get Collection" button (09, 10), plus the "Library / No purchases found" sub-tab (07) | Paid-model wording in a free app | Hide under `FreeLaunch.ENABLED`. Possibly rename Library or hide it |
| D | "(to be classified)" row in wallpaper details (10) | Placeholder text | Hide the row when there's no classification, or show the collection name |
| E | Placeholder diamond logo on the splash screen (about 5 s at launch) | Looks unfinished | Use the StillScenes mark. Also check that the splash isn't longer than it needs to be |
| F | Consent screen: "Join Newsletter" and "Notifications" are ON by default (02-consent) | Consent must be opt-in (GDPR, India DPDP). The newsletter must default to off | Default both to off. Keep "Accept Terms" as required |
| G | Artist and collection avatars are blank dark circles (03, 09, 10) | Looks broken | Use photo crops (NASA: crop from the photo, never the insignia) |
| H | Explore "Search" row does nothing when tapped (08) | Dead control | Wire it to search, or remove the row |

## Mobbin picks to do in the same batch (owner to confirm)

Numbered as in the research report (top-10 list):

1. **Welcome screen:** add a one-line promise (calm wallpapers from orbit · free · no ads). Make
   "Skip" the primary action and sign-in secondary. Reference: Calm. Effort S.
2. **After downloading on iPhone:** a 3-step "Photos → Share → Use as Wallpaper" sheet with
   small pictures. Effort M.
3. **Credit under each photo** ("Jessica Meir / NASA"), with an info sheet for place and date. References:
   Halide, Apple Photos. Effort S–M.
6. **"Saved to Photos" toast** that links to the how-to sheet. Effort S.
8. **Friendly empty Favourites state** with a dismissible "sign in to sync" hint. Effort S.

Later (after 1.0): 4 (lock-screen clock preview in the viewer), 5 (quieter viewer, tap to hide
controls), 7 (home hero plus collection rows), 9 (settings: credits and licences page), 10 (browse by
colour or mood).

Don't copy: paywall-first onboarding, streaks, banners, launch pop-ups, account walls, or other
apps' branding.

## App Store screenshots (after A–H)

- Debug builds read `catalog_version_staging` (still the old 4-wallpaper catalog `20260709-06`).
  Release builds read `catalog_version` = `20261104-01` (the NASA "From Orbit" catalog, live in prod
  since 2026-11-14). Take the store screenshots from a **Release** build, or flip the staging key
  (that needs the owner's OK).
- Required size: 6.9" iPhone (1320 × 2868, iPhone 17 Pro Max simulator). Reuse the screen tour.

## Other open items

- App Store Connect app record (owner): bundle `app.stillscenes`, name "StillScenes".
- Privacy and support URLs are live: https://stillscenes.app/privacy/ and https://stillscenes.app/support/
- support@stillscenes.app forwards to the owner's Gmail. A test email from another account is still to do.
- Play Console data-safety form: `play-services-ads-identifier` still arrives transitively (AD_ID
  permission stripped). Declare accordingly.
- `:shared:di:di-app:desktopTest` (ModulesMvpTest) is known-broken (needs TestScope) and was broken
  before this work.
- Branch `feat/ios-app-store` is not pushed yet.
