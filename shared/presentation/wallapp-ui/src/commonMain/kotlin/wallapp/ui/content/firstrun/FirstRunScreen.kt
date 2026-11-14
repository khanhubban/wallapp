package wallapp.ui.content.firstrun

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import wallapp.content.state.firstrun.FirstRunViewState
import wallapp.content.state.signup.SignUpViewState
import wallapp.pixel.render.Render
import wallapp.pixel.theme.AppTheme
import wallapp.pixel.theme.dynamicColorScheme
import wallapp.system.platform.PlatformFeature
import wallapp.ui.AppScreen
import wallapp.ui.content.carousel.ImageCarouselBackground
import wallapp.ui.content.signup.WelcomeConfig

/**
 * StillScenes site tokens (site/style.css) for the Compose-drawn first run (welcome + consent).
 * The Swift design kit (SS.Palette) is not reachable from Compose, so the same values live here.
 * Only used where [PlatformFeature.SerifHeadings] is on (iOS); Android keeps today's look.
 */
internal object FirstRunTokens {
    val bg = Color(0xFF0A0B0D)
    val raised = Color(0xFF121418)
    val sheet = Color(0xFF15171B)
    val ink = Color(0xFFEEECE7)
    val ink2 = Color(0xFFB5B3AD)
    val ink3 = Color(0xFF7D7C78)
    val sky = Color(0xFF9CC0FF)
    val pill = Color(0xFFF3F1EC)
    val pillInk = Color(0xFF0A0B0D)
    /** Italic half of the welcome title ("from orbit."), from the approved mockup. */
    val skyPale = Color(0xFFCFE0FF)
    /** Chip outline: white 18 %. */
    val chipLine = Color(0x2EFFFFFF)
    /** Hairline: white 8 %. */
    val hairline = Color(0x14FFFFFF)

    /** iOS first run uses the redesigned dark look. */
    val enabled: Boolean
        get() = PlatformFeature.SerifHeadings

    /** Dark colour scheme for Material widgets drawn inside the first run (switches, text). */
    fun colorScheme(base: ColorScheme): ColorScheme = base.copy(
        background = bg,
        onBackground = ink,
        surface = sheet,
        onSurface = ink,
        surfaceVariant = raised,
        onSurfaceVariant = ink2,
        primary = sky,
        onPrimary = bg,
        outline = ink3,
        outlineVariant = hairline,
        surfaceContainerHighest = raised,
    )

    /**
     * Body text in system sans (SF Pro on iOS) instead of Montserrat, so the Compose screens
     * match the SwiftUI ones. Display/headline slots keep the bundled serif.
     */
    fun typography(base: Typography): Typography {
        val sans = FontFamily.Default
        return base.copy(
            bodySmall = base.bodySmall.copy(fontFamily = sans),
            bodyMedium = base.bodyMedium.copy(fontFamily = sans),
            titleSmall = base.titleSmall.copy(fontFamily = sans),
            titleMedium = base.titleMedium.copy(fontFamily = sans),
            headlineSmall = base.headlineSmall.copy(fontFamily = sans),
        )
    }
}

@Composable
fun FirstRunScreen(
    render: Render,
    viewState: FirstRunViewState,
    modifier: Modifier = Modifier,
) {
    when (viewState) {
        is FirstRunViewState.Loading -> {
            if (FirstRunTokens.enabled) {
                Box(modifier.fillMaxSize().background(FirstRunTokens.bg))
            }
        }
        is FirstRunViewState.Success -> {
            FirstRunScreen(render, viewState, modifier)
        }
    }
}

@Composable
fun FirstRunScreen(
    render: Render,
    viewState: FirstRunViewState.Success,
    modifier: Modifier = Modifier,
) {
    val themeColors = viewState.theme.themeColors
    val baseScheme = dynamicColorScheme(themeColors = themeColors)
    val redesign = FirstRunTokens.enabled
    val colorScheme = if (redesign) FirstRunTokens.colorScheme(baseScheme) else baseScheme
    val typography = if (redesign) FirstRunTokens.typography(MaterialTheme.typography) else MaterialTheme.typography

    AppTheme(
        render = render,
        colorScheme = colorScheme,
        typography = typography,
    ) {
        CompositionLocalProvider(LocalContentColor provides MaterialTheme.colorScheme.onBackground) {
            FirstRunContent(
                render = render,
                viewState = viewState,
                modifier = modifier,
            )
        }
    }
}

@Composable
fun FirstRunContent(
    render: Render,
    viewState: FirstRunViewState.Success,
    modifier: Modifier = Modifier,
) {
    val backgroundCarousel = viewState.backgroundCarousel
    val screen = viewState.screen

    if (FirstRunTokens.enabled) {
        // iOS redesign: plain site background. The welcome draws its own bundled photos
        // (works offline); consent is a quiet dark page. The network carousel is not used.
        Box(
            modifier = modifier
                .fillMaxSize()
                .background(FirstRunTokens.bg),
        ) {
            if (screen is SignUpViewState && !WelcomeConfig.hasPhotos) {
                // Safety net: if the host never handed over the bundled photos, keep a backdrop.
                ImageCarouselBackground(backgroundCarousel, render)
            }
            if (screen != null) {
                AppScreen(render, screen, Modifier.fillMaxSize())
            }
        }
        return
    }

    Box(
        modifier = modifier.fillMaxHeight(),
    ) {
        ImageCarouselBackground(backgroundCarousel, render)

        if (screen != null) {
            AppScreen(render, screen, Modifier.fillMaxSize())
        }
    }
}
