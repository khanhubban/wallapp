# StillScenes: design research from Mobbin (2026-11-14)

Images are in `/Users/hubbankhan/reports/stillscenes-mobbin-research-2026-11-14/` (25 files, named by screen number and app). Links go to each screen on Mobbin.

Notes: the folder of StillScenes' own screenshots (`stillscenes-screens-2026-11-14`) was empty when I checked, so there is no side-by-side comparison yet. Everything below is about adapting ideas, not copying any app's look, branding or artwork.

## Top 10 recommendations (most impact first)

1. **Add one line of "why" to the welcome screen, and make sign-in secondary.**
   - Change: keep the aurora backdrop. Add a short headline and one sentence (for example, what "From Orbit" is, and that it is free with no ads). Make "Skip for now" the friendliest button and sign-in a smaller option underneath.
   - Done well by: [Calm daily reflection intro](https://mobbin.com/screens/d3b4dfa4-1b11-4db3-aaab-72a2a4ce8e81?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (picture, one title, two lines, one big button). [Not Boring Camera](https://mobbin.com/flows/1d328006-8692-4556-a642-f60fab639b3d) shows a privacy line under the permissions.
   - Effort: S.
   - Why: a first screen with only sign-in buttons looks like a gate, and App Store reviewers and new users judge that fast. Sign-in only syncs favourites, so it should not be the star.

2. **Replace the "how to set it as wallpaper" gap with a short step sheet after Download.**
   - Change: after saving, show a bottom sheet with 3 numbered steps (Photos, Share, Use as Wallpaper). Each step gets a small picture and there is a "Got it" button. Add a "Don't show again" tick.
   - Done well by: [talabat widget steps](https://mobbin.com/screens/2f68839e-8d97-493c-934f-6d0a0686860b?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Shopee annotated screenshot](https://mobbin.com/screens/36c83493-cd36-4004-872d-539fb77d1b9e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Saily numbered list](https://mobbin.com/screens/57068117-0b2a-44ef-955e-ad24eb3ca535?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
   - Effort: M (the pictures take the time).
   - Why: this is the biggest iPhone-specific hurdle. Users who do not know the trick will think the app is broken.

3. **Show the credit under the photo, in the viewer.**
   - Change: put the photographer and "NASA" credit as a small caption under or over the photo, with an "i" to open a fuller sheet (title, date, mission, the licence). Use serif type to match the website.
   - Done well by: [Noom art viewer](https://mobbin.com/screens/b67fe0e0-5df7-4f38-8412-1a706c0bd49d?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (title, artist and place in small type under the picture). [Halide info sheet](https://mobbin.com/screens/c2b0a38f-51af-4545-9ca4-332aae5688e3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (tidy grid of facts in a dark rounded sheet). [Apple Photos info](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
   - Effort: S to M.
   - Why: credits are the point of this collection and they build trust. A visible credit also helps with licensing questions.

4. **Add a "preview on lock screen" toggle in the viewer.**
   - Change: a button that overlays a fake clock and date on the photo, so the user sees how it will look. Hide it with one tap.
   - Done well by: [Me+ lock-screen preview](https://mobbin.com/screens/f6f701a3-3376-4f69-9475-3221c9c74353?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Opera preview with pinch-to-position hint](https://mobbin.com/screens/023189fd-f779-4f69-be8a-acec6d192ebf?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
   - Effort: S to M.
   - Why: it is the one feature a wallpaper app is expected to have, and it makes "will this look good?" answerable before download.

5. **Make the viewer chrome quiet.**
   - Change: tap to hide or show controls. Use one floating rounded bar at the bottom (heart, info, share) plus a separate download button, so controls never fight the photo.
   - Done well by: [Apple Photos bottom bar](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (round buttons on a soft bar), [ElevenLabs result screen](https://mobbin.com/screens/e4ad6aa7-5df3-41b4-a557-5be6be0fd0fe?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (heart-free, just share and download pills).
   - Effort: M.
   - Why: a calm app should let the photo do the talking.

6. **Confirm downloads with a small, calming toast.**
   - Change: a brief message at the top or bottom ("Saved to Photos") with a "How to set it" link that opens the step sheet from #2. No pop-up that blocks the screen.
   - Done well by: [Grok Bot "Saved to Photos"](https://mobbin.com/screens/b127a05d-4e3b-4edc-8809-b6324f2a66dd?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [YouTube "Image saved"](https://mobbin.com/screens/4e7edfd3-b95d-473c-9de8-f170c196d5e1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
   - Effort: S.
   - Why: users need proof it worked and a nudge to the next step.

7. **Give Home one big hero, then rows.**
   - Change: top of Home is one large picture card ("Featured" or "Photo of the day") with a title; below it, one horizontal row per collection. Keep it to 2 or 3 sections while there is one collection.
   - Done well by: [komoot big card](https://mobbin.com/screens/51f72ecc-4f0e-4bf9-a61b-4e5fe458595f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (one card, a save and a share action), [Calm Home rows](https://mobbin.com/screens/1022d14b-484f-42c5-857c-165486a41450?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [TIDE daily](https://mobbin.com/screens/86b31d49-6c3b-43e7-8ed8-a4e9612d97c1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (date strip with one picture per day).
   - Effort: M.
   - Why: with 46 photos, one strong hero plus a tidy grid feels complete. A day strip could later turn into a gentle "one photo a day" ritual with no pressure.

8. **Write friendly empty states for Favourites.**
   - Change: a small icon, one soft sentence that tells the user where to find the heart, and a button back to browsing. Mention that signing in saves favourites across phones (this is the only place the sign-in pitch belongs).
   - Done well by: [VSCO favourites](https://mobbin.com/screens/416c3b67-8816-4da5-ad19-b37612fe4328?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Google Photos favourites](https://mobbin.com/screens/3f739a08-4f38-43b9-8810-3e713872a096?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (a sync offer banner that can be dismissed with "No thanks").
   - Effort: S.
   - Why: good place for a soft sign-in prompt that is dismissible and appears only after the user cares.

9. **Settings: honest account section with Delete account.**
   - Change: three groups (Account, About and credits, Legal). Under Account: Sign out and Delete account. Delete leads to a plain screen that says what is removed (favourites sync only; downloaded photos stay), then a confirm button. Apple requires in-app delete when you offer sign-in.
   - Done well by: [talabat delete screen](https://mobbin.com/screens/121be2c9-b67a-411c-8548-3343fb94b84f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [Uxcel settings with delete](https://mobbin.com/screens/4e3c424e-6590-4492-ae2b-bdbf4b735526?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [One profile list](https://mobbin.com/screens/5b09d405-1cbf-484c-b1f1-f00891f6de53?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
   - Effort: M.
   - Why: this is an App Store review requirement, so it is the most likely thing to get the app rejected if missing.

10. **Plan a "Mood" or "Colour" browse, but only when there are more collections.**
    - Change: later, add a search tab with cards for moods (for example "Night", "Blue", "Quiet") and a colour palette picker. Not needed with 46 photos in one collection.
    - Done well by: [Philips Hue mood groups](https://mobbin.com/screens/8117f41c-4362-4847-9aa2-2df7070393f2?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) (named groups of image tiles), [Pinterest colour palette sheet](https://mobbin.com/screens/c9adf5b8-06b1-43cc-8d5c-47bce6007855?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp).
    - Effort: L.
    - Why: it is the natural next step once there are more than one or two collections. Not a launch need.

## Per-screen references

### 1. First run
- [Calm daily reflection](https://mobbin.com/screens/d3b4dfa4-1b11-4db3-aaab-72a2a4ce8e81?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): a floating collage of pictures, one title, a two-line promise, one button. This is the pattern for your welcome.
- [Calm scene picker](https://mobbin.com/screens/63f31188-3ada-4c42-ba77-e2c783743ba7?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): a full-bleed photo with white buttons at the bottom. Works well because the photo is the welcome.
- [Not Boring Camera onboarding](https://mobbin.com/flows/1d328006-8692-4556-a642-f60fab639b3d): a privacy line under the list ("we don't collect personal data"). You could say the same about the app.
- Idea for you: use one of the real orbit photos as the welcome backdrop instead of only an aurora.

### 2. Home
- [komoot](https://mobbin.com/screens/51f72ecc-4f0e-4bf9-a61b-4e5fe458595f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): one large hero card with small save and share actions below.
- [Headspace Explore](https://mobbin.com/screens/9fb74046-d5b5-4af9-9204-78cacdd67661?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): clear section titles with a "Featured collection" banner.
- [TIDE](https://mobbin.com/screens/86b31d49-6c3b-43e7-8ed8-a4e9612d97c1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): daily picture with a week strip at the top.
- [Calm Home](https://mobbin.com/screens/1022d14b-484f-42c5-857c-165486a41450?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): rows with "See All". Note the floating tab bar.

### 3. Collection detail
- [Cosmos clean grid](https://mobbin.com/screens/8a5256fe-6d55-418f-8799-f26393bd4c4c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): centred title, a count ("46 elements") and a bare two-column grid with gaps.
- [Cosmos collection header](https://mobbin.com/screens/0195a7f3-d5dd-4d67-ba1b-432aa9952de3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): title, author line and a mixed-height grid. Borrow the "title, who made it, count" block for the About line.
- Idea for you: a tall cover image at the top with the title over it, then a short "About this collection" paragraph that credits NASA and the astronauts.

### 4. Full-screen viewer
- [Halide info sheet](https://mobbin.com/screens/c2b0a38f-51af-4545-9ca4-332aae5688e3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): small drag handle, a neat two-column grid of facts, and a row of icons at the bottom.
- [Apple Photos viewer](https://mobbin.com/screens/ce9e3f3f-aa83-4850-ac0e-9eb3c3ff5a40?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): back button, round share and heart buttons, a thin thumbnail strip to jump between photos.
- [Noom](https://mobbin.com/screens/b67fe0e0-5df7-4f38-8412-1a706c0bd49d?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): credit and a short story under the picture, with a "1/10" counter and arrow buttons.
- [Me+ lock-screen preview](https://mobbin.com/screens/f6f701a3-3376-4f69-9475-3221c9c74353?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): big clock and date over the photo, with Cancel and Set at the bottom.
- [Opera preview](https://mobbin.com/screens/023189fd-f779-4f69-be8a-acec6d192ebf?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): also shows home-screen icon placeholders and a "pinch to zoom and position" hint.

### 5. Download and how to set it
- [talabat](https://mobbin.com/screens/2f68839e-8d97-493c-934f-6d0a0686860b?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): numbered steps with a small illustration at the right of each. Best match.
- [Shopee](https://mobbin.com/screens/36c83493-cd36-4004-872d-539fb77d1b9e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): one annotated screenshot with numbered arrows. Cheaper to make than separate pictures.
- [Grok Bot toast](https://mobbin.com/screens/b127a05d-4e3b-4edc-8809-b6324f2a66dd?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): green "Saved to Photos" pill, with the picture still visible.
- [YouTube toast](https://mobbin.com/screens/4e7edfd3-b95d-473c-9de8-f170c196d5e1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): dark message bar above the save button.

### 6. Favourites and empty states
- [VSCO](https://mobbin.com/screens/416c3b67-8816-4da5-ad19-b37612fe4328?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): a one-sentence hint pointing at the star icon, plus a dismissible "new" banner.
- [Google Photos](https://mobbin.com/screens/3f739a08-4f38-43b9-8810-3e713872a096?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): an illustration, a short line, and a soft sync card with "No thanks".
- [Apple Freeform](https://mobbin.com/screens/3498fff3-3aeb-4579-95a8-7f5024695624?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): the minimal version (just a grey heart and two words). Good fit for a quiet app.

### 7. Search and filters
- [Pinterest palette sheet](https://mobbin.com/screens/c9adf5b8-06b1-43cc-8d5c-47bce6007855?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): six small four-colour swatches in a bottom sheet.
- [Philips Hue](https://mobbin.com/screens/8117f41c-4362-4847-9aa2-2df7070393f2?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): small captioned tiles grouped under mood headings ("Dreamy", "Futuristic").
- [timespent](https://mobbin.com/screens/704c3c14-c447-48fd-8835-fc91c78fb6c9?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): search box with a scroll row of one-word tags (pastel, retro).

### 8. Settings, account, about
- [talabat delete account](https://mobbin.com/screens/121be2c9-b67a-411c-8548-3343fb94b84f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): plain explanation, a tick box to confirm, "Keep account" as the soft option.
- [Uxcel](https://mobbin.com/screens/4e3c424e-6590-4492-ae2b-bdbf4b735526?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): Log out and Delete account at the bottom, version number under them.
- [One profile](https://mobbin.com/screens/5b09d405-1cbf-484c-b1f1-f00891f6de53?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp) and [legal list](https://mobbin.com/screens/7a93d414-2134-4e03-9b08-9553d2652aff?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp): a dark, short settings page and a plain list for Terms, Privacy and Licences. A natural home for "Photo credits and licences".

### 9. Motion and feel (what the screenshots suggest; stills cannot show timing)
- Apple Photos [flow](https://mobbin.com/flows/20451a7a-5e55-476e-aa07-0a0e074ad1b5?tab=screens): tapping a grid thumbnail expands that same picture to full screen, and the chrome fades in. Aim for the same "picture grows from where you tapped" feel. Standard SwiftUI/Flutter hero transitions can do this.
- Sheets (Halide, Google Photos): the info sheet rises from the bottom with a visible drag handle and rounded top corners, and it can be dragged back down. Keep the photo visible above it.
- Calm and Tiimo pair soft gradients with big rounded cards, so motion is slow and fades rather than snappy slides. Use gentle fades for toasts and the lock-screen overlay.
- I could not verify exact animation timings from stills. Test on a real device.

## Don't copy
- **Paywall-first onboarding.** Halide and Calm open with a trial offer ("Try free", "Try for $0", renewal reminders). StillScenes is free with no ads, so there is nothing to sell. Use this only as a lesson in how to keep the buttons simple.
- **Streaks, badges and daily-goal nags.** Calm and Forest style habit loops clash with a quiet app. A "photo of the day" is fine, but never a "you missed a day" message.
- **Notification and rating pop-ups at launch.** Ask for nothing on first run. If you ever ask for a rating, do it after a successful save, once.
- **Account walls.** Letterboxd's long "tell us what you've seen" welcome and Photoroom's quiz-style questions ask the user for effort before value. Keep sign-in optional and late.
- **Promotional banners** (Calm's "Subscribe to Family Plan"). Keep Home free of anything that is not a photo.
- **Cloning.** Take layouts and ideas only. Do not reuse another app's colours, mascots, illustrations or copy (the talabat, Shopee, Calm and Halide pictures are theirs).

## Image index (folder: stillscenes-mobbin-research-2026-11-14)
01 onboarding: calm-daily-reflection, calm-scene-picker, notboring-privacy
02 home: calm-rows, headspace-explore, tide-daily, komoot-hero
03 collection: cosmos-grid, cosmos-header
04 viewer: halide-info-sheet, applephotos-info, noom-credit-text, meplus-clock-preview, opera-set-wallpaper
05 save and how-to: talabat-steps, shopee-annotated, grok-toast, youtube-toast
06 empty: vsco-favorites, googlephotos-favorites
07 search: pinterest-palette, philipshue
08 settings: delete-talabat, delete-uxcel, profile-one
