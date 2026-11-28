package wallapp.wallpaper.saver

import wallapp.content.model.Id

/**
 * How an attempt to save a wallpaper to the system photo library ended.
 * Exactly one is emitted per save attempt via [wallapp.wallpaper.download.WallpaperDownloadManager.saveOutcomes].
 */
sealed interface WallpaperSaveOutcome {

    val id: Id

    /** The image is in the photo library (just saved, or it was already there). */
    data class Saved(override val id: Id) : WallpaperSaveOutcome

    /** The download or the save itself failed. */
    data class Failed(override val id: Id, val message: String? = null) : WallpaperSaveOutcome

    /** The user has not allowed (or has revoked) access to the photo library. */
    data class PermissionDenied(override val id: Id) : WallpaperSaveOutcome

    /** The download was cancelled before anything was saved. Not shown to the user. */
    data class Cancelled(override val id: Id) : WallpaperSaveOutcome
}
