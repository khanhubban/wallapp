package wallapp.wallpaper.saver

import wallapp.content.model.WallpaperRemix
import wallapp.wallpaper.download.WallpaperDownloadState

interface WallpaperSaverManager {

    /**
     * Saves the downloaded image to the system photo library and returns how it ended
     * (suspends until the system reports the result).
     */
    suspend fun saveWallpaper(
        wallpaperDownloadState: WallpaperDownloadState.Success,
        wallpaperRemix: WallpaperRemix,
        photoAlbumName: String,
    ): WallpaperSaveOutcome
}