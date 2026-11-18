# StillScenes iPhone launch plan (2026-11-19)

Branch: `feat/ios-redesign` (worktree `wallapp-ios`). Goal: StillScenes 1.0 free on the App Store.
Owner's choice on 2026-11-19 was to fix what's in the app and ship, and redesign only the top of
Explore. The larger redesign waits until after 1.0.

## Done on 2026-11-19 (commit dd831aa)

| Owner's report | Cause | Fix |
|---|---|---|
| Search bar stuck, photos above and below it sliding | The hero moved at a parallax speed (×0.67) while a floating search bar followed its own scroll rules | New Explore top: "Explore" title, search field and a "This week" card row, all scrolling 1:1 with the grid. Only a blurred status-bar backdrop is pinned. |
| Remove Featured Artist | – | Highlight removed from the shared code (Android too) |
| Wallpaper of the Week = Collection of the Week | The configured wallpaper id isn't in catalog 20261115-01, so it fell back to the collection's cover | The wallpaper can never be the collection's cover or one of its photos. With no valid id set, both rotate every Monday 00:00 UTC. 13 tests. |
| New UI from Mobbin references | – | Pattern from DailyArt / VSCO Discover / Calm: big title, still search field, cards. Our own styling. |
| Hide Licenses | – | Row removed from Account > About. Debug Settings only shows in debug builds. Photo credits stays (NASA/Unsplash require it). |

Checked: iOS simulator tour (Explore, scroll, card row, tap each card, search, Account), Android
`assembleDebug`, desktop tests 458 run / 1 failing (`ModulesMvpTest`, known-broken before this work).

## Left before submitting

1. **Sign-in on a real iPhone** (blocker). Apple/Google sign-in fails on the owner's iPhone 16.
   Needs the owner to add their Apple ID in Xcode → Settings → Accounts so Claude can install
   to the phone and read the error.
2. **Release build** (blocker, Claude). Never built yet. Archive, then run on the simulator against
   the prod catalog. Check that Debug Settings is absent.
3. **App Store Connect record** (owner). Bundle `app.stillscenes`, name "StillScenes".
4. **Screenshots** (Claude, after 2). 6.9" (1320 × 2868) from the Release build, via the screen tour.
5. **Store listing text + privacy answers** (Claude drafts, owner submits). Privacy, support and terms
   URLs are live (200 on 2026-11-19).
6. **TestFlight upload** (Claude, needs owner OK). Then the owner installs it on their phone.
7. **Submit for review** (owner).

Not for 1.0: lock-screen preview, browse by colour/mood, the full Mobbin redesign of For You
and Account, paid supporter unlock.
