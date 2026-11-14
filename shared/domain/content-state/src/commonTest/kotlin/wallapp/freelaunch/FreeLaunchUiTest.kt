package wallapp.freelaunch

import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import wallapp.content.state.home.HomeFilterManager
import wallapp.content.state.home.visibleHomeTabs
import wallapp.content.state.wallpaper.WallpaperHeroButtonMode
import wallapp.content.state.wallpaper.wallpaperHeroButtonMode
import wallapp.data.entitlement.FreeLaunch
import wallapp.resources.string.StringRepositoryPreset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

class FreeLaunchUiTest {

    private val strings = StringRepositoryPreset()

    @Test
    fun freeLaunchIsOn() {
        // The assertions below describe the free launch; they must be revisited when billing ships.
        assertTrue(FreeLaunch.ENABLED)
    }

    @Test
    fun homeTabsHaveNoLibrary() = runTest {
        val tabLabels = visibleHomeTabs(
            suggested = strings.suggested,
            liked = strings.liked,
            library = strings.library,
        )
        assertFalse(strings.library in tabLabels, "Home tabs: $tabLabels")
        assertEquals(listOf(strings.suggested, strings.liked), tabLabels)

        val filterLabels = HomeFilterManager(strings).allFilters.first().map { it.label }
        assertFalse(strings.library in filterLabels, "Home filters: $filterLabels")
    }

    @Test
    fun showcasePrimaryActionIsSaveNotGetCollection() {
        for (hasCollection in listOf(true, false)) {
            val mode = wallpaperHeroButtonMode(hasCollection = hasCollection, strings = strings)
            assertIs<WallpaperHeroButtonMode.GetWallpaper>(mode, "hasCollection=$hasCollection")
            assertNotEquals(strings.getCollection, mode.label)
            assertEquals(strings.save, mode.label)
        }
    }
}
