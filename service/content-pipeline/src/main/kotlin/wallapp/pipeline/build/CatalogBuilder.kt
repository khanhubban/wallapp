package wallapp.pipeline.build

import wallapp.content.network.model.*
import wallapp.pipeline.manifest.PipelineManifest

object CatalogBuilder {
    fun build(m: PipelineManifest): NetworkContent {
        m.checkArtists()

        fun singlesId(artistId: String) = "$artistId~singles"
        // Explore renders no collection rows without a Collection-type category, and
        // splitByCategoryType() treats any id NOT ending in "~singles" as one. Left free
        // (no purchasableProductIds) so it is never locked behind a store product.
        fun collectionId(artistId: String) = "$artistId~featured"

        val wallpapers = m.wallpapers.map { w ->
            val artistId = m.artistOf(w).id
            val hd = mediaId("${w.id}:download")
            NetworkWallpaper(
                id = w.id,
                label = w.label,
                collectionLabel = "Singles",
                type = "parallax",
                artistId = artistId,
                wallpaperDownloadMedia = NetworkWallpaperDownloadMedia(
                    hdWidth = w.width, hdHeight = w.height, hdMediaId = hd, sdMediaId = hd,
                ),
                isDark = w.isDark,
                categoryId = singlesId(artistId),
                isSingle = true,
                previews = NetworkPreviews(standard = listOf(
                    NetworkMedia(id = mediaId("${w.id}:preview"), width = w.width, height = w.height),
                )),
                slugs = listOf("w/${w.id}"),
            )
        }

        val categories = mutableListOf<NetworkCategory>()
        val artists = m.allArtists.map { a ->
            val own = wallpapers.filter { it.artistId == a.id }
            val ids = mutableListOf(singlesId(a.id))
            categories += NetworkCategory(
                id = singlesId(a.id), label = "Singles", artistId = a.id,
                categoryType = "Singles",
                previewRemixId = own.first().id,
                remixIds = own.map { it.id },
                slugs = listOf(singlesId(a.id)),
            )
            if (a.collectionLabel != null) {
                ids += collectionId(a.id)
                categories += NetworkCategory(
                    id = collectionId(a.id), label = a.collectionLabel, artistId = a.id,
                    categoryType = "Collection",
                    previewRemixId = own.first().id,
                    remixIds = own.map { it.id },
                    slugs = listOf("${a.id}/featured"),
                    purchasableProductIds = null,
                )
            }
            NetworkArtist(
                id = a.id, label = a.label,
                profileImage = NetworkMedia(id = mediaId("${a.id}:profile")),
                slugs = listOf(a.id),
                categoryIds = ids,
                socialLinks = NetworkSocialLinks(),
            )
        }
        val folder = NetworkFolder(
            id = m.folder.id, title = m.folder.title,
            remixIds = wallpapers.map { it.id },
            profileImage = NetworkMedia(id = mediaId("${m.folder.id}:profile")),
            featureBannerImage = NetworkMedia(id = mediaId("${m.folder.id}:banner")),
        )
        return NetworkContent(wallpapers, categories, artists, listOf(folder))
    }
}
