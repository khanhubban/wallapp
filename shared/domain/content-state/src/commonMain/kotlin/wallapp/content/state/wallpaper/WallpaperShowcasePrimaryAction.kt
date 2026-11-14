package wallapp.content.state.wallpaper

import wallapp.content.model.WallpaperId
import wallapp.content.model.WallpaperRemix
import wallapp.data.entitlement.FreeLaunch
import wallapp.data.wallpaper.StaticWallpaperSize
import wallapp.log.Logger
import wallapp.wallpaper.actionbutton.WallpaperActionButtonManager

/**
 * What the wallpaper viewer's primary button ("Save") does.
 *
 * FreeLaunch: one tap saves the wallpaper being viewed to Photos (full resolution) through
 * [WallpaperActionButtonManager.downloadWallpaper] - the same Photos-permission request, network
 * check and SaveResult reporting as the action sheet's download button. Otherwise it opens the
 * per-wallpaper action sheet, as before.
 */
class WallpaperShowcasePrimaryAction(
    private val wallpaperActionButtonManager: WallpaperActionButtonManager,
    private val openActionSheet: (WallpaperId) -> Unit,
    private val freeLaunch: Boolean = FreeLaunch.ENABLED,
) {

    /** True when the primary action saves directly instead of opening the action sheet. */
    val isDirectSave: Boolean
        get() = freeLaunch

    /**
     * @param wallpaper the wallpaper with [wallpaperId], if loaded. Without it a direct save is not
     * possible, so the action sheet opens instead.
     */
    fun onPrimaryTap(wallpaperId: WallpaperId, wallpaper: WallpaperRemix?) {
        if (isDirectSave && wallpaper != null && wallpaper.id == wallpaperId) {
            Log.d("onPrimaryTap(): saving ${wallpaperId.name}")
            wallpaperActionButtonManager.downloadWallpaper(wallpaper, SaveSize)
        } else {
            openActionSheet(wallpaperId)
        }
    }

    companion object {
        private val Log = Logger("WallpaperShowcasePrimaryAction")

        /** The original photo (1440 x 3120), same size as Download All. */
        val SaveSize: StaticWallpaperSize = StaticWallpaperSize.FullResolution
    }
}
