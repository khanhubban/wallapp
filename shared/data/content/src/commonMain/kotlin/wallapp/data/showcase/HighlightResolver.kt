package wallapp.data.showcase

import wallapp.content.model.Id
import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.CategoryId
import wallapp.content.model.Id.RemixId
import wallapp.content.model.Wallpaper
import wallapp.content.model.WallpaperCategory
import wallapp.content.model.WallpaperCategoryType

/**
 * Picks the content for the Explore carousel highlights.
 *
 * The ids come from Remote Config, which is shared by every catalog version (staging and
 * production). A catalog that does not contain a configured id must not stall the carousel, so each
 * resolver falls back to a deterministic pick from the loaded catalog instead of returning null.
 * [onMissing] is told once per missing id (repeat calls for the same kind and id are ignored).
 */
class HighlightResolver(
    private val onMissing: (kind: String, id: String) -> Unit,
) {
    private val reported = mutableSetOf<String>()

    private fun reportMissing(kind: String, id: Id) {
        if (reported.add("$kind:${id.name}")) onMissing(kind, id.name)
    }

    /**
     * The configured Collection, else a Collection picked by [week] (catalog order, so week 0 is
     * the first Collection). Null only when the catalog has no Collection at all.
     */
    fun collectionOfTheWeek(
        id: CategoryId,
        categories: List<WallpaperCategory>,
        week: Long = 0,
    ): WallpaperCategory? {
        val collections = categories.filter { it.categoryType == WallpaperCategoryType.Collection }
        val configured = collections.find { it.id == id }
        if (configured != null) return configured
        val fallback = collections.pickForWeek(week)
        if (fallback != null) reportMissing("collection of the week", id)
        return fallback
    }

    /**
     * The configured wallpaper, unless it is the cover of [collectionOfTheWeek] (the two highlights
     * must never show the same photo). Otherwise a wallpaper picked by [week] from outside
     * [collectionOfTheWeek], so it changes every week without anyone editing Remote Config. Null
     * only when the catalog has no wallpaper at all.
     */
    fun wallpaperOfTheWeek(
        id: RemixId,
        wallpapers: List<Wallpaper>,
        collectionOfTheWeek: WallpaperCategory?,
        week: Long = 0,
    ): Wallpaper? {
        val coverId = collectionOfTheWeek?.previewRemix?.id
        val configured = wallpapers.find { it.id == id }
        if (configured != null && configured.id != coverId) return configured
        val inCollection = collectionOfTheWeek?.remixIds?.toSet().orEmpty()
        val notCover = wallpapers.filter { it.id != coverId }
        val outside = notCover.filter { it.id !in inCollection }
        val fallback = (outside.ifEmpty { notCover }.ifEmpty { wallpapers }).pickForWeek(week, spread = true)
        if (fallback != null && configured == null) reportMissing("wallpaper of the week", id)
        return fallback
    }

    companion object {
        private const val WEEK_MILLIS = 7L * 24 * 60 * 60 * 1000

        /** Weeks since the Unix epoch, rolling over on Monday 00:00 UTC (the epoch was a Thursday). */
        fun weekNumber(epochMillis: Long): Long = (epochMillis + 3 * 24 * 60 * 60 * 1000L).floorDiv(WEEK_MILLIS)
    }
}

/**
 * The item for [week]. [spread] jumps through the list instead of stepping to the neighbour, so
 * consecutive weeks don't show photos that sit next to each other in the catalog (often a burst).
 */
private fun <T> List<T>.pickForWeek(week: Long, spread: Boolean = false): T? {
    if (isEmpty()) return null
    val step = if (spread) 7919L else 1L // prime, so every item is reached unless the list size is a multiple of it
    return this[(week * step).mod(size.toLong()).toInt()]
}
