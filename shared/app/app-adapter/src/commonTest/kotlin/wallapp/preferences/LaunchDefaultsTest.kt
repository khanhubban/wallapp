package wallapp.preferences

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import wallapp.buildconfig.BuildConfigMock
import wallapp.content.state.wallpaper.wallpaperDetailCategoriesLabel
import wallapp.prefs.PreferenceDefaultsProviderConfigPreset
import wallapp.resources.string.StringsEn
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class LaunchDefaultsTest {

    @Test
    fun consentTogglesDefaultOff() {
        val defaults = PreferenceDefaultsProviderDefault(
            config = PreferenceDefaultsProviderConfigPreset(),
            buildConfig = BuildConfigMock(),
        )

        assertFalse(defaults.joinNewsletter, "joinNewsletter must default to off")
        assertFalse(defaults.receiveNotifications, "receiveNotifications must default to off")
        assertFalse(defaults.reportUsageStats, "reportUsageStats must default to off")
        assertFalse(defaults.acceptedTerms, "acceptedTerms must default to off")
    }

    @Test
    fun noWallAppInEnglishStrings() {
        val root = Json.parseToJsonElement(StringsEn)
        val values = mutableListOf<Pair<String, String>>()
        collectStrings(path = "", element = root, out = values)

        assertTrue(values.size > 100, "Expected the English strings map to parse, got ${values.size} values")
        val offenders = values.filter { (_, value) -> value.contains("WallApp", ignoreCase = true) }
        assertTrue(offenders.isEmpty(), "User-visible strings still say WallApp: $offenders")
    }

    @Test
    fun unclassifiedRowHidden() {
        // No classification at all, and an empty classification, both omit the categories row.
        assertNull(wallpaperDetailCategoriesLabel(isAiEnhanced = false, categoryLabels = null))
        assertNull(wallpaperDetailCategoriesLabel(isAiEnhanced = false, categoryLabels = emptyList()))
        // AI-enhanced wallpapers never show a categories row (they show the AI row instead).
        assertNull(wallpaperDetailCategoriesLabel(isAiEnhanced = true, categoryLabels = listOf("Nature")))
        // Classified wallpapers keep the sorted, comma separated row.
        assertEquals(
            "Earth, Nature",
            wallpaperDetailCategoriesLabel(isAiEnhanced = false, categoryLabels = listOf("Nature", "Earth")),
        )
    }

    private fun collectStrings(path: String, element: JsonElement, out: MutableList<Pair<String, String>>) {
        when (element) {
            is JsonObject -> element.forEach { (key, value) -> collectStrings("$path.$key", value, out) }
            is JsonArray -> element.forEachIndexed { index, value -> collectStrings("$path[$index]", value, out) }
            is JsonPrimitive -> if (element.isString) out += path to element.content
        }
    }
}
