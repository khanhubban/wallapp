package wallapp.data.category

import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.FolderId
import wallapp.content.model.WallpaperId
import wallapp.content.network.map.NetworkContentMapper
import wallapp.content.network.model.NetworkContent
import wallapp.content.state.home.HomeOnboardingCategories
import wallapp.content.state.home.HomeOnboardingMode
import wallapp.data.folder.Folder
import wallapp.media.model.MediaHolder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** "Pick what you love" onboarding: categories from the catalog, picks -> For You, old-catalog fallback. */
class CatalogCategoriesTest {

    private fun folder(id: String, vararg wallpaperIds: String) = Folder(
        id = FolderId(id),
        profileImageMediaHolder = MediaHolder.Preset,
        featureBannerImageMediaHolder = MediaHolder.Preset,
        wallpaperIds = wallpaperIds.map { WallpaperId(it) },
        collectionIds = emptyList(),
        title = id.removePrefix("cat~"),
        titleTwoLines = id,
    )

    private fun ids(vararg names: String) = names.map { WallpaperId(it) }

    private val nature = folder("cat~nature", "forest_1", "forest_2", "lake_1", "lake_2")
    private val space = folder("cat~space", "space_1")
    private val city = folder("cat~city", "city_1", "city_2")
    private val legacyAllPhotos = folder("f~fresh-walls", "forest_1", "space_1", "city_1")

    // Shape the publisher writes for catalog v2 (task-publisher-v2-report.md, "Category format for
    // the app"): one folder per category with a `cat~` id, plus the legacy all-photos folder.
    private val v2CatalogJson = """
        {"wallpapers":[],"categories":[],"artists":[],"folders":[
          {"id":"cat~nature","title":"Nature","remixIds":["forest_abc","lake_def"],
           "collectionIds":["col~quiet-forests","col~still-lakes"],
           "profileImage":{"id":1234},"featureBannerImage":{"id":5678}},
          {"id":"cat~space","title":"Space","remixIds":["space_1"],"collectionIds":["col~from-orbit"],
           "profileImage":{"id":11},"featureBannerImage":{"id":12}},
          {"id":"f~fresh-walls","title":"Fresh Walls","remixIds":["forest_abc","lake_def","space_1"],
           "profileImage":{"id":1},"featureBannerImage":{"id":2}}
        ]}
    """.trimIndent()

    private val oldCatalogJson = """
        {"wallpapers":[],"categories":[],"artists":[],"folders":[
          {"id":"f~fresh-walls","title":"Fresh Walls","remixIds":["a","b"],
           "profileImage":{"id":1},"featureBannerImage":{"id":2}}
        ]}
    """.trimIndent()

    private fun foldersOf(json: String): List<Folder> =
        NetworkContentMapper().mapAllFolders(NetworkContent.fromExportString(json))

    @Test
    fun v2Catalog_categoriesAreTheCatFoldersInCatalogOrder() {
        val categories = CatalogCategories.from(foldersOf(v2CatalogJson))
        assertEquals(listOf("cat~nature", "cat~space"), categories.map { it.id.name })
        assertEquals(listOf("Nature", "Space"), categories.map { it.title })
        assertEquals(ids("forest_abc", "lake_def"), categories.first().wallpaperIds)
    }

    @Test
    fun oldCatalog_hasNoCategories_soOnboardingKeepsTheArtistPicker() {
        val categories = CatalogCategories.from(foldersOf(oldCatalogJson))
        assertTrue(categories.isEmpty())
        assertEquals(
            HomeOnboardingMode.Artists,
            HomeOnboardingCategories.mode(categoryOnboardingSupported = true, categories, artistsLoaded = true),
        )
        // Not loaded yet: neither picker.
        assertEquals(
            HomeOnboardingMode.Loading,
            HomeOnboardingCategories.mode(categoryOnboardingSupported = true, categories, artistsLoaded = false),
        )
    }

    @Test
    fun mode_categoriesOnlyWhereThePlatformDrawsThem() {
        val categories = listOf(nature, space)
        assertEquals(
            HomeOnboardingMode.Categories,
            HomeOnboardingCategories.mode(categoryOnboardingSupported = true, categories, artistsLoaded = false),
        )
        // Android: artist picker even with a v2 catalog.
        assertEquals(
            HomeOnboardingMode.Artists,
            HomeOnboardingCategories.mode(categoryOnboardingSupported = false, categories, artistsLoaded = true),
        )
    }

    @Test
    fun emptyCategoryFoldersAreSkipped() {
        val empty = folder("cat~empty")
        assertEquals(listOf(nature), CatalogCategories.from(listOf(nature, empty, legacyAllPhotos)))
    }

    @Test
    fun pickTwo_thenContinue() {
        val categories = listOf(nature, space, city)
        var selection = HomeOnboardingCategories.currentSelection(null, savedPicks = emptyList())
        assertFalse(HomeOnboardingCategories.canContinue(categories, selection))

        selection = HomeOnboardingCategories.toggle(selection, nature.id)
        assertFalse(HomeOnboardingCategories.canContinue(categories, selection))

        selection = HomeOnboardingCategories.toggle(selection, city.id)
        assertTrue(HomeOnboardingCategories.canContinue(categories, selection))

        // Un-picking drops back below the minimum.
        selection = HomeOnboardingCategories.toggle(selection, city.id)
        assertFalse(HomeOnboardingCategories.canContinue(categories, selection))
    }

    @Test
    fun picksOfCategoriesNoLongerInTheCatalogDoNotCount() {
        val selection = setOf(nature.id, FolderId("cat~gone"))
        assertFalse(HomeOnboardingCategories.canContinue(listOf(nature, space), selection))
    }

    @Test
    fun aOneCategoryCatalogNeedsOnlyOnePick() {
        assertEquals(1, CatalogCategories.requiredPicks(1))
        assertEquals(2, CatalogCategories.requiredPicks(8))
        assertTrue(HomeOnboardingCategories.canContinue(listOf(nature), setOf(nature.id)))
    }

    @Test
    fun savedPicksShowUntilTheFirstTap() {
        val saved = listOf(space.id)
        assertEquals(setOf(space.id), HomeOnboardingCategories.currentSelection(null, saved))
        assertEquals(emptySet(), HomeOnboardingCategories.currentSelection(emptySet(), saved))
    }

    @Test
    fun feed_takesPhotosOnlyFromPickedCategories_inTurn() {
        val feed = CatalogCategories.feedWallpaperIds(
            categories = listOf(nature, space, city),
            pickedIds = listOf(nature.id, city.id),
        )
        assertEquals(ids("forest_1", "city_1", "forest_2", "city_2", "lake_1", "lake_2"), feed)
    }

    @Test
    fun feed_dedupesAndCaps() {
        val overlap = folder("cat~forests", "forest_1", "forest_9")
        val feed = CatalogCategories.feedWallpaperIds(
            categories = listOf(nature, overlap),
            pickedIds = listOf(nature.id, overlap.id),
            limit = 3,
        )
        assertEquals(ids("forest_1", "forest_2", "forest_9"), feed)
    }

    @Test
    fun feed_isEmptyWithoutPicks_orForUnknownPicks() {
        assertTrue(CatalogCategories.feedWallpaperIds(listOf(nature), emptyList()).isEmpty())
        assertTrue(CatalogCategories.feedWallpaperIds(listOf(nature), listOf(FolderId("cat~gone"))).isEmpty())
    }

    @Test
    fun onlyCatFoldersCountAsPicks_artistFollowsAreSeparate() {
        assertTrue(CatalogCategories.isCategoryId(FolderId("cat~nature")))
        assertFalse(CatalogCategories.isCategoryId(FolderId("f~fresh-walls")))
        assertFalse(CatalogCategories.isCategoryId(ArtistId("cat~nature")))
    }

    // --- For You kicker (picked categories) ---

    @Test
    fun forYouKicker_noPicks_isNull_soForYouKeepsItsOldKicker() {
        assertEquals(null, CatalogCategories.forYouKicker(emptyList()))
        assertEquals(null, CatalogCategories.forYouKicker(listOf(" ", "")))
    }

    @Test
    fun forYouKicker_namesUpToTwoPicks_thenCountsTheRest() {
        assertEquals("Your picks · Nature", CatalogCategories.forYouKicker(listOf("Nature")))
        assertEquals("Your picks · Nature, Water", CatalogCategories.forYouKicker(listOf("Nature", "Water")))
        assertEquals("Your picks · Nature, Water +1", CatalogCategories.forYouKicker(listOf("Nature", "Water", "Space")))
        assertEquals("Your picks · Nature, Water +3", CatalogCategories.forYouKicker(listOf("Nature", "Water", "Space", "City", "Neon")))
    }

    @Test
    fun picked_keepsPickOrder_skipsPicksMissingFromTheCatalog() {
        val picked = CatalogCategories.picked(
            categories = listOf(nature, space, city),
            pickedIds = listOf(FolderId("cat~city"), FolderId("cat~gone"), FolderId("cat~nature"), FolderId("cat~city")),
        )
        assertEquals(listOf(city, nature), picked)
        assertEquals("Your picks · city, nature", CatalogCategories.forYouKicker(picked.map { it.title }))
    }
}
