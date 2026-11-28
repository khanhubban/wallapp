package wallapp.search.suggest

import wallapp.content.model.Id
import wallapp.content.model.Id.RemixId
import wallapp.search.fuzzymatcher.FuzzyMatcher
import wallapp.search.model.SearchRemixMetadata

/**
 * Suggestions shown under the search field while the user types (see
 * docs/superpowers/specs/2026-11-19-search-suggestions-design.md).
 *
 * Built once per catalog from a few hundred labels, so [suggest] is cheap enough to run on every
 * keystroke.
 */
class SearchSuggestionIndex private constructor(
    private val entries: List<SearchSuggestion>,
) {
    val size: Int get() = entries.size

    fun suggest(query: String, limit: Int = MaxSuggestions, maxWords: Int = MaxWords): List<SearchSuggestion> {
        val q = normalize(query)
        if (q.isEmpty()) return emptyList()
        val ranked = entries.mapNotNull { entry -> tier(q, entry.normalizedLabel)?.let { it to entry } }
            .sortedWith(
                compareBy<Pair<Int, SearchSuggestion>> { it.first }
                    .thenBy { it.second.kind.order }
                    .thenByDescending { it.second.photoCount }
                    .thenBy { it.second.label },
            )
            .map { it.second }
        val out = mutableListOf<SearchSuggestion>()
        var words = 0
        for (s in ranked) {
            if (out.size >= limit) break
            if (s.kind == SearchSuggestion.Kind.Word) {
                if (words >= maxWords) continue
                words++
            }
            out += s
        }
        return out
    }

    companion object {
        const val MaxSuggestions = 6
        const val MaxWords = 4

        /** A term on more than this share of photos says nothing ("photography" is on all of them). */
        private const val MaxTermShare = 0.5

        fun normalize(s: String): String =
            s.trim().lowercase().replace('-', ' ').replace('_', ' ').replace(Regex("\\s+"), " ")

        fun build(
            metadata: List<SearchRemixMetadata>,
            collections: List<Group>,
            categories: List<Group>,
        ): SearchSuggestionIndex {
            data class Acc(var count: Int, val cover: RemixId, val label: String)
            val words = LinkedHashMap<String, Acc>()
            for (m in metadata) {
                val terms = (m.tags + m.categories).map { normalize(it.term) }.filter { it.length >= 2 }.toSet()
                for (t in terms) {
                    val acc = words[t]
                    if (acc == null) words[t] = Acc(1, m.remixId, t) else acc.count++
                }
            }
            val maxCount = (metadata.size * MaxTermShare).toInt().coerceAtLeast(1)
            val byLabel = LinkedHashMap<String, SearchSuggestion>()
            // Categories first, then collections, then words: an equal label keeps the first one.
            for (g in categories) byLabel.getOrPut(normalize(g.label)) { g.toSuggestion(SearchSuggestion.Kind.Category) }
            for (g in collections) byLabel.getOrPut(normalize(g.label)) { g.toSuggestion(SearchSuggestion.Kind.Collection) }
            for ((term, acc) in words) {
                if (acc.count > maxCount) continue
                byLabel.getOrPut(term) {
                    SearchSuggestion(
                        kind = SearchSuggestion.Kind.Word,
                        label = term,
                        normalizedLabel = term,
                        photoCount = acc.count,
                        coverId = acc.cover,
                        targetId = null,
                    )
                }
            }
            return SearchSuggestionIndex(byLabel.values.toList())
        }

        private fun Group.toSuggestion(kind: SearchSuggestion.Kind) = SearchSuggestion(
            kind = kind,
            label = label,
            normalizedLabel = normalize(label),
            photoCount = photoCount,
            coverId = coverId,
            targetId = id,
        )

        /** 0 = starts with, 1 = a word starts with, 2 = contains, 3 = one-letter typo; null = no match. */
        internal fun tier(q: String, label: String): Int? {
            if (label.startsWith(q)) return 0
            val words = label.split(' ')
            if (words.any { it.startsWith(q) }) return 1
            if (q.length >= 3 && label.contains(q)) return 2
            if (q.length >= 4 && words.any { w ->
                    w.length >= q.length - 1 &&
                        // Compare against the word's start, a letter either way, so "montain" -> "mountains".
                        (-1..1).any { d ->
                            val n = q.length + d
                            n in 1..w.length && FuzzyMatcher.levenshteinDistance(q, w.substring(0, n)) <= 1
                        }
                }
            ) return 3
            return null
        }
    }

    /** A collection or category: something a suggestion can open directly. */
    data class Group(val id: Id, val label: String, val photoCount: Int, val coverId: RemixId?)
}

data class SearchSuggestion(
    val kind: Kind,
    val label: String,
    val normalizedLabel: String,
    val photoCount: Int,
    val coverId: RemixId?,
    /** Collection or category to open; null for a word (which is searched). */
    val targetId: Id?,
) {
    enum class Kind(val order: Int) { Word(0), Collection(1), Category(2) }
}
