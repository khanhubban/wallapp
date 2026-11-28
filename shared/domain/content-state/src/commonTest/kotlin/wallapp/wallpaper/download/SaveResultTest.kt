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
import wallapp.wallpaper.actionbutton.WallpaperSaveRunner
import wallapp.wallpaper.saver.WallpaperSaverManager
import wallapp.wallpaper.systemphotostatus.WallpaperSystemPhotoStatusManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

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

    // --- One-tap Save (WallpaperSaveRunner): each tap ends with exactly one outcome ---

    private class RunnerHarness(scope: CoroutineScope, downloadResult: DownloadState, var offline: Boolean = false) {
        val downloadManagerMock = DownloadManagerMock(downloadResult)
        val saver = FakeSaver { WallpaperSaveOutcome.Saved(it.id) }
        val wallpaperDownloadManager = WallpaperDownloadManagerDefault(
            downloadManager = downloadManagerMock,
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
        val offlineScreens = mutableListOf<Unit>()
        val failedScreens = mutableListOf<String?>()
        val runner = WallpaperSaveRunner(
            wallpaperDownloadManager = wallpaperDownloadManager,
            isOffline = { offline },
            onOffline = { offlineScreens += Unit },
            onFailed = { failedScreens += it },
        )
    }

    private fun TestScope.collectResults(harness: RunnerHarness): List<SaveResult> {
        val results = mutableListOf<SaveResult>()
        backgroundScope.launch { harness.activeManager.saveResults.collect { results += it } }
        return results
    }

    @Test
    fun twoConsecutiveSavesEachCompleteWithOneOutcome() = runTest(UnconfinedTestDispatcher()) {
        val harness = RunnerHarness(backgroundScope, downloadSuccess)
        val results = collectResults(harness)

        // run() returning at all proves the collector ended (the old code collected forever).
        val first = harness.runner.run(wallpaper, StaticWallpaperSize.FullResolution)
        val second = harness.runner.run(wallpaper, StaticWallpaperSize.FullResolution)

        assertIs<WallpaperSaveOutcome.Saved>(first)
        assertIs<WallpaperSaveOutcome.Saved>(second)
        assertEquals(2, harness.saver.calls)
        assertEquals(listOf<SaveResult>(SaveResult.Saved("w1"), SaveResult.Saved("w1")), results)
        assertEquals(emptyList(), harness.failedScreens)
    }

    @Test
    fun earlierFailureIsNotReplayedOnTheNextSave() = runTest(UnconfinedTestDispatcher()) {
        val harness = RunnerHarness(backgroundScope, downloadError)
        val results = collectResults(harness)

        val first = harness.runner.run(wallpaper, StaticWallpaperSize.FullResolution)
        harness.downloadManagerMock.updateFinalResult(downloadSuccess)
        val second = harness.runner.run(wallpaper, StaticWallpaperSize.FullResolution)

        assertIs<WallpaperSaveOutcome.Failed>(first)
        assertIs<WallpaperSaveOutcome.Saved>(second)
        assertEquals(listOf<String?>("offline"), harness.failedScreens, "Error screen shown once, for the failed tap only")
        assertEquals(listOf<SaveResult>(SaveResult.Failed("w1"), SaveResult.Saved("w1")), results)
    }

    @Test
    fun offlineSaveEmitsFailed() = runTest(UnconfinedTestDispatcher()) {
        val harness = RunnerHarness(backgroundScope, downloadSuccess, offline = true)
        val results = collectResults(harness)

        val outcome = harness.runner.run(wallpaper, StaticWallpaperSize.FullResolution)

        assertIs<WallpaperSaveOutcome.Failed>(outcome)
        assertEquals(listOf<SaveResult>(SaveResult.Failed("w1")), results)
        assertEquals(1, harness.offlineScreens.size, "Network error screen still shown")
        assertEquals(0, harness.saver.calls)
    }

    private companion object {
        val downloadSuccess: DownloadState = DownloadState.Success(
            url = "https://example.com/w1.jpg",
            dataHandle = DataHandle.fromBytesCompat(ByteArray(1)),
        )
        val downloadError: DownloadState = DownloadState.Error(url = "https://example.com/w1.jpg", message = "offline")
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
