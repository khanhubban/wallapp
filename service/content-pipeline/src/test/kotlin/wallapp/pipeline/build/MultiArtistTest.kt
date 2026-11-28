package wallapp.pipeline.build

import wallapp.image.sized.MediaEntityKind
import wallapp.pipeline.manifest.*
import wallapp.pipeline.validate.CatalogValidator
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * A catalog with more than one credited source: StillScenes' own images plus NASA photos, where
 * a photo with a named photographer is credited "Name / NASA". Each credit is its own artist, so
 * the app's existing artist line under a wallpaper shows the credit with no UI change.
 */
class MultiArtistTest {
    private fun wp(id: String, artistId: String? = null) = ManifestWallpaper(
        id, "Label $id", true, 1440, 3120, "media/$id/download.webp", "media/$id/preview.webp",
        tags = listOf("t-$id"), artistId = artistId,
    )

    private fun manifest() = PipelineManifest(
        "20261104-01", "https://media-staging.stillscenes.app",
        ManifestArtist("stillscenes", "StillScenes", "media/artist/stillscenes/profile.webp"),
        ManifestFolder("f~justadded", "Just Added", "media/folder/justadded/profile.webp", "media/folder/justadded/banner.webp"),
        listOf(wp("stillscenes_aaaa0001"), wp("nasa_iss043e155854", "nasa"), wp("nasa_iss072e757530", "nasa-don-pettit")),
        artists = listOf(
            ManifestArtist("nasa", "NASA", "media/artist/nasa/profile.webp", collectionLabel = "From Orbit"),
            ManifestArtist("nasa-don-pettit", "Don Pettit / NASA", "media/artist/nasa-don-pettit/profile.webp", collectionLabel = null),
        ),
    )

    private fun bundle(m: PipelineManifest = manifest()) = WireBundle(
        content = CatalogBuilder.build(m), search = SearchBuilder.build(m), media = MediaMapBuilder.build(m),
        baseUrl = m.baseUrl, imgixHostPrefix = "https://imgix.invalid/",
    )

    @Test fun eachWallpaperCarriesItsOwnArtistAndSinglesCategory() {
        val c = CatalogBuilder.build(manifest())
        val byId = c.wallpapers.associateBy { it.id }
        assertEquals("stillscenes", byId.getValue("stillscenes_aaaa0001").artistId)
        assertEquals("nasa", byId.getValue("nasa_iss043e155854").artistId)
        assertEquals("nasa~singles", byId.getValue("nasa_iss043e155854").categoryId)
        assertEquals("nasa-don-pettit~singles", byId.getValue("nasa_iss072e757530").categoryId)
    }

    @Test fun categoriesListOnlyTheirOwnArtistsWallpapers() {
        val c = CatalogBuilder.build(manifest())
        val cat = c.categories.associateBy { it.id }
        assertEquals(listOf("nasa_iss043e155854"), cat.getValue("nasa~singles").remixIds)
        assertEquals(listOf("stillscenes_aaaa0001"), cat.getValue("stillscenes~singles").remixIds)
        assertEquals("nasa", cat.getValue("nasa~featured").artistId)
        assertEquals("From Orbit", cat.getValue("nasa~featured").label)
        assertNull(cat.getValue("nasa~featured").purchasableProductIds)   // free, never locked
    }

    @Test fun anArtistWithoutACollectionLabelGetsSinglesOnly() {
        val c = CatalogBuilder.build(manifest())
        val pettit = c.artists.single { it.id == "nasa-don-pettit" }
        assertEquals(listOf("nasa-don-pettit~singles"), pettit.categoryIds)
        assertTrue(c.categories.none { it.id == "nasa-don-pettit~featured" })
        assertEquals("Don Pettit / NASA", pettit.label)
    }

    @Test fun mainArtistComesFirstAndKeepsItsFeaturedCollection() {
        val c = CatalogBuilder.build(manifest())
        assertEquals(listOf("stillscenes", "nasa", "nasa-don-pettit"), c.artists.map { it.id })
        assertEquals(listOf("stillscenes~singles", "stillscenes~featured"), c.artists[0].categoryIds)
    }

    @Test fun folderStillListsEveryWallpaper() {
        val c = CatalogBuilder.build(manifest())
        assertEquals(c.wallpapers.map { it.id }, c.folders.single().remixIds)
    }

    @Test fun searchCreditsTheRightNameAndIndexesEveryArtist() {
        val s = SearchBuilder.build(manifest())
        val names = s.remixMetadata.associate { it.remixId to it.artistNames }
        assertEquals(listOf("NASA"), names["nasa_iss043e155854"])
        assertEquals(listOf("Don Pettit / NASA"), names["nasa_iss072e757530"])
        assertEquals(listOf("StillScenes"), names["stillscenes_aaaa0001"])
        assertEquals(listOf("stillscenes", "nasa", "nasa-don-pettit"), s.artistMetadata.map { it.artistId })
    }

    @Test fun mediaMapHasAProfileImageForEveryArtist() {
        val data = MediaMapBuilder.build(manifest())
        for (a in listOf("stillscenes", "nasa", "nasa-don-pettit")) {
            val entry = data.mediaMap[mediaId("$a:profile")]
            assertEquals(MediaEntityKind.ArtistProfile.requiredKeyStrings, entry?.keys, "profile for $a")
        }
        assertTrue(data.mediaMap.getValue(mediaId("nasa:profile")).values.all { it.endsWith("media/artist/nasa/profile.webp") })
    }

    @Test fun theWholeMultiArtistBundleValidates() {
        CatalogValidator.validate(bundle())
    }

    @Test fun aWallpaperNamingAnUnknownArtistIsRejected() {
        val bad = manifest().copy(wallpapers = manifest().wallpapers + wp("nasa_x", "nobody"))
        assertFailsWith<IllegalStateException> { CatalogBuilder.build(bad) }
    }

    @Test fun anArtistWithNoWallpapersIsRejected() {
        val bad = manifest().copy(artists = manifest().artists + ManifestArtist("empty", "Empty", "media/artist/empty/profile.webp"))
        assertFailsWith<IllegalStateException> { CatalogBuilder.build(bad) }
    }

    @Test fun duplicateArtistIdsAreRejected() {
        val bad = manifest().copy(artists = manifest().artists + ManifestArtist("nasa", "NASA again", "media/artist/nasa2/profile.webp"))
        assertFailsWith<IllegalStateException> { CatalogBuilder.build(bad) }
    }

    @Test fun manifestJsonWithArtistsAndPerWallpaperArtistParses() {
        val m = PipelineManifest.parse("""
            {"version":"v","baseUrl":"https://media-staging.stillscenes.app",
             "artist":{"id":"stillscenes","label":"StillScenes","profileImagePath":"a.webp"},
             "artists":[{"id":"nasa","label":"NASA","profileImagePath":"n.webp","collectionLabel":"From Orbit"}],
             "folder":{"id":"f~justadded","title":"Just Added","profileImagePath":"f.webp","featureBannerImagePath":"b.webp"},
             "wallpapers":[{"id":"w","label":"W","isDark":true,"width":1,"height":2,
               "downloadRenditionPath":"d","previewRenditionPath":"p","artistId":"nasa"}]}
        """.trimIndent())
        assertEquals("nasa", m.wallpapers[0].artistId)
        assertEquals("From Orbit", m.artists[0].collectionLabel)
        assertEquals("Featured", m.artist.collectionLabel)        // default keeps today's output
    }
}
