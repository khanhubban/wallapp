package wallapp.content.state.wallpaper

import wallapp.data.entitlement.FreeLaunch
import wallapp.content.model.Wallpaper
import wallapp.data.collection.CollectionConnectionState
import wallapp.data.entitlement.isUnlockedCollection
import wallapp.data.wallpaper.WallpaperState

/**
 * TODO: Extend this to only return true if an entitlement is not available.
 */
fun Wallpaper.arbitrateWallpaperPreviewShowPlusButton(): Boolean {
    // FreeLaunch: no Plus badge on previews.
    if (FreeLaunch.ENABLED) return false
    return (isTrack || isInCollection)
}

fun Wallpaper.arbitrateWallpaperPreviewShowPlusButton(
    collectionConnectionState: CollectionConnectionState?,
): Boolean {
    // FreeLaunch: no Plus badge on previews.
    if (FreeLaunch.ENABLED) return false
    return isInCollection && collectionConnectionState?.isUnlocked != true
}

fun WallpaperState.arbitrateWallpaperPreviewShowPlusButton(): Boolean {
    // FreeLaunch: no Plus badge on previews.
    if (FreeLaunch.ENABLED) return false
    val wallpaper = wallpaper
    if (wallpaper.isInCollection) {
        return entitlementState?.isUnlockedCollection != true
    } else {
        return false
    }
}
