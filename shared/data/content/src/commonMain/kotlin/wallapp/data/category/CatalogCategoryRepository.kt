package wallapp.data.category

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import wallapp.account.data.AccountDataRepository
import wallapp.content.model.Id.FolderId
import wallapp.content.model.Wallpaper
import wallapp.data.folder.Folder
import wallapp.data.model.ModelRepository
import wallapp.data.wallpaper.WallpaperRepository

/**
 * The catalog's categories and the ones the user picked during onboarding.
 *
 * Picks are stored like followed artists: as [FolderId]s in the account's following list
 * ([AccountDataRepository.followingIds]), locally and, when signed in, in the user profile.
 * [wallapp.data.following.FollowingRepository] only reads artist ids from that list, so the two
 * never mix.
 */
class CatalogCategoryRepository(
    modelRepository: ModelRepository,
    private val wallpaperRepository: WallpaperRepository,
    private val accountDataRepository: AccountDataRepository,
) {

    /** Categories in catalog order; empty for catalogs without categories (or not loaded yet). */
    val categories: Flow<List<Folder>> = modelRepository.allFolders
        .map { CatalogCategories.from(it) }
        .distinctUntilChanged()

    /** Picked category ids, in pick order; empty when nothing is picked. */
    val pickedIds: Flow<List<FolderId>> = accountDataRepository.followingIds
        .map { ids -> ids.orEmpty().filter { CatalogCategories.isCategoryId(it) }.filterIsInstance<FolderId>() }
        .distinctUntilChanged()

    /** Picked categories that are in the loaded catalog, in pick order (empty when none). */
    val pickedCategories: Flow<List<Folder>> = combine(categories, pickedIds) { categories, pickedIds ->
        CatalogCategories.picked(categories, pickedIds)
    }.distinctUntilChanged()

    /** Photos from the picked categories for the For You feed (see [CatalogCategories.feedWallpaperIds]). */
    val pickedWallpapers: Flow<List<Wallpaper>> = combine(
        categories,
        pickedIds,
        wallpaperRepository.allWallpapers,
    ) { categories, pickedIds, allWallpapers ->
        val ids = CatalogCategories.feedWallpaperIds(categories, pickedIds)
        if (ids.isEmpty()) {
            emptyList()
        } else {
            val byId = allWallpapers.associateBy { it.id }
            ids.mapNotNull { byId[it] }
        }
    }.distinctUntilChanged()

    /** Replaces the picked categories with [ids]. */
    suspend fun setPicked(ids: Collection<FolderId>) {
        val current = accountDataRepository.followingIds.value.orEmpty()
            .filter { CatalogCategories.isCategoryId(it) }
            .toSet()
        val wanted = ids.toSet()
        (current - wanted).forEach { accountDataRepository.setIsFollowing(it, false) }
        (wanted - current).forEach { accountDataRepository.setIsFollowing(it, true) }
    }
}
