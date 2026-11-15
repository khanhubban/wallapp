package wallapp.data.showcase

import wallapp.content.model.Id
import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.CategoryId
import wallapp.content.model.Id.RemixId
import wallapp.content.model.Wallpaper
import wallapp.content.model.WallpaperCategory
import wallapp.content.model.WallpaperCategoryType
import wallapp.data.artist.Artist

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
     * The configured Collection, else the first Collection in catalog order. Null only when the
     * catalog has no Collection at all.
     */
    fun collectionOfTheWeek(
        id: CategoryId,
        categories: List<WallpaperCategory>,
    ): WallpaperCategory? {
        val collections = categories.filter { it.categoryType == WallpaperCategoryType.Collection }
        val configured = collections.find { it.id == id }
        if (configured != null) return configured
        val fallback = collections.firstOrNull()
        if (fallback != null) reportMissing("collection of the week", id)
        return fallback
    }

    /**
     * The configured wallpaper, else the cover of [fallbackCollection], else the first wallpaper
     * in the catalog. Null only when the catalog has no wallpaper at all.
     */
    fun wallpaperOfTheWeek(
        id: RemixId,
        wallpapers: List<Wallpaper>,
        fallbackCollection: WallpaperCategory?,
    ): Wallpaper? {
        val configured = wallpapers.find { it.id == id }
        if (configured != null) return configured
        val fallback = fallbackCollection?.previewRemix ?: wallpapers.firstOrNull()
        if (fallback != null) reportMissing("wallpaper of the week", id)
        return fallback
    }

    /**
     * The configured artist, else the artist with the most wallpapers (ties go to catalog order).
     * Null only when there are no artists.
     */
    fun featuredArtist(
        id: ArtistId,
        artists: List<Artist>,
        wallpapers: List<Wallpaper>,
    ): Artist? {
        val configured = artists.find { it.id == id }
        if (configured != null) return configured
        val counts = wallpapers.groupingBy { it.artistId }.eachCount()
        val fallback = artists.maxByOrNull { counts[it.id] ?: 0 }
        if (fallback != null) reportMissing("featured artist", id)
        return fallback
    }
}
