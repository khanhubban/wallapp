package wallapp.wallpaper.download

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import wallapp.content.model.Id
import wallapp.content.state.downloadstatus.DownloadStatusViewState
import wallapp.download.ActiveDownloadStatus
import wallapp.pixel.text.TextStyleSubheadingActive
import wallapp.resources.string.StringRepository
import wallapp.wallpaper.saver.WallpaperSaveOutcome

class ActiveWallpaperDownloadManagerDefault(
    private val strings: StringRepository,
    private val wallpaperDownloadManager: WallpaperDownloadManager,
    coroutineScope: CoroutineScope,
) : ActiveWallpaperDownloadManager {

    private val saveResultFlow = MutableSharedFlow<SaveResult>(replay = 0, extraBufferCapacity = 4)
    override val saveResults: SharedFlow<SaveResult> = saveResultFlow.asSharedFlow()

    override fun reportSavePermissionDenied(id: Id) {
        wallpaperDownloadManager.reportSaveOutcome(WallpaperSaveOutcome.PermissionDenied(id))
    }

    init {
        coroutineScope.launch {
            wallpaperDownloadManager.saveOutcomes.collect { outcome ->
                outcome.toSaveResult()?.let { saveResultFlow.emit(it) }
            }
        }
    }

    override val activeDownloadStatus: Flow<DownloadStatusViewState?>
        get() = wallpaperDownloadManager.activeDownloadsStatus.map { status ->
            when (status) {
                is ActiveDownloadStatus.InProgress -> DownloadStatusViewState(
                    title = TextStyleSubheadingActive(strings.downloading),
                    summary = TextStyleSubheadingActive(
                        strings.downloadingProgressCount(
                            status.currentDownloadIndex + 1,
                            status.totalDownloadCount
                        )
                    ),
                    progress = status.currentDownloadProgress,
                    totalDownloadCount = status.totalDownloadCount
                )

                /* is ActiveDownloadStatus.Completed -> DownloadStatusViewState(
                     title = TextStyleSubheadingActive(strings.downloaded),
                     summary = TextStyleSubheadingActive(strings.successfulDownloadCount(status.successfulDownloadCount)),
                     progress = 1f
                 )*/

                else -> null
            }
        }
}

private fun WallpaperSaveOutcome.toSaveResult(): SaveResult? = when (this) {
    is WallpaperSaveOutcome.Saved -> SaveResult.Saved(id.name)
    is WallpaperSaveOutcome.Failed -> SaveResult.Failed(id.name)
    is WallpaperSaveOutcome.PermissionDenied -> SaveResult.PermissionDenied(id.name)
    // The user cancelled the download: nothing to tell them.
    is WallpaperSaveOutcome.Cancelled -> null
}
