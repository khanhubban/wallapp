package wallapp.data.category

import wallapp.content.model.Id
import wallapp.content.model.Id.FolderId
import wallapp.content.model.WallpaperId
import wallapp.data.folder.Folder

/**
 * Catalog v2 categories ("Nature", "Space", ...), the groups the "Pick what you love" onboarding
 * step offers and the For You feed is built from.
 *
 * The publisher ships each category as a folder whose id starts with [IdPrefix] (`cat~nature`),
 * holding every photo of the category's collections in [Folder.wallpaperIds] and the category's
 * cover photo as its profile image. Older catalogs have no such folders.
 */
object CatalogCategories {

    const val IdPrefix = "cat~"

    /** Onboarding asks for at least this many categories (or all of them, if the catalog has fewer). */
    const val MinPicks = 2

    /** For You's kicker names at most this many picked categories, then "+N". */
    const val KickerMaxTitles = 2

    /**
     * For You's kicker when it is built from picked categories: "Your picks · Nature, Water",
     * "Your picks · Nature, Water +1". Null when nothing is picked (For You keeps its old kicker).
     */
    fun forYouKicker(pickedTitles: List<String>): String? {
        val titles = pickedTitles.map { it.trim() }.filter { it.isNotEmpty() }
        if (titles.isEmpty()) return null
        val shown = titles.take(KickerMaxTitles).joinToString(", ")
        val more = titles.size - KickerMaxTitles
        return "Your picks · " + if (more > 0) "$shown +$more" else shown
    }

    /** Picked categories that are in the catalog, in pick order. */
    fun picked(categories: List<Folder>, pickedIds: List<FolderId>): List<Folder> {
        val byId = categories.associateBy { it.id }
        return pickedIds.distinct().mapNotNull { byId[it] }
    }

    /** Upper bound on photos For You takes from the picked categories. */
    const val FeedLimit = 400

    fun isCategoryId(id: Id): Boolean = id is FolderId && id.name.startsWith(IdPrefix)

    /** Category folders with at least one photo, in catalog order. Empty for pre-v2 catalogs. */
    fun from(folders: List<Folder>): List<Folder> =
        folders.filter { isCategoryId(it.id) && it.wallpaperIds.isNotEmpty() }

    /** Picks needed before onboarding can continue. Never more than the catalog offers. */
    fun requiredPicks(availableCategories: Int): Int = minOf(MinPicks, availableCategories)

    /**
     * The picked categories' photo ids for the For You feed: taken in turn from each picked category
     * (so a big category does not crowd out a small one), without duplicates, at most [limit].
     * Picks that are not in [categories] (e.g. removed from the catalog) are ignored.
     */
    fun feedWallpaperIds(
        categories: List<Folder>,
        pickedIds: Collection<FolderId>,
        limit: Int = FeedLimit,
    ): List<WallpaperId> {
        val picked = categories.filter { it.id in pickedIds }.map { it.wallpaperIds }
        if (picked.isEmpty() || limit <= 0) return emptyList()

        val result = LinkedHashSet<WallpaperId>()
        val longest = picked.maxOf { it.size }
        for (index in 0 until longest) {
            for (ids in picked) {
                val id = ids.getOrNull(index) ?: continue
                result += id
                if (result.size >= limit) return result.toList()
            }
        }
        return result.toList()
    }
}
