package wallapp.data.content

import wallapp.content.model.Id.ArtistId
import wallapp.content.model.Id.RemixId
import wallapp.content.model.WallpaperRemixMock
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class PagerSourceTest {

    private fun remix(name: String) = WallpaperRemixMock(id = RemixId(name), artistId = ArtistId("a"))

    @Test fun keepsTheOrderOfTheSourceList_notTheOrderFound() {
        val a = remix("a"); val b = remix("b"); val c = remix("c")
        val ordered = orderedPagerSource(listOf(b.id, c.id, a.id), found = listOf(a, b, c), anchor = c.id)
        assertEquals(listOf(b, c, a), ordered)
    }

    @Test fun skipsPhotosThatAreNotFound_andRepeats() {
        val a = remix("a"); val b = remix("b")
        val ordered = orderedPagerSource(listOf(a.id, RemixId("gone"), a.id, b.id), found = listOf(b, a), anchor = b.id)
        assertEquals(listOf(a, b), ordered)
    }

    @Test fun nullWhenTheTappedPhotoIsNotInTheList() {
        val a = remix("a"); val b = remix("b")
        assertNull(orderedPagerSource(listOf(a.id), found = listOf(a, b), anchor = b.id))
    }
}
