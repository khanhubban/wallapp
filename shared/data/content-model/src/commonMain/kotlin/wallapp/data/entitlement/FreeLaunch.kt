package wallapp.data.entitlement

/**
 * Compile-time switch for the free launch (StillScenes 1.0).
 *
 * While [ENABLED] is true every wallpaper is fully usable (HD download and set), no ads are shown
 * and no "Plus" upsell, paywall or purchase entry point is exposed anywhere in the UI. Billing is
 * not wired up yet, so those entry points would be dead ends.
 *
 * Flip to false in 1.1 when billing ships to restore the Plus / entitlement behaviour. Guards
 * across the codebase are marked with a `// FreeLaunch:` comment so they are easy to find.
 */
object FreeLaunch {
    const val ENABLED: Boolean = true
}
