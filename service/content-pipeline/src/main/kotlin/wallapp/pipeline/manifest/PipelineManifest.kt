package wallapp.pipeline.manifest

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class PipelineManifest(
    val version: String,
    val baseUrl: String,
    val artist: ManifestArtist,
    val folder: ManifestFolder,
    val wallpapers: List<ManifestWallpaper>,
    /** Further credited sources (e.g. "NASA"); `artist` stays the main one and is listed first. */
    val artists: List<ManifestArtist> = emptyList(),
) {
    /** Every artist, main first. Ids must be unique. */
    val allArtists: List<ManifestArtist> get() = listOf(artist) + artists

    /** The artist a wallpaper is credited to: its own `artistId`, else the main artist. */
    fun artistOf(w: ManifestWallpaper): ManifestArtist {
        val id = w.artistId ?: artist.id
        return allArtists.firstOrNull { it.id == id } ?: error("wallpaper ${w.id} names unknown artist '$id'")
    }

    /** Fails on duplicate artist ids, unknown artist references, and artists with no wallpapers. */
    fun checkArtists() {
        val ids = allArtists.map { it.id }
        check(ids.size == ids.toSet().size) { "duplicate artist ids: ${ids.groupBy { it }.filter { it.value.size > 1 }.keys}" }
        val used = wallpapers.map { artistOf(it).id }.toSet()
        val empty = ids.filter { it !in used }
        check(empty.isEmpty()) { "artists with no wallpapers: $empty" }
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String): PipelineManifest = json.decodeFromString(text)
    }
}

@Serializable
data class ManifestArtist(
    val id: String,
    val label: String,
    val profileImagePath: String,
    /** Label of this artist's free collection row in Explore; null means singles only. */
    val collectionLabel: String? = "Featured",
)

@Serializable
data class ManifestFolder(
    val id: String, val title: String,
    val profileImagePath: String, val featureBannerImagePath: String,
)

@Serializable
data class ManifestWallpaper(
    val id: String,
    val label: String,
    val isDark: Boolean,
    val width: Int,
    val height: Int,
    val downloadRenditionPath: String,
    val previewRenditionPath: String,
    val styles: List<String> = emptyList(),
    val tags: List<String> = emptyList(),
    val colors: List<String> = emptyList(),
    /** Which artist this is credited to; null means the manifest's main `artist`. */
    val artistId: String? = null,
)
