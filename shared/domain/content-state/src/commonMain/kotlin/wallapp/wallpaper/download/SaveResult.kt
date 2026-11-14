package wallapp.wallpaper.download

import co.touchlab.skie.configuration.annotations.SealedInterop

/**
 * Result of saving a wallpaper to Photos, for the "Saved to Photos" message.
 *
 * [wallpaperId] is the wallpaper's id name (`Id.RemixId.name`). For a collection-wide save
 * (Download All) refused at the permission prompt, it is the collection's id name instead.
 */
@SealedInterop.Enabled
sealed interface SaveResult {
    val wallpaperId: String

    data class Saved(override val wallpaperId: String) : SaveResult
    data class Failed(override val wallpaperId: String) : SaveResult
    data class PermissionDenied(override val wallpaperId: String) : SaveResult
}
