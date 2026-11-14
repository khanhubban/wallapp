package wallapp.wallpaper.download

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.flowOf
import wallapp.content.model.Id
import wallapp.content.state.downloadstatus.DownloadStatusViewState

object ActiveWallpaperDownloadManagerNoOp : ActiveWallpaperDownloadManager {

    override val activeDownloadStatus: Flow<DownloadStatusViewState?> = flowOf(null)

    override val saveResults: SharedFlow<SaveResult> = MutableSharedFlow<SaveResult>().asSharedFlow()

    override fun reportSavePermissionDenied(id: Id) = Unit
}