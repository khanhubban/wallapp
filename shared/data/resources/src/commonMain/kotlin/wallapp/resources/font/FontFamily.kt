package wallapp.resources.font

import androidx.compose.runtime.Composable
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight

object FontFamily {

    @Composable
    fun MontserratFontFamily(): FontFamily =
        FontFamily(
//                font(
//                    fontName = "Montserrat",
//                    resourceId = "montserrat_italic",
//                    weight = FontWeight.Normal,
//                    style = FontStyle.Italic,
//                ),

            // Note use of SemiBold for regular
            font(
                fontName = "Montserrat",
                resourceId = "montserrat_medium",
                weight = FontWeight.Normal,
                style = FontStyle.Normal,
            ),

            font(
                fontName = "Montserrat",
                resourceId = "montserrat_bold",
                weight = FontWeight.Bold,
                style = FontStyle.Normal,
            ),
        )

    /**
     * Source Serif 4 Display (SIL OFL 1.1, licence in shared/data/resources/licenses/).
     * Used for display/headline text on Compose-drawn iOS screens, see
     * [wallapp.system.platform.PlatformFeature.SerifHeadings]. Use
     * `SpanStyle(fontStyle = FontStyle.Italic)` for the italic half of a title.
     */
    @Composable
    fun SourceSerifFontFamily(): FontFamily =
        FontFamily(
            font(
                fontName = "Source Serif 4 Display",
                resourceId = "source_serif_regular",
                weight = FontWeight.Normal,
                style = FontStyle.Normal,
            ),
            font(
                fontName = "Source Serif 4 Display",
                resourceId = "source_serif_italic",
                weight = FontWeight.Normal,
                style = FontStyle.Italic,
            ),
        )
}