package wallapp.data.showcase

import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.CategoryId
import wallapp.content.model.Id.RemixId
import wallapp.content.model.WallpaperCategory
import wallapp.content.model.WallpaperCategoryType
import wallapp.content.model.WallpaperRemixMock
import wallapp.data.artist.ArtistPreset
import wallapp.media.model.MediaHolder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class HighlightResolverTest {

    private val warnings = mutableListOf<String>()
    private val resolver = HighlightResolver { kind, id -> warnings += "$kind:$id" }

    private fun wp(name: String, artist: String = "a1") =
        WallpaperRemixMock(id = RemixId(name), artistId = ArtistId(artist))

    private fun category(
        name: String,
        type: WallpaperCategoryType = WallpaperCategoryType.Collection,
        cover: String = "$name-cover",
    ) = WallpaperCategory(
        id = CategoryId(name),
        label = name,
        artistId = ArtistId("a1"),
        featureBannerImageMediaHolder = MediaHolder.Preset,
        categoryType = type,
        previewRemix = wp(cover),
        remixIds = emptyList(),
    )

    private val singles = category("singles", WallpaperCategoryType.Singles)
    private val first = category("first")
    private val second = category("second")
    private val catalog = listOf(singles, first, second)

    @Test
    fun collectionPresentIsUnchanged() {
        assertEquals(second, resolver.collectionOfTheWeek(CategoryId("second"), catalog))
        assertEquals(emptyList(), warnings)
    }

    @Test
    fun collectionMissingFallsBackToFirstCollectionAndWarnsOnce() {
        repeat(3) {
            assertEquals(first, resolver.collectionOfTheWeek(CategoryId("stillscenes~featured"), catalog))
        }
        assertEquals(listOf("collection of the week:stillscenes~featured"), warnings)
    }

    @Test
    fun collectionIdNamingASinglesCategoryFallsBack() {
        assertEquals(first, resolver.collectionOfTheWeek(CategoryId("singles"), catalog))
    }

    @Test
    fun collectionNoneInCatalogIsNullAndDoesNotWarn() {
        assertNull(resolver.collectionOfTheWeek(CategoryId("x"), listOf(singles)))
        assertEquals(emptyList(), warnings)
    }

    @Test
    fun wallpaperPresentIsUnchanged() {
        val wallpapers = listOf(wp("w1"), wp("w2"))
        assertEquals(wallpapers[1], resolver.wallpaperOfTheWeek(RemixId("w2"), wallpapers, first))
        assertEquals(emptyList(), warnings)
    }

    @Test
    fun wallpaperMissingFallsBackToCollectionCover() {
        val result = resolver.wallpaperOfTheWeek(RemixId("stillscenes_0e59bd05"), listOf(wp("w1")), first)
        assertEquals(RemixId("first-cover"), result!!.id)
        assertEquals(listOf("wallpaper of the week:stillscenes_0e59bd05"), warnings)
    }

    @Test
    fun wallpaperMissingWithoutCollectionUsesFirstWallpaper() {
        val wallpapers = listOf(wp("w1"), wp("w2"))
        assertEquals(wallpapers[0], resolver.wallpaperOfTheWeek(RemixId("gone"), wallpapers, null))
    }

    @Test
    fun wallpaperNoneAtAllIsNull() {
        assertNull(resolver.wallpaperOfTheWeek(RemixId("gone"), emptyList(), null))
    }

    @Test
    fun artistPresentIsUnchanged() {
        val artists = listOf(ArtistPreset(id = ArtistId("a1")), ArtistPreset(id = ArtistId("a2")))
        assertEquals(artists[1], resolver.featuredArtist(ArtistId("a2"), artists, emptyList()))
        assertEquals(emptyList(), warnings)
    }

    @Test
    fun artistMissingFallsBackToArtistWithMostWallpapers() {
        val artists = listOf(ArtistPreset(id = ArtistId("a1")), ArtistPreset(id = ArtistId("a2")))
        val wallpapers = listOf(wp("w1", "a1"), wp("w2", "a2"), wp("w3", "a2"))
        assertEquals(artists[1], resolver.featuredArtist(ArtistId("stillscenes"), artists, wallpapers))
        assertEquals(listOf("featured artist:stillscenes"), warnings)
    }

    @Test
    fun artistMissingWithTieOrNoWallpapersUsesFirstArtist() {
        val artists = listOf(ArtistPreset(id = ArtistId("a1")), ArtistPreset(id = ArtistId("a2")))
        assertEquals(artists[0], resolver.featuredArtist(ArtistId("gone"), artists, emptyList()))
    }

    @Test
    fun artistNoneAtAllIsNull() {
        assertNull(resolver.featuredArtist(ArtistId("gone"), emptyList(), emptyList()))
    }
}
