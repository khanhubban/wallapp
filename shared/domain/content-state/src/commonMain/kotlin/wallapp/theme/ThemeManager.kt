package wallapp.theme

import kotlinx.coroutines.flow.StateFlow

interface ThemeManager {

    val darkTheme: Theme
    val lightTheme: Theme
    val blackTheme: Theme

    val theme: StateFlow<Theme>
    val oppositeTheme: StateFlow<Theme>

    val themeType: StateFlow<ThemeType>
    fun setThemeType(themeType: ThemeType)

    /** True when the app ignores the theme choice and is always dark (the theme picker is hidden). */
    val isDarkOnly: Boolean
        get() = false

    val allThemeTypes: List<ThemeType>
    val themeTypeSpecMap: Map<ThemeType, ThemeTypeSpec>
}

fun ThemeManager.getThemeTypeSpec(themeType: ThemeType): ThemeTypeSpec {
    return themeTypeSpecMap[themeType]!!
}