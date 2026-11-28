package wallapp.content.state.wallpaper

import kotlinx.coroutines.flow.Flow
import wallapp.content.model.Id
import wallapp.content.model.WallpaperId
import wallapp.content.model.WallpaperRemix
import wallapp.content.model.WallpaperRemixMock
import wallapp.data.wallpaper.StaticWallpaperSize
import wallapp.wallpaper.actionbutton.WallpaperActionButtonManager
import wallapp.wallpaper.actionbutton.WallpaperActionButtonState
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class WallpaperShowcasePrimaryActionTest {

    private val wallpaper = WallpaperRemixMock(id = Id.RemixId("w7"))

    @Test
    fun freeLaunchSaveDownloadsCurrentWallpaperWithoutActionSheet() {
        val downloads = RecordingWallpaperActionButtonManager()
        val openedSheets = mutableListOf<WallpaperId>()
        val action = WallpaperShowcasePrimaryAction(downloads, openActionSheet = { openedSheets += it }, freeLaunch = true)

        action.onPrimaryTap(wallpaper.id, wallpaper)

        assertTrue(action.isDirectSave)
        assertEquals(listOf<Pair<WallpaperId, StaticWallpaperSize>>(wallpaper.id to StaticWallpaperSize.FullResolution), downloads.calls)
        assertTrue(openedSheets.isEmpty(), "Save must not open the action sheet")
    }

    @Test
    fun withoutFreeLaunchPrimaryActionOpensActionSheet() {
        val downloads = RecordingWallpaperActionButtonManager()
        val openedSheets = mutableListOf<WallpaperId>()
        val action = WallpaperShowcasePrimaryAction(downloads, openActionSheet = { openedSheets += it }, freeLaunch = false)

        action.onPrimaryTap(wallpaper.id, wallpaper)

        assertFalse(action.isDirectSave)
        assertTrue(downloads.calls.isEmpty())
        assertEquals(listOf<WallpaperId>(wallpaper.id), openedSheets)
    }
}

private class RecordingWallpaperActionButtonManager : WallpaperActionButtonManager {
    val calls = mutableListOf<Pair<WallpaperId, StaticWallpaperSize>>()

    override fun downloadWallpaper(wallpaper: WallpaperRemix, staticWallpaperSize: StaticWallpaperSize) {
        calls += wallpaper.id to staticWallpaperSize
    }

    override fun getWallpaperActionWithDownloadButtonState(
        wallpaperId: Id.RemixId,
        canShowPlusButton: Boolean,
        canShowRewardAdLoadingButton: Boolean,
        staticWallpaperSize: StaticWallpaperSize,
        onHeroAction: (() -> Unit)?,
        showRewardAd: (() -> Unit)?,
    ): Flow<WallpaperActionButtonState> = error("unused")

    override fun getWallpaperActionWithoutDownloadButtonState(
        wallpaperId: Id.RemixId,
        canShowPlusButton: Boolean,
        canShowRewardAdLoadingButton: Boolean,
        staticWallpaperSize: StaticWallpaperSize,
        onHeroAction: (() -> Unit)?,
        showRewardAd: (() -> Unit)?,
    ): Flow<WallpaperActionButtonState> = error("unused")
}
