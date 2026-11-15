package wallapp.content.state.home

import wallapp.content.model.Id.FolderId
import wallapp.data.category.CatalogCategories
import wallapp.data.folder.Folder

/** Which onboarding step the Home tab shows before the For You feed. */
enum class HomeOnboardingMode {
    /** Catalog not loaded yet. */
    Loading,
    /** "Pick what you love" category grid (catalog v2). */
    Categories,
    /** "Let's get started" artist picker (catalogs without categories, or no category UI). */
    Artists,
}

object HomeOnboardingCategories {

    /**
     * Categories win when the platform draws the grid and the catalog has any; otherwise the
     * artist picker, as before catalog v2. [artistsLoaded] tells "no categories in this catalog"
     * apart from "catalog not loaded yet".
     */
    fun mode(
        categoryOnboardingSupported: Boolean,
        categories: List<Folder>,
        artistsLoaded: Boolean,
    ): HomeOnboardingMode = when {
        categoryOnboardingSupported && categories.isNotEmpty() -> HomeOnboardingMode.Categories
        artistsLoaded -> HomeOnboardingMode.Artists
        else -> HomeOnboardingMode.Loading
    }

    /** The selection shown: the user's taps this session, else what was saved before. */
    fun currentSelection(sessionSelection: Set<FolderId>?, savedPicks: List<FolderId>): Set<FolderId> =
        sessionSelection ?: savedPicks.toSet()

    fun toggle(selection: Set<FolderId>, id: FolderId): Set<FolderId> =
        if (id in selection) selection - id else selection + id

    /** True once enough of the catalog's categories are picked to continue. */
    fun canContinue(categories: List<Folder>, selection: Set<FolderId>): Boolean {
        val picked = categories.count { it.id in selection }
        return categories.isNotEmpty() && picked >= CatalogCategories.requiredPicks(categories.size)
    }
}
