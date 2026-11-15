package wallapp.content.state.home

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import wallapp.app.AppStateManager
import wallapp.content.model.Id
import wallapp.content.model.Id.FolderId
import wallapp.content.state.feed.FeedScrollStateController
import wallapp.data.content.ContentCacheManager
import wallapp.data.content.ContentRepository
import wallapp.data.category.CatalogCategories
import wallapp.data.content.ContentResult.ArtistsContentResult
import wallapp.data.content.ContentResult.CategoriesContentResult
import wallapp.log.Logger
import wallapp.onboarding.OnboardingManager
import wallapp.pixel.globaloverlay.GlobalOverlayManager
import wallapp.pixel.screen.ScreenViewStateProvider
import wallapp.system.platform.PlatformFeature
import wallapp.theme.Theme
import wallapp.theme.ThemeManager
import wallapp.util.combine
import wallapp.view.ViewStateFactory
import wallapp.viewmodel.ViewModel

class HomeOnboardingViewModel(
    private val appStateManager: AppStateManager,
    private val contentRepository: ContentRepository,
    contentCacheManager: ContentCacheManager,
    private val viewStateFactory: ViewStateFactory,
    private val themeManager: ThemeManager,
    private val onboardingManager: OnboardingManager,
    private val globalOverlayManager: GlobalOverlayManager,
) : ViewModel(), ScreenViewStateProvider {

    companion object {
        val Log = Logger("HomeOnboardingViewModel")
    }

    private val feedScrollStateController = FeedScrollStateController(viewModelScope)

    private var followToggledAtLeastOnce = false

    /**
     * The follow target can never exceed the number of artists the catalog actually offers, or the
     * "select N artists" step dead-ends with nothing left to select.
     *
     * When no artists have loaded yet the configured target is returned unchanged: clamping to zero
     * would make the [followCount] check below trivially true and finish onboarding before the user
     * has seen it.
     */
    private fun requiredFollowCount(availableArtists: Int): Int =
        if (availableArtists > 0) {
            minOf(onboardingManager.artistFollowOnboardingCount, availableArtists)
        } else {
            onboardingManager.artistFollowOnboardingCount
        }

    /** Category taps this session; null until the first tap (then the saved picks are shown). */
    private val categorySelection = MutableStateFlow<Set<FolderId>?>(null)

    /** Set once the catalog's categories are known; the artist auto-finish below is skipped then. */
    private var showsCategories = false

    private val categoriesContentFlow = contentRepository.categoriesContent.onEach { content ->
        showsCategories = PlatformFeature.CategoryOnboarding && content.categories.isNotEmpty()
    }

    private val artistContentFlow = contentRepository.artistsContent.onEach { contentResult ->
        if (showsCategories) return@onEach
        val followCount = contentResult.artists?.filter { it.followState?.isFollowing == true }?.size ?: 0
        val requiredCount = requiredFollowCount(contentResult.artists?.size ?: 0)
        Log.d("followCount: $followCount, requiredCount: $requiredCount, homeOnboardingFinished: ${onboardingManager.homeOnboardingFinished.value}")
        if (followCount >= requiredCount && !onboardingManager.homeOnboardingFinished.value) {
            if (followToggledAtLeastOnce) {
                Log.d("Showing celebration overlay")
                globalOverlayManager.show(viewStateFactory.createCelebrationGlobalOverlay(
                    animationCompleted = {
                        Log.i("Celebration overlay animationCompleted()")
                        globalOverlayManager.hide()
                    },
                    animationProgressUpdates = {
//                        Log.v("Celebration overlay onUpdate: $it")
                        if (it > 0.5f && !onboardingManager.homeOnboardingFinished.value) {
                            Log.i("onboardingManager.setHomeOnboardingFinished(true)")
                            onboardingManager.setHomeOnboardingFinished(true)
                        }
                    }
                ))
            } else {
                Log.d("Only Setting home onboarding finished")
                onboardingManager.setHomeOnboardingFinished(true)
            }
        }
    }

    private val followToggleExtraAction = { _: Id.ArtistId ->
        if (!followToggledAtLeastOnce) {
            followToggledAtLeastOnce = true
        }
    }

    private fun toggleCategory(id: FolderId, savedPicks: List<FolderId>) {
        val current = HomeOnboardingCategories.currentSelection(categorySelection.value, savedPicks)
        categorySelection.value = HomeOnboardingCategories.toggle(current, id)
    }

    private var finishing = false

    /** Saves the picks (For You is built from them) and leaves onboarding. */
    private fun continueWithCategories(categories: CategoriesContentResult) {
        if (finishing) return
        val selection = HomeOnboardingCategories.currentSelection(categorySelection.value, categories.pickedIds)
        if (!HomeOnboardingCategories.canContinue(categories.categories, selection)) return
        finishing = true
        val catalogIds = categories.categories.map { it.id }.toSet()
        viewModelScope.launch {
            Log.i("Picked categories: ${selection.map { it.name }}")
            contentRepository.setPickedCategories(selection.filter { it in catalogIds })
            onboardingManager.setHomeOnboardingFinished(true)
        }
    }

    private fun createCategoriesViewState(categories: CategoriesContentResult): HomeOnboardingViewState {
        val selection = HomeOnboardingCategories.currentSelection(categorySelection.value, categories.pickedIds)
        return viewStateFactory.createHomeOnboardingCategoriesViewState(
            categories = categories.categories,
            pickedIds = selection,
            requiredCount = CatalogCategories.requiredPicks(categories.categories.size),
            onToggle = { id -> toggleCategory(id, categories.pickedIds) },
            onContinue = { continueWithCategories(categories) },
        )
    }

    private fun createViewState(
        isUiReady: Boolean,
        data: ArtistsContentResult?,
        categories: CategoriesContentResult? = null,
        oppositeTheme: Theme = themeManager.oppositeTheme.value,
    ): HomeOnboardingViewState {
        if (!isUiReady) return HomeOnboardingViewState.Loading
        val mode = HomeOnboardingCategories.mode(
            categoryOnboardingSupported = PlatformFeature.CategoryOnboarding,
            categories = categories?.categories.orEmpty(),
            artistsLoaded = !data?.artists.isNullOrEmpty(),
        )
        when (mode) {
            HomeOnboardingMode.Loading -> return HomeOnboardingViewState.Loading
            HomeOnboardingMode.Categories -> return createCategoriesViewState(categories!!)
            HomeOnboardingMode.Artists -> Unit
        }
        return viewStateFactory.createHomeOnboardingViewState(
            artists = data?.artists,
            artistFollowOnboardingCount = requiredFollowCount(data?.artists?.size ?: 0),
            theme = oppositeTheme,
            scrollStateWrapper = feedScrollStateController.scrollStateWrapper,
            followToggleExtraAction = followToggleExtraAction,
        )
    }

    override val viewState = combine(
        appStateManager.isUiReady,
        artistContentFlow,
        categoriesContentFlow,
        categorySelection,
        themeManager.oppositeTheme,
        feedScrollStateController.lastScrollStateUpdateFlow,
    ) { isUiReady, contentResult, categories, _, oppositeTheme, _ ->
        createViewState(isUiReady, contentResult, categories, oppositeTheme)
    }.stateIn(createViewState(isUiReady = false, null), startWhileSubscribedNetwork = true)

    init {
        contentCacheManager.prefetchExplore()
    }
}