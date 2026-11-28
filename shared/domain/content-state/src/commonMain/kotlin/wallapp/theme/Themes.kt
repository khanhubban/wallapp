package wallapp.theme

import wallapp.graphics.Colors
import wallapp.pixel.theme.ThemeColors
import wallapp.pixel.util.ColorOptional

object Themes {

    const val LightSurfaceVariantAlpha = .97f

    val Light = Theme(
        isDark = false,
        themeColors = ThemeColors(
            background = Colors.GrayLight,
            surface = Colors.White,
            surfaceVariant = Colors.White.copy(alpha = LightSurfaceVariantAlpha),
            onSurfaceVariant = Colors.Gray,
            primary = Colors.Black,
            onPrimary = ColorOptional(Colors.White),
            secondary = Colors.Accent,
            onSecondary = ColorOptional(Colors.White),
            tertiary = ColorOptional(Colors.GrayHighlight),
            onTertiary = ColorOptional(Colors.Black),
            scrim = ColorOptional(Colors.ScrimLightTheme),
            outline = Colors.OutlineLightTheme,
        ),
    )

    val LightAlt = Light.copy(
        themeColors = Light.themeColors.copy(
            background = Colors.White,
            surface = Colors.GrayLight,
            surfaceVariant = Colors.GrayLight.copy(alpha = LightSurfaceVariantAlpha),
        ),
    )

    const val DarkSurfaceVariantAlpha = .97f

    // stillscenes.app "night sky" colours.
    val Dark = Theme(
        isDark = true,
        themeColors = ThemeColors(
            background = Colors.NightBg,
            surface = Colors.NightRaised,
            surfaceVariant = Colors.NightRaised.copy(alpha = DarkSurfaceVariantAlpha),
            onSurfaceVariant = Colors.Ink2,
            primary = Colors.Ink,
            onPrimary = ColorOptional(Colors.NightBg),
            secondary = Colors.Sky,
            onSecondary = ColorOptional(Colors.NightBg),
            tertiary = ColorOptional(Colors.Ink3),
            onTertiary = ColorOptional(Colors.NightBg),
            scrim = ColorOptional(Colors.ScrimDarkTheme),
            outline = Colors.OutlineDarkTheme,
        ),
    )

    val DarkAlt = Dark.copy(
        themeColors = Dark.themeColors.copy(
            background = Colors.NightBg,
            surface = Colors.NightSheet,
            surfaceVariant = Colors.NightSheet.copy(alpha = DarkSurfaceVariantAlpha),
        ),
    )

}