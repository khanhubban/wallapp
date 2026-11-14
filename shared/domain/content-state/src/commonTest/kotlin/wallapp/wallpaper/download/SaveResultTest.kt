package wallapp.wallpaper.download

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import wallapp.content.model.Id
import wallapp.content.model.Wallpaper
import wallapp.content.model.WallpaperRemix
import wallapp.content.model.WallpaperRemixMock
import wallapp.data.DataHandle
import wallapp.data.content.media.ContentMediaGetResult
import wallapp.data.content.media.ContentMediaRepository
import wallapp.data.wallpaper.StaticWallpaperSize
import wallapp.download.DownloadManagerMock
import wallapp.download.DownloadState
import wallapp.image.ImageModel
import wallapp.image.sized.SizedImage
import wallapp.media.model.MediaHolder
import wallapp.media.model.MediaId
import wallapp.pixel.image.ImageViewSpec
import wallapp.pixel.image.ImageViewState
import wallapp.resources.string.StringRepositoryPreset
import wallapp.system.photo.status.SystemPhotoStatus
import wallapp.wallpaper.cache.WallpaperCacheStatus
import wallapp.wallpaper.cache.WallpaperImageCache
import wallapp.wallpaper.saver.WallpaperSaveOutcome
import wallapp.wallpaper.saver.WallpaperSaverManager
import wallapp.wallpaper.systemphotostatus.WallpaperSystemPhotoStatusManager
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * Drives the real [WallpaperDownloadManagerDefault] + [ActiveWallpaperDownloadManagerDefault] with
 * fakes at the edges (network download, Photos saver) and checks what [SaveResult]s come out.
 */
class SaveResultTest {

    private val wallpaper = WallpaperRemixMock(id = Id.RemixId("w1"))

    private class Harness(
        scope: CoroutineScope,
        downloadResult: DownloadState,
        saverOutcome: (WallpaperRemix) -> WallpaperSaveOutcome,
    ) {
        val saver = FakeSaver(saverOutcome)
        val wallpaperDownloadManager = WallpaperDownloadManagerDefault(
            downloadManager = DownloadManagerMock(downloadResult),
            contentMediaRepository = FakeContentMediaRepository,
            wallpaperDownloadEventManager = WallpaperDownloadEventManagerNoOp,
            wallpaperImageCache = DisabledImageCache,
            wallpaperSystemPhotoStatusManager = NotInLibraryPhotoStatusManager,
            wallpaperSaverManagerLazy = { saver },
            coroutineScopeMain = scope,
            coroutineScopeIo = scope,
        )
        val activeManager = ActiveWallpaperDownloadManagerDefault(
            strings = StringRepositoryPreset(),
            wallpaperDownloadManager = wallpaperDownloadManager,
            coroutineScope = scope,
        )
    }

    private fun TestScope.collectResults(harness: Harness): List<SaveResult> {
        val results = mutableListOf<SaveResult>()
        backgroundScope.launch { harness.activeManager.saveResults.collect { results += it } }
        return results
    }

    @Test
    fun saveResultSaved() = runTest(UnconfinedTestDispatcher()) {
        val harness = Harness(backgroundScope, downloadSuccess) { WallpaperSaveOutcome.Saved(it.id) }
        val results = collectResults(harness)

        harness.wallpaperDownloadManager.downloadStaticWallpaper(wallpaper, StaticWallpaperSize.FullResolution)
        advanceUntilIdle()

        assertEquals(listOf<SaveResult>(SaveResult.Saved("w1")), results)
        assertEquals(1, harness.saver.calls)
    }

    @Test
    fun saveResultFailed() = runTest(UnconfinedTestDispatcher()) {
        val harness = Harness(backgroundScope, downloadError) { WallpaperSaveOutcome.Saved(it.id) }
        val results = collectResults(harness)

        harness.wallpaperDownloadManager.downloadStaticWallpaper(wallpaper, StaticWallpaperSize.FullResolution)
        advanceUntilIdle()

        assertEquals(listOf<SaveResult>(SaveResult.Failed("w1")), results)
        assertEquals(0, harness.saver.calls, "Nothing to save when the download failed")
    }

    @Test
    fun saveResultFailedWhenPhotosRejectsTheImage() = runTest(UnconfinedTestDispatcher()) {
        val harness = Harness(backgroundScope, downloadSuccess) { WallpaperSaveOutcome.Failed(it.id, "disk full") }
        val results = collectResults(harness)

        harness.wallpaperDownloadManager.downloadStaticWallpaper(wallpaper, StaticWallpaperSize.FullResolution)
        advanceUntilIdle()

        assertEquals(listOf<SaveResult>(SaveResult.Failed("w1")), results)
    }

    @Test
    fun saveResultPermissionDenied() = runTest(UnconfinedTestDispatcher()) {
        val harness = Harness(backgroundScope, downloadSuccess) { WallpaperSaveOutcome.Saved(it.id) }
        val results = collectResults(harness)

        // The Photos permission prompt was refused: no download starts, the refusal is reported.
        harness.activeManager.reportSavePermissionDenied(wallpaper.id)
        advanceUntilIdle()

        assertEquals(listOf<SaveResult>(SaveResult.PermissionDenied("w1")), results)
        assertEquals(0, harness.saver.calls)
    }

    @Test
    fun saveResultPermissionDeniedBySaver() = runTest(UnconfinedTestDispatcher()) {
        // Access revoked between the prompt and the save: the saver itself reports the refusal.
        val harness = Harness(backgroundScope, downloadSuccess) { WallpaperSaveOutcome.PermissionDenied(it.id) }
        val results = collectResults(harness)

        harness.wallpaperDownloadManager.downloadStaticWallpaper(wallpaper, StaticWallpaperSize.FullResolution)
        advanceUntilIdle()

        assertEquals(listOf<SaveResult>(SaveResult.PermissionDenied("w1")), results)
    }

    private companion object {
        val downloadSuccess = DownloadState.Success(
            url = "https://example.com/w1.jpg",
            dataHandle = DataHandle.fromBytesCompat(ByteArray(1)),
        )
        val downloadError = DownloadState.Error(url = "https://example.com/w1.jpg", message = "offline")
    }
}

private class FakeSaver(
    private val outcome: (WallpaperRemix) -> WallpaperSaveOutcome,
) : WallpaperSaverManager {
    var calls = 0

    override suspend fun saveWallpaper(
        wallpaperDownloadState: WallpaperDownloadState.Success,
        wallpaperRemix: WallpaperRemix,
        photoAlbumName: String,
    ): WallpaperSaveOutcome {
        calls++
        return outcome(wallpaperRemix)
    }
}

private object FakeContentMediaRepository : ContentMediaRepository {
    override fun getImageViewState(
        mediaHolder: MediaHolder,
        sizedImage: SizedImage,
        imageViewSpec: ImageViewSpec,
    ): ImageViewState = error("unused")

    override fun getWallpaperMedia(
        wallpaper: Wallpaper,
        staticWallpaperSize: StaticWallpaperSize,
    ): Flow<ContentMediaGetResult> = flowOf(
        ContentMediaGetResult.Success(ImageModel.UrlImage("https://example.com/w1.jpg"), MediaId(1)),
    )
}

private object DisabledImageCache : WallpaperImageCache {
    override val enabled: Boolean = false
    override suspend fun putStaticWallpaper(id: Id.RemixId, staticWallpaperSize: StaticWallpaperSize, dataHandle: DataHandle) = false
    override fun getStaticWallpaperCacheStatus(id: Id.RemixId, staticWallpaperSize: StaticWallpaperSize): Flow<WallpaperCacheStatus> =
        flowOf(WallpaperCacheStatus.NotCached)
    override fun isCached(id: Id.RemixId, staticWallpaperSize: StaticWallpaperSize) = false
    override fun clearCache() = Unit
}

private object NotInLibraryPhotoStatusManager : WallpaperSystemPhotoStatusManager {
    override suspend fun getSystemPhotoStatus(id: Id): SystemPhotoStatus = SystemPhotoStatus.NotInPhotoLibrary
    override fun getSystemPhotoStatusFlow(id: Id): Flow<SystemPhotoStatus> = MutableStateFlow(SystemPhotoStatus.NotInPhotoLibrary)
    override fun setSystemPhotoStatus(id: Id, status: SystemPhotoStatus) = Unit
    override fun setPollSystemPhotoStatusForId(id: Id?) = Unit
}
