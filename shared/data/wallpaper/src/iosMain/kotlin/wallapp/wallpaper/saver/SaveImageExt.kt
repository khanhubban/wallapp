package wallapp.wallpaper.saver

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.memScoped
import platform.Foundation.NSArray
import platform.Foundation.NSData
import platform.Foundation.NSError
import platform.Foundation.NSFastEnumerationProtocol
import platform.Foundation.NSPredicate
import platform.Foundation.NSString
import platform.Foundation.arrayWithObject
import platform.Photos.PHAssetCollection
import platform.Photos.PHAssetCollectionChangeRequest
import platform.Photos.PHAssetCollectionSubtypeAny
import platform.Photos.PHAssetCollectionTypeAlbum
import platform.Photos.PHAssetCreationRequest
import platform.Photos.PHAssetResourceCreationOptions
import platform.Photos.PHAssetResourceTypePhoto
import platform.Photos.PHFetchOptions
import platform.Photos.PHObjectPlaceholder
import platform.Photos.PHPhotoLibrary
import wallapp.wallpaper.saver.WallpaperSaverManagerIos.Companion.Log

/**
 * Adds [photo] to Photos as a new asset and returns its placeholder.
 *
 * Hands Photos the encoded bytes (JPEG, see [PhotoData]) instead of a UIImage:
 * `creationRequestForAssetFromImage(UIImage)` re-encodes in the image's SOURCE format, and for the
 * WebP files our CDN serves ImageIO can't (`unsupported output file format
 * 'org.webmproject.webp'`), so the asset had no file and Photos rejected it with
 * PHPhotosErrorDomain 3302 (invalid resource).
 * Must run inside a `performChanges` block.
 */
private fun createPhotoAsset(photo: PhotoData): PHObjectPlaceholder? {
    val creationRequest = PHAssetCreationRequest.creationRequestForAsset()
    val options = PHAssetResourceCreationOptions().apply {
        uniformTypeIdentifier = photo.uniformTypeIdentifier
    }
    creationRequest.addResourceWithType(PHAssetResourceTypePhoto, photo.data, options)
    return creationRequest.placeholderForCreatedAsset
}

/** Encoded photo bytes Photos can store, plus their type (e.g. `public.jpeg`). */
internal class PhotoData(val data: NSData, val uniformTypeIdentifier: String)

/**
 * Saves the image to the system media library. Use this when using just the "Add to Photos"
 * permission.
 */
@Suppress("RedundantSuspendModifier")
@OptIn(ExperimentalForeignApi::class)
internal suspend fun addImageToLibrary(photo: PhotoData, saveImageCallback: SaveImageCallback) {
    val sharedPhotoLibrary = PHPhotoLibrary.sharedPhotoLibrary()
    Log.d("saveImageToLibrary() - start")

    // Unique identifier for the saved image as returned by the system.
    var savedLocalIdentifier: String? = null

    sharedPhotoLibrary.performChanges({
        memScoped {
            Log.d("saveImageToLibrary() - commence")
            val assetPlaceholder = createPhotoAsset(photo)

            savedLocalIdentifier = assetPlaceholder?.localIdentifier
        }
    }) { success: Boolean, error: NSError? ->
        val result = SaveImageResult.from(success, savedLocalIdentifier, error)
        saveImageCallback.invoke(result)
        Log.d("addImageToLibrary() - result: $result")
    }
}


/**
 * Saves the image to the system media library and adds it to the specified album. Use this when
 * using the "Full Photos Access" permission.
 */
@Suppress("RedundantSuspendModifier")
@OptIn(ExperimentalForeignApi::class)
internal suspend fun saveImageToAlbum(
    photo: PhotoData,
    albumName: String,
    saveImageCallback: SaveImageCallback,
) {
    val sharedPhotoLibrary = PHPhotoLibrary.sharedPhotoLibrary()
    Log.d("saveImageToAlbum($albumName) - start")

    // Unique identifier for the saved image as returned by the system.
    var savedLocalIdentifier: String? = null

    sharedPhotoLibrary.performChanges({
        memScoped {
            Log.d("saveImageToAlbum() - commence")
            val assetPlaceholder = createPhotoAsset(photo)
            var albumChangeRequest: PHAssetCollectionChangeRequest? = null

            val fetchOptions = PHFetchOptions().apply {
                predicate = NSPredicate.predicateWithFormat("title = %@", albumName as NSString)
            }
            val collection = PHAssetCollection.fetchAssetCollectionsWithType(
                PHAssetCollectionTypeAlbum,
                PHAssetCollectionSubtypeAny, fetchOptions)

            val assetCollection = collection.firstObject as? PHAssetCollection
            albumChangeRequest = assetCollection?.let {
                PHAssetCollectionChangeRequest.changeRequestForAssetCollection(it)
            } ?: PHAssetCollectionChangeRequest.creationRequestForAssetCollectionWithTitle(albumName)

            val nsArray: NSFastEnumerationProtocol = NSArray.arrayWithObject(assetPlaceholder!!) as NSFastEnumerationProtocol
            albumChangeRequest.addAssets(nsArray)

            savedLocalIdentifier = assetPlaceholder.localIdentifier
        }
    }) { success: Boolean, error: NSError? ->
        val result = SaveImageResult.from(success, savedLocalIdentifier, error)
        saveImageCallback.invoke(result)
        Log.d("addImageToLibrary() - result: $result")
    }
}