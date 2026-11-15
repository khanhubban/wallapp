package wallapp.data.artist

/**
 * Artists whose name is never shown to the user (owner request, 2026-11-15).
 *
 * The catalog credits every Unsplash photo to one artist named "Unsplash". That is a source, not
 * a photographer, so the app shows no credit line for those photos and never prints the name
 * (viewer, info sheet, artist header, search, share text). The catalog itself is unchanged.
 * NASA photos keep their credit ("NASA", "Chris Williams / NASA").
 *
 * This is the single rule; every place that shows an artist name goes through [creditName].
 */
object HiddenCredit {

    /** Catalog artist ids (and, case-insensitively, names) that are never shown. */
    private val hiddenArtistIds: Set<String> = setOf("unsplash")

    fun isHiddenArtistId(artistId: String): Boolean = artistId.lowercase() in hiddenArtistIds

    /** For data that only carries the name (e.g. search metadata): the hidden artist's label. */
    fun isHiddenName(name: String): Boolean = name.trim().lowercase() in hiddenArtistIds
}

/** True when this artist's name must not be shown. */
val Artist.hidesCredit: Boolean
    get() = HiddenCredit.isHiddenArtistId(id.name)

/** The name to show for this artist, or null when no credit should be shown. */
val Artist.creditName: String?
    get() = if (hidesCredit) null else name
