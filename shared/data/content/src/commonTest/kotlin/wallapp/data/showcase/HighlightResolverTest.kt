package wallapp.data.showcase

import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.CategoryId
import wallapp.content.model.Id.RemixId
import wallapp.content.model.WallpaperCategory
import wallapp.content.model.WallpaperCategoryType
import wallapp.content.model.WallpaperRemixMock
import wallapp.media.model.MediaHolder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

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

    private fun categoryWith(name: String, cover: String, members: List<String>) =
        category(name, cover = cover).copy(remixIds = members.map { RemixId(it) })

    @Test
    fun wallpaperMissingNeverRepeatsTheCollectionOfTheWeek() {
        val collection = categoryWith("c", cover = "w1", members = listOf("w1", "w2"))
        val wallpapers = listOf(wp("w1"), wp("w2"), wp("w3"), wp("w4"), wp("w5"))
        for (week in 0L..20L) {
            val result = resolver.wallpaperOfTheWeek(RemixId("gone"), wallpapers, collection, week)!!
            assertTrue(result.id !in setOf(RemixId("w1"), RemixId("w2")), "week $week picked ${result.id}")
        }
        assertEquals(listOf("wallpaper of the week:gone"), warnings)
    }

    @Test
    fun wallpaperConfiguredAsTheCollectionCoverIsReplaced() {
        val collection = categoryWith("c", cover = "w1", members = listOf("w1"))
        val wallpapers = listOf(wp("w1"), wp("w2"))
        assertEquals(RemixId("w2"), resolver.wallpaperOfTheWeek(RemixId("w1"), wallpapers, collection)!!.id)
        assertEquals(emptyList(), warnings)
    }

    @Test
    fun wallpaperFallbackChangesFromWeekToWeek() {
        val wallpapers = (1..50).map { wp("w$it") }
        val picks = (0L..9L).map { resolver.wallpaperOfTheWeek(RemixId("gone"), wallpapers, null, it)!!.id }
        assertEquals(10, picks.toSet().size)
    }

    @Test
    fun wallpaperOnlyCoverLeftStillReturnsAPhoto() {
        val collection = categoryWith("c", cover = "w1", members = listOf("w1"))
        assertEquals(RemixId("w1"), resolver.wallpaperOfTheWeek(RemixId("gone"), listOf(wp("w1")), collection)!!.id)
    }

    @Test
    fun collectionMissingRotatesByWeek() {
        val third = category("third")
        val cats = listOf(singles, first, second, third)
        assertEquals(listOf(first, second, third, first), (0L..3L).map { resolver.collectionOfTheWeek(CategoryId("gone"), cats, it) })
    }

    @Test
    fun weekNumberRollsOverOnMondayUtc() {
        val sunday = 1_763_942_399_000L // Sun 2025-11-23 23:59:59 UTC
        val monday = 1_763_942_400_000L // Mon 2025-11-24 00:00:00 UTC
        assertEquals(HighlightResolver.weekNumber(sunday) + 1, HighlightResolver.weekNumber(monday))
        assertEquals(HighlightResolver.weekNumber(monday), HighlightResolver.weekNumber(monday + 6 * 86_400_000L))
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
}
