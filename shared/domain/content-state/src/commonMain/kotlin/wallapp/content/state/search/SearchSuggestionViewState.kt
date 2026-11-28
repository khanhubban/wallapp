package wallapp.content.state.search

import wallapp.pixel.image.ImageViewState
import wallapp.pixel.view.ViewEventHandler

/** One row under the search field while typing (see 2026-11-19-search-suggestions-design.md). */
data class SearchSuggestionViewState(
    val label: String,
    /** "101 photos", "Collection" or "Category". */
    val detail: String,
    val image: ImageViewState?,
    /** Set for a word: the text to search. Null for a collection or category. */
    val searchQuery: String?,
    /** Set for a collection or category: opens it. */
    val onOpen: ViewEventHandler?,
)

/** Called by the search page on every keystroke. Cheap: a few hundred labels in memory. */
class SearchSuggester(
    private val lookup: (String) -> List<SearchSuggestionViewState>,
) {
    fun suggest(query: String): List<SearchSuggestionViewState> = lookup(query)

    companion object {
        val Empty = SearchSuggester { emptyList() }
    }
}
