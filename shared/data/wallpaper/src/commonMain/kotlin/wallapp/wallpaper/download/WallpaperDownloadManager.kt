package wallapp.wallpaper.download

import kotlinx.coroutines.flow.Flow
import wallapp.content.model.Id.RemixId
import wallapp.content.model.WallpaperRemix
import wallapp.data.wallpaper.StaticWallpaperSize
import wallapp.download.ActiveDownloadStatus
import wallapp.wallpaper.saver.WallpaperSaveOutcome

interface WallpaperDownloadManager {

    val activeDownloadsStatus: Flow<ActiveDownloadStatus>

    fun downloadStaticWallpaper(
        wallpaper: WallpaperRemix,
        staticWallpaperSize: StaticWallpaperSize,
        saveToSystemGallery: Boolean = true,
    ): Flow<WallpaperDownloadState>

    fun getWallpaperDownloadState(wallpaperId: RemixId, staticWallpaperSize: StaticWallpaperSize? = null): Flow<WallpaperDownloadState>

    fun cancelWallpaperDownload(wallpaper: WallpaperRemix, staticWallpaperSize: StaticWallpaperSize)

    /**
     * One event per attempt to save a wallpaper to the system photo library: saved, failed
     * (download or save error), or refused for lack of Photos permission. Hot, no replay.
     */
    val saveOutcomes: Flow<WallpaperSaveOutcome>

    /** Publishes a save outcome known outside this manager (e.g. the permission prompt was refused). */
    fun reportSaveOutcome(outcome: WallpaperSaveOutcome)

}
