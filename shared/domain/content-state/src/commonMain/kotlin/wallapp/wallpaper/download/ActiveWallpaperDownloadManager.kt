package wallapp.wallpaper.download

import co.touchlab.skie.configuration.annotations.FlowInterop
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.SharedFlow
import wallapp.content.model.Id
import wallapp.content.state.downloadstatus.DownloadStatusViewState

interface ActiveWallpaperDownloadManager {

    val activeDownloadStatus: Flow<DownloadStatusViewState?>

    /**
     * One [SaveResult] per attempt to save a wallpaper to Photos (drives the "Saved to Photos"
     * message). replay = 0, extraBufferCapacity = 4: collect it before saving.
     */
    @FlowInterop.Enabled
    val saveResults: SharedFlow<SaveResult>

    /**
     * Report that a save was refused at the Photos permission prompt. [id] is the wallpaper, or the
     * collection for Download All.
     */
    fun reportSavePermissionDenied(id: Id)
}
