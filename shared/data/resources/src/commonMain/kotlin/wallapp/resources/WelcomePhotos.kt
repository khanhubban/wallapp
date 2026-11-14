package wallapp.resources

import org.jetbrains.compose.resources.DrawableResource
import wallapp.resource.Resource

/**
 * The three photos bundled for the first-run welcome screen, so it looks right on a fresh,
 * offline install. 480 px wide JPEGs from site/img (ISS photography, NASA).
 *
 * - [all]: app [Resource]s, render with the usual image composable (`ImageResource`).
 * - [drawables]: Compose Multiplatform drawables, e.g. `painterResource(WelcomePhotos.drawables[0])`.
 * - [captions]: label and credit for each photo, same order.
 */
object WelcomePhotos {

    val all: List<Resource>
        get() = listOf(LocalImages.Welcome1, LocalImages.Welcome2, LocalImages.Welcome3)

    val drawables: List<DrawableResource>
        get() = listOf(Res.drawable.welcome_1, Res.drawable.welcome_2, Res.drawable.welcome_3)

    val captions: List<Pair<String, String>> = listOf(
        "Orbital Sunset" to "Don Pettit / NASA",
        "Aurora Under the Milky Way" to "Chris Williams / NASA",
        "Turquoise Bahamas" to "NASA",
    )
}
