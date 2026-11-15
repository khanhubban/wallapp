package wallapp.content.state.wallpaper

import wallapp.content.model.Id
import wallapp.content.model.WallpaperRemix
import wallapp.content.model.WallpaperRemixMock
import wallapp.content.model.WallpaperRemixPreviewImages
import wallapp.data.artist.ArtistPreset
import wallapp.data.collection.CollectionState
import wallapp.data.content.ContentResult.WallpaperContentResult
import wallapp.data.wallpaper.WallpaperState
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ViewerPageDataTest {

    private fun remix(i: Int): WallpaperRemix = WallpaperRemixMock(
        id = Id.RemixId(name = "wallpaper$i"),
        label = "$i",
        artistId = Id.ArtistId(name = "artist$i"),
        previewImages = WallpaperRemixPreviewImages.Preset,
    )

    private fun collection(name: String, vararg wallpapers: WallpaperRemix) = CollectionState(
        id = Id.CollectionId(name = name),
        secondaryId = "",
        wallpapers = wallpapers.toList(),
        artist = ArtistPreset(),
        artistFollowState = null,
        label = name,
        connectionState = null,
        showAdFreeCollectionLockedInfo = false,
        purchasable = null,
    )

    private fun content(wallpaper: WallpaperRemix, collection: CollectionState?) = WallpaperContentResult.Empty.copy(
        wallpaperState = WallpaperState(wallpaper = wallpaper, entitlementState = null),
        artist = ArtistPreset(),
        collectionState = collection,
    )

    private val featured = collection("featured", remix(0), remix(1), remix(2))

    @Test fun initialNotLoaded_isNull() {
        assertNull(viewerPageData(emptyMap(), remix(1).id, selectedIndex = 1))
    }

    @Test fun loadedPage_keepsTheOpeningCollection() {
        // wallpaper2's own content carries a different collection (its artist's).
        val other = collection("other", remix(2), remix(7))
        val data = mapOf(
            remix(1).id to content(remix(1), featured),
            remix(2).id to content(remix(2), other),
        )

        val (id, page) = viewerPageData(data, remix(1).id, selectedIndex = 2)!!

        assertEquals(remix(2).id, id)
        assertEquals(remix(2), page.wallpaper)
        assertEquals(featured, page.collectionState)
    }

    @Test fun unloadedPage_showsThatPhotoInsteadOfLoading() {
        val data = mapOf(remix(1).id to content(remix(1), featured))

        val (id, page) = viewerPageData(data, remix(1).id, selectedIndex = 0)!!

        assertEquals(remix(0).id, id)
        assertEquals(remix(0), page.wallpaper)
        assertEquals(featured, page.collectionState)
        assertNull(page.artist)
    }

    @Test fun beforeAnySwipe_pageIsTheOpenedPhoto_notTheFirst() {
        // The first view state must already point at the tapped photo: the iOS pager only
        // scrolls to the index of the first one it receives.
        val data = mapOf(remix(2).id to content(remix(2), featured))

        val index = viewerPageIndex(data, remix(2).id, selectedIndex = -1)
        val (id, page) = viewerPageData(data, remix(2).id, index)!!

        assertEquals(2, index)
        assertEquals(remix(2).id, id)
        assertEquals(remix(2), page.wallpaper)
    }

    @Test fun afterASwipe_pageIsTheSwipedTo() {
        val data = mapOf(remix(2).id to content(remix(2), featured))

        assertEquals(0, viewerPageIndex(data, remix(2).id, selectedIndex = 0))
    }

    @Test fun pageIndex_singleOrNotLoaded_staysUnset() {
        assertEquals(-1, viewerPageIndex(mapOf(remix(5).id to content(remix(5), null)), remix(5).id, -1))
        assertEquals(-1, viewerPageIndex(emptyMap(), remix(5).id, -1))
    }

    @Test fun single_withoutCollection_isTheOpenedPhoto() {
        val data = mapOf(remix(5).id to content(remix(5), null))

        val (id, page) = viewerPageData(data, remix(5).id, selectedIndex = -1)!!

        assertEquals(remix(5).id, id)
        assertEquals(remix(5), page.wallpaper)
    }
}
