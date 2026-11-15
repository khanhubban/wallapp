package wallapp.content.state.home

import androidx.compose.runtime.Immutable
import co.touchlab.skie.configuration.annotations.SealedInterop
import wallapp.pixel.image.ImageViewState
import wallapp.pixel.feed.FeedViewState
import wallapp.pixel.screen.ScreenViewState
import wallapp.pixel.view.ViewEventHandler

@Immutable
@SealedInterop.Enabled
sealed class HomeOnboardingViewState : ScreenViewState {

    @Immutable
    data object Loading : HomeOnboardingViewState()

    /** The artist picker ("Let's get started"), for catalogs without categories. */
    @Immutable
    data class Success(
        val feedViewState: FeedViewState,
    ): HomeOnboardingViewState()

    /**
     * "Pick what you love": a grid of the catalog's categories. [canContinue] once at least
     * [requiredCount] are picked; [onContinue] saves the picks and finishes onboarding.
     */
    @Immutable
    data class Categories(
        val title: String,
        val summary: String,
        val tiles: List<CategoryTileViewState>,
        val pickedCount: Int,
        val requiredCount: Int,
        val continueLabel: String,
        val canContinue: Boolean,
        val onContinue: ViewEventHandler,
    ): HomeOnboardingViewState()
}

/** One category in the "Pick what you love" grid. */
@Immutable
data class CategoryTileViewState(
    val id: String,
    val label: String,
    val coverImage: ImageViewState?,
    val isPicked: Boolean,
    val onToggle: ViewEventHandler,
)
