package wallapp.wallpaper.saver

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.addressOf
import kotlinx.cinterop.usePinned
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import platform.Foundation.NSData
import platform.Foundation.dataWithBytes
import platform.UIKit.UIImage
import platform.UIKit.UIImageJPEGRepresentation
import wallapp.content.model.Id
import wallapp.content.model.WallpaperRemix
import wallapp.data.DataRepository
import wallapp.log.Logger
import wallapp.permission.PhotoPermissionTypeIos
import wallapp.permission.SystemPermissionManager
import wallapp.permission.isAuthorizedOrLimited
import wallapp.permission.photoPermissionTypeIos
import wallapp.string.quote
import wallapp.system.photo.status.SystemPhotoStatus
import wallapp.system.photo.status.SystemPhotoStatusChecker
import wallapp.wallpaper.download.WallpaperDownloadState
import wallapp.wallpaper.systemphotostatus.WallpaperSystemPhotoStatusManager


class WallpaperSaverManagerIos(
    private val dataRepository: DataRepository,
    private val systemPermissionManager: SystemPermissionManager,
    private val systemPhotoStatusChecker: SystemPhotoStatusChecker,
    private val wallpaperSystemPhotoStatusManager: WallpaperSystemPhotoStatusManager,
    private val coroutineScopeMain: CoroutineScope,
    private val coroutineScopeIo: CoroutineScope,
) : WallpaperSaverManager {

    companion object {
        val Log = Logger("WallpaperSaverManagerIos")
        private const val UtiJpeg = "public.jpeg"
        private const val JpegQuality = 0.95
    }

    private val systemMediaPermissionIsAuthorizedOrLimited: Boolean
        get() = systemPermissionManager.systemMediaPermissionStatus.value.isAuthorizedOrLimited()
    private val checkExistsInGallery: Boolean
        get() = false//systemMediaPermissionIsAuthorizedOrLimited

    private val photoPermissionType: PhotoPermissionTypeIos
        get() = systemPermissionManager.photoPermissionTypeIos

    override suspend fun saveWallpaper(
        wallpaperDownloadState: WallpaperDownloadState.Success,
        wallpaperRemix: WallpaperRemix,
        photoAlbumName: String,
    ): WallpaperSaveOutcome {
        return trySaveWallpaper(wallpaperDownloadState, photoAlbumName)
    }

    private suspend fun trySaveWallpaper(
        downloadState: WallpaperDownloadState.Success,
        photoAlbumName: String,
    ): WallpaperSaveOutcome {
        val id = downloadState.id
        if (id is Id.RemixId) {
            val systemPhotoStatus = wallpaperSystemPhotoStatusManager.getSystemPhotoStatus(id)
            if (systemPhotoStatus is SystemPhotoStatus.ExistsInPhotoLibrary) {
                Log.i("trySaveWallpaper() - early exit, SystemPhotoStatus: $systemPhotoStatus, id: ${id.name.quote()}")
                return WallpaperSaveOutcome.Saved(id)
            }
        }

        return saveImageToGallery(downloadState, photoAlbumName)
    }

    private suspend fun saveImageToGallery(state: WallpaperDownloadState.Success, albumName: String): WallpaperSaveOutcome {
        val dataHandle = state.dataHandle
        val id = state.id

        if (!systemMediaPermissionIsAuthorizedOrLimited) {
            Log.e("[SystemPermission] saveImageToAlbum($albumName) - permission not granted, permissionStatus: ${systemPermissionManager.systemMediaPermissionStatus.value}")
            return WallpaperSaveOutcome.PermissionDenied(id)
        }
        val data = dataRepository.getDataBlob(dataHandle)?.byteArray
        val photo = data?.let { mapToPhotoData(data) }
            ?: return WallpaperSaveOutcome.Failed(id, "Could not decode the downloaded image")

        val saveImageResult = CompletableDeferred<SaveImageResult>()
        val callback = createImageSaverCallback(id)
        val completingCallback: SaveImageCallback = { result ->
            callback(result)
            saveImageResult.complete(result)
        }
        when (photoPermissionType) {
            PhotoPermissionTypeIos.AddToPhotos -> {
                addImageToLibrary(photo, completingCallback)
            }
            PhotoPermissionTypeIos.FullPhotosLibrary -> {
                saveImageToAlbum(photo, albumName, completingCallback)
            }
        }

        return when (val result = saveImageResult.await()) {
            is SaveImageResult.Success -> WallpaperSaveOutcome.Saved(id)
            is SaveImageResult.Error -> if (result.isPhotoAccessDenied) {
                WallpaperSaveOutcome.PermissionDenied(id)
            } else {
                WallpaperSaveOutcome.Failed(id, result.message)
            }
        }
    }

    // PHPhotosErrorAccessRestricted = 3310, PHPhotosErrorAccessUserDenied = 3311.
    private val SaveImageResult.Error.isPhotoAccessDenied: Boolean
        get() = error.domain == "PHPhotosErrorDomain" && (error.code == 3310L || error.code == 3311L)

    private fun createImageSaverCallback(id: Id): SaveImageCallback {
        return { result ->
            when (result) {
                is SaveImageResult.Success -> {
                    Log.d("Save image: id: ${id.name.quote()} - success, localIdentifier: ${result.localIdentifier}")
                    val systemPhotoId = result.systemPhotoId
                    if (systemPhotoId != null) {
                        val systemPhotoStatus = SystemPhotoStatus.ExistsInPhotoLibrary(systemPhotoId)
                        Log.d("SystemPhotoStatus: $systemPhotoStatus, id: ${id.name.quote()}")
                        wallpaperSystemPhotoStatusManager
                            .setSystemPhotoStatus(
                                id = id,
                                status = systemPhotoStatus,
                            )
                        if (checkExistsInGallery) {
                            coroutineScopeIo.launch {
                                systemPhotoStatusChecker
                                    .getSystemPhotoStatusSuspend(systemPhotoId = systemPhotoId)
                            }
                        }
                    }
                }

                is SaveImageResult.Error -> {
                    Log.e("Save image: id: ${id.name.quote()} - error: ${result.error.localizedDescription}")
                }
            }
        }
    }

    /**
     * Bytes Photos can store. JPEG downloads go in untouched; anything else (our CDN serves WebP,
     * which Photos can't write) is decoded and re-encoded as JPEG. Null if the bytes don't decode.
     */
    @OptIn(ExperimentalForeignApi::class)
    private fun mapToPhotoData(data: ByteArray): PhotoData? {
        if (data.isEmpty()) return null
        val nsData = data.usePinned { pinned ->
            NSData.dataWithBytes(pinned.addressOf(0), data.size.toULong())
        }
        if (data.isJpeg()) return PhotoData(nsData, UtiJpeg)
        val image = UIImage.imageWithData(nsData) ?: return null
        val jpeg = UIImageJPEGRepresentation(image, JpegQuality) ?: return null
        return PhotoData(jpeg, UtiJpeg)
    }

    private fun ByteArray.isJpeg(): Boolean =
        size > 3 && this[0] == 0xFF.toByte() && this[1] == 0xD8.toByte() && this[2] == 0xFF.toByte()
}
