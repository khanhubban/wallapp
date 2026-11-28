package wallapp.search.suggest

import wallapp.content.model.Id.CategoryId
import wallapp.content.model.Id.FolderId
import wallapp.content.model.Id.RemixId
import wallapp.search.model.SearchFilterEntry
import wallapp.search.model.SearchRemixMetadata
import wallapp.search.suggest.SearchSuggestion.Kind
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class SearchSuggestionIndexTest {

    private fun photo(id: String, vararg tags: String): SearchRemixMetadata {
        val rid = RemixId(id)
        fun e(t: String) = SearchFilterEntry(rid, t, 1f)
        return SearchRemixMetadata(
            remixId = rid,
            artistNames = emptyList(),
            title = e("t"),
            collectionTitle = null,
            categories = listOf(e("photography")),
            tags = tags.map { e(it) },
            colors = emptyList(),
            searchTerms = emptyList(),
            titleSuggestions = emptyList(),
            description = null,
        )
    }

    private val metadata = listOf(
        photo("p1", "mountains", "snow"),
        photo("p2", "mountains", "lake"),
        photo("p3", "mountains"),
        photo("p4", "city-night"),
        photo("p5", "ocean"),
        photo("p6", "moon"),
    )
    private val index = SearchSuggestionIndex.build(
        metadata,
        collections = listOf(
            SearchSuggestionIndex.Group(CategoryId("col~mountain-lakes"), "Mountain Lakes", 20, RemixId("p2")),
            SearchSuggestionIndex.Group(CategoryId("col~ocean"), "Ocean", 10, RemixId("p5")),
        ),
        categories = listOf(SearchSuggestionIndex.Group(FolderId("cat~nature"), "Nature", 300, RemixId("p1"))),
    )

    private fun labels(q: String) = index.suggest(q).map { it.label }

    @Test
    fun prefixMatchesComeFirstWordsByPhotoCountThenCollections() {
        assertEquals(listOf("mountains", "moon", "Mountain Lakes"), labels("mo"))
        assertEquals("mountains", labels("mou").first())
        assertEquals(Kind.Collection, index.suggest("mou").first { it.label == "Mountain Lakes" }.kind)
    }

    @Test
    fun aWordInsideTheLabelMatches() {
        assertTrue("Mountain Lakes" in labels("lak"))
        assertTrue("city night" in labels("night"))
    }

    @Test
    fun hyphenatedTagsReadAsWords() {
        assertEquals(listOf("city night"), labels("city"))
    }

    @Test
    fun oneLetterTypoStillFinds() {
        assertTrue("mountains" in labels("montain"))
    }

    @Test
    fun aTermOnMostPhotosIsDropped() {
        assertEquals(emptyList(), labels("photog"))
    }

    @Test
    fun aDuplicateLabelKeepsTheCollection() {
        val ocean = index.suggest("ocean")
        assertEquals(1, ocean.size)
        assertEquals(Kind.Collection, ocean.single().kind)
    }

    @Test
    fun emptyOrNoMatchGivesNothing() {
        assertEquals(emptyList(), labels("  "))
        assertEquals(emptyList(), labels("zzzz"))
    }

    @Test
    fun wordsAreCappedSoCollectionsStillShow() {
        val many = (1..10).map { photo("w$it", "sun$it") }
        val idx = SearchSuggestionIndex.build(
            many + many.map { photo("x" + it.remixId.name) } , // keep "sunN" under half the catalog
            collections = listOf(SearchSuggestionIndex.Group(CategoryId("col~sunsets"), "Sunsets", 5, null)),
            categories = emptyList(),
        )
        val s = idx.suggest("sun")
        assertEquals(SearchSuggestionIndex.MaxWords, s.count { it.kind == Kind.Word })
        assertTrue(s.any { it.label == "Sunsets" })
    }
}
