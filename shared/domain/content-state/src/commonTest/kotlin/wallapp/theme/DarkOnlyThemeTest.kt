package wallapp.theme

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.runTest
import wallapp.appconfig.AppConfigStub
import wallapp.appicon.AppIcon
import wallapp.graphics.Colors
import wallapp.preference.MutableObservableValue
import wallapp.preferences.UserPreferences
import wallapp.resources.string.StringRepositoryPreset
import kotlin.test.Test
import kotlin.test.assertEquals

class DarkOnlyThemeTest {

    private fun themeManager(
        scope: CoroutineScope,
        darkOnly: Boolean,
        themeType: ThemeType = ThemeType.System,
        isSystemDark: Boolean = false,
    ) = ThemeManagerDefault(
        systemTheme = SystemThemeNoOp(isDarkTheme = isSystemDark),
        userPreferences = ThemeOnlyUserPreferences(MutableStateFlow(themeType)),
        strings = StringRepositoryPreset(),
        appConfig = AppConfigStub(),
        scopeMain = scope,
        darkOnly = darkOnly,
    )

    @Test
    fun darkOnlyForcesDarkTheme() = runTest(UnconfinedTestDispatcher()) {
        val manager = themeManager(backgroundScope, darkOnly = true, themeType = ThemeType.Light)

        assertEquals(Themes.Dark, manager.arbitrateTheme(ThemeType.Light, isSystemThemeDark = false))
        assertEquals(Themes.Dark, manager.arbitrateTheme(ThemeType.System, isSystemThemeDark = false))
        assertEquals(Themes.Dark, manager.theme.value)
    }

    @Test
    fun withoutDarkOnlyBehaviourUnchanged() = runTest(UnconfinedTestDispatcher()) {
        val manager = themeManager(backgroundScope, darkOnly = false, themeType = ThemeType.Light)

        assertEquals(manager.lightTheme, manager.arbitrateTheme(ThemeType.Light, isSystemThemeDark = false))
        assertEquals(Themes.Light, manager.arbitrateTheme(ThemeType.Light, isSystemThemeDark = true))
        assertEquals(Themes.Light, manager.arbitrateTheme(ThemeType.System, isSystemThemeDark = false))
        assertEquals(Themes.Dark, manager.arbitrateTheme(ThemeType.System, isSystemThemeDark = true))
        assertEquals(Themes.Dark, manager.arbitrateTheme(ThemeType.Dark, isSystemThemeDark = false))
        assertEquals(Themes.Light, manager.theme.value)
    }

    @Test
    fun darkThemeUsesSiteColours() {
        val colors = Themes.Dark.themeColors
        assertEquals(Colors.NightBg, colors.background)
        assertEquals(Colors.Ink, colors.primary)
        assertEquals(Colors.Sky, colors.secondary)
        assertEquals(Colors.Ink2, colors.onSurfaceVariant)
        assertEquals(Colors.NightBg, Themes.DarkAlt.themeColors.background)
    }
}

/** Only [themeType] is read by [ThemeManagerDefault]. */
private class ThemeOnlyUserPreferences(
    override val themeType: MutableStateFlow<ThemeType>,
) : UserPreferences {
    override val appIcon: MutableStateFlow<AppIcon> get() = unused()
    override val currentRemixId: MutableObservableValue<String> get() = unused()
    override val currentDesignId: MutableObservableValue<String> get() = unused()
    override val nextRemixId: MutableObservableValue<String> get() = unused()
    override val currentPreviewRemixId: MutableObservableValue<String> get() = unused()
    override val firebaseCloudMessagingToken: MutableStateFlow<String> get() = unused()
    override val favorites: MutableStateFlow<String> get() = unused()
    override val followings: MutableStateFlow<String> get() = unused()
    override val purchases: MutableStateFlow<String> get() = unused()
    override val deviceInfo: MutableStateFlow<String> get() = unused()
    override val nextWallpaperUseFavorites: MutableStateFlow<Boolean> get() = unused()
    override val wallpaperDownloadEvents: MutableStateFlow<String> get() = unused()
    override val acceptedTerms: MutableStateFlow<Boolean> get() = unused()
    override val joinNewsletter: MutableStateFlow<Boolean> get() = unused()
    override val reportUsageStats: MutableStateFlow<Boolean> get() = unused()
    override val receiveNotifications: MutableStateFlow<Boolean> get() = unused()

    private fun unused(): Nothing = error("Not used by ThemeManagerDefault")
}
