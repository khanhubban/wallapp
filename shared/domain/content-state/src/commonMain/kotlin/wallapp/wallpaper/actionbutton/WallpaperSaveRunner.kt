package wallapp.wallpaper.actionbutton

import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withTimeoutOrNull
import wallapp.content.model.WallpaperRemix
import wallapp.data.wallpaper.StaticWallpaperSize
import wallapp.log.Logger
import wallapp.wallpaper.download.WallpaperDownloadManager
import wallapp.wallpaper.saver.WallpaperSaveOutcome

/**
 * Downloads one wallpaper and saves it to Photos, then STOPS: it waits for this attempt's single
 * [WallpaperSaveOutcome] instead of collecting the never-ending per-wallpaper download state.
 * Call it after the Photos permission check.
 */
internal class WallpaperSaveRunner(
    private val wallpaperDownloadManager: WallpaperDownloadManager,
    private val isOffline: () -> Boolean,
    private val onOffline: suspend () -> Unit,
    private val onFailed: suspend (message: String?) -> Unit,
    private val timeoutMillis: Long = OutcomeTimeoutMillis,
) {

    /** Returns the outcome, or null if none arrived within [timeoutMillis] (safety backstop only). */
    suspend fun run(wallpaper: WallpaperRemix, staticWallpaperSize: StaticWallpaperSize): WallpaperSaveOutcome? {
        if (isOffline()) {
            val outcome = WallpaperSaveOutcome.Failed(wallpaper.id, "No internet connection")
            wallpaperDownloadManager.reportSaveOutcome(outcome)
            onOffline()
            return outcome
        }

        val outcome = coroutineScope {
            // Subscribe before starting: saveOutcomes is hot with no replay.
            val awaited = async(start = CoroutineStart.UNDISPATCHED) {
                withTimeoutOrNull(timeoutMillis) {
                    wallpaperDownloadManager.saveOutcomes.first { it.id == wallpaper.id }
                }
            }
            wallpaperDownloadManager.downloadStaticWallpaper(
                wallpaper = wallpaper,
                staticWallpaperSize = staticWallpaperSize,
            )
            awaited.await()
        }

        when (outcome) {
            is WallpaperSaveOutcome.Failed -> onFailed(outcome.message)
            null -> Log.w("run(${wallpaper.id.name}): no save outcome within ${timeoutMillis}ms")
            else -> Unit
        }
        return outcome
    }

    companion object {
        private val Log = Logger("WallpaperSaveRunner")
        const val OutcomeTimeoutMillis: Long = 10 * 60 * 1000L
    }
}
