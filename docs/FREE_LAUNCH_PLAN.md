# Free launch: no ads, no Plus (2026-11-14)

**Status: Phases 1-3 DONE** — 5e7a832 (FreeLaunch switch), 3319966 (Android AdMob/UMP removed),
da09613 (iOS GMA/UMP removed). CI desktop set 388 tests / 0 failures. Phase 4 (App Store
screenshots) moved to docs/LAUNCH_POLISH_PLAN.md.

Owner decision (2026-11-11): launch StillScenes FREE, with the ads SDK removed completely
(not switched off) on Android and iOS, and no purchasable Plus tier. Billing comes back in 1.1.

Research map: see the code survey summarised below (paths relative to repo root).

## Design

One compile-time switch, `FreeLaunch.ENABLED` (shared/data/content-model, package `wallapp.data.entitlement`),
consulted wherever the app decides "is this locked?" or "should I show Plus?". Flipping it to `false`
in 1.1 restores today's behaviour for the Plus/entitlement parts. Ads are *deleted*, not flagged.

## Phase 1 — everything free, Plus hidden (shared Kotlin)

1. `EntitlementArbitrator.arbitrateEntitlementState`: when `FreeLaunch.ENABLED` and the user has no
   higher entitlement, return `UnlockedFreeHd` (beats the `isInCollection -> Locked` branch).
   Test first (app-adapter commonTest).
2. Hide Plus entry points when `FreeLaunch.ENABLED`:
   - FirstRun "Join Plus" (`FirstRunViewModel` / `ViewStateFactoryDefault` showUpgradeButton)
   - SignUp "Join Plus" (`SignUpViewModel` hardcoded true)
   - Explore carousel Plus card (`ShowcaseRepositoryHighlightsConfigDefault.showPlus`, inverted name)
   - Feed preview Plus badge (`WallpaperExt.arbitrateWallpaperPreviewShowPlusButton`)
   - "Go Ad-Free" button (`WallpaperSingleActionViewModel`)
   - Reward-ad error upgrade promo (`ViewStateFactoryDefault` ~2244)
   - Restore purchases setting (`ViewStateFactoryDefault` ~427/470)
   - App-icon picker paywall lock (`SettingViewStateFactory` ~473-521): icons free
   - Collection Plus indicator / unlock-all buttons follow entitlement (verify)
3. Safety net: `AppViewModel.navigateToPaywall` becomes a logged no-op under the switch.
4. Verify: CI desktop test set (.github/workflows/mvp-gate.yml).

## Phase 2 — Android: delete AdMob + UMP

- Bind NoOps like desktop (`Factory.desktop.kt` is the template); `AdInitializerStateNoAds`.
- Fix `PrivacyMessagingManagerNoOp.consentGather()` (`TODO()` throws) and drop the
  `MainActivity` consent call.
- Remove `:shared:data:ads-admob`, `:shared:data:privacymessaging-google` deps + settings entries,
  catalog entries, manifest meta-data + AD_SERVICES_CONFIG property, `admob_app_id` strings,
  AD_ID permission.
- Guard `WallpaperActionButtonManagerDefault` `require(...)` reward branch.
- Verify: `./gradlew :app:android:assembleDebug assembleRelease` + desktop tests + DI checkModules;
  confirm no `com.google.android.gms.ads` in the merged manifest / dex.

## Phase 3 — iOS: delete Google Mobile Ads + UMP

- Podfile: drop `Google-Mobile-Ads-SDK`, `GoogleUserMessagingPlatform`; `pod install`.
- Delete `app/ios/wallApp/Ads/**` and native-ad feed cells; remove call sites
  (`WallApp.swift`, `FeedCollectionView.swift`, `AppDelegate.swift`, `InteropFactoryIos.swift`)
  and the matching `InteropFactory` bridge methods; Kotlin iOS bindings -> NoOp.
- Info.plists: remove `AdUnitIds`, `GADApplicationIdentifier`, `GADNativeAdValidatorEnabled`,
  `SKAdNetworkItems`.
- Verify: simulator build + launch, no GAD symbols in the binary.

## Phase 4 — App Store screenshots from the finished iPhone build.
