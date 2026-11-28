package wallapp.content.state.firstrun

import wallapp.system.platform.PlatformFeature
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class FirstRunLoadingTest {

    @Test
    fun theseTestsRunOnAPlatformWithTheCarouselWelcomeLikeAndroid() {
        // Android (and desktop, where these tests run) draw the welcome over the network carousel.
        assertFalse(PlatformFeature.SerifHeadings)
    }

    @Test
    fun welcomeWaitsUntilTheUiIsReady() {
        assertTrue(isFirstRunLoading(isUiReady = false, showcaseWallpapers = null))
        assertTrue(isFirstRunLoading(isUiReady = false, showcaseWallpapers = emptyList()))
    }

    @Test
    fun aCatalogWithoutJustAddedPhotosStillShowsTheWelcome() {
        // Staging catalog 20261115-02 has no "f~justadded" folder, so the showcase sample is empty
        // forever. Waiting for it left Android on a blank white screen.
        assertFalse(isFirstRunLoading(isUiReady = true, showcaseWallpapers = emptyList()))
    }

    @Test
    fun theWelcomeDoesNotWaitForTheShowcaseToLoad() {
        assertFalse(isFirstRunLoading(isUiReady = true, showcaseWallpapers = null))
    }
}
