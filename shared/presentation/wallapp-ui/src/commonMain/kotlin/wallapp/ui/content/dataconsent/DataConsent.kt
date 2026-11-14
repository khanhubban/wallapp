package wallapp.ui.content.dataconsent

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import wallapp.content.state.dataconsent.DataConsentViewState
import wallapp.pixel.button.ButtonAppearance
import wallapp.pixel.menu.MenuItem
import wallapp.pixel.render.Render
import wallapp.pixel.text.Text
import wallapp.pixel.theme.AppTheme
import wallapp.pixel.view.onClick
import wallapp.ui.content.firstrun.FirstRunTokens
import wallapp.ui.content.settings.SettingsFeed
import wallapp.ui.content.signup.WelcomePrimaryPill

@Composable
fun DataConsent(
    render: Render,
    viewState: DataConsentViewState,
    modifier: Modifier = Modifier,
) {

    AppTheme(
        render = render,
    ) {
        CompositionLocalProvider(LocalContentColor provides MaterialTheme.colorScheme.onBackground) {
            DataConsentContent(
                render = render,
                viewState = viewState,
                modifier = modifier,
            )
        }
    }
}

@Composable
fun DataConsentContent(
    render: Render,
    viewState: DataConsentViewState,
    modifier: Modifier = Modifier,
) {
    val title = viewState.title
    val settings = viewState.settings
    val continueButton = viewState.continueButton
    val footer = viewState.footer

    if (FirstRunTokens.enabled) {
        DataConsentRedesign(render, viewState, modifier)
        return
    }

    val buttonWidth = 300.dp
    val verticalPadding = 24.dp
    val paddingSmall = render.defaultViewSpec.paddingSmall

    Box(
        modifier = modifier.fillMaxHeight(),
    ) {

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.TopCenter)
                .padding(top = render.windowFrame.statusBarHeight + verticalPadding),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(text = title)
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.BottomCenter)
                .padding(bottom = render.windowFrame.navigationBarHeight + verticalPadding),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            SettingsFeed(render, settings)

            Spacer(modifier = Modifier.height(verticalPadding))

            MenuItem(render, continueButton, modifier = Modifier.width(buttonWidth))

            Spacer(modifier = Modifier.height(paddingSmall))

            MenuItem(render, footer, modifier = Modifier.fillMaxWidth())
        }
    }
}


/**
 * iOS redesign: dark page, serif title, the switches grouped on a card, and Continue as the
 * primary pill. Toggles and the "Accept Terms" requirement come from the view state unchanged:
 * Continue keeps today's handler (it nudges the Terms row until it is accepted).
 */
@Composable
private fun DataConsentRedesign(
    render: Render,
    viewState: DataConsentViewState,
    modifier: Modifier = Modifier,
) {
    val continueButton = (viewState.continueButton as? MenuItem.MenuItemButton)?.button
    val continueLabel = continueButton?.menuItem?.firstLabel()
    val cardShape = RoundedCornerShape(18.dp)

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(FirstRunTokens.bg)
            .padding(horizontal = 20.dp)
            .padding(
                top = render.windowFrame.statusBarHeight + 28.dp,
                bottom = render.windowFrame.navigationBarHeight + 12.dp,
            ),
    ) {
        androidx.compose.material3.Text(
            text = viewState.title.string,
            // Display slot = bundled serif on iOS.
            style = MaterialTheme.typography.headlineLarge.copy(
                fontWeight = FontWeight.Normal,
                fontSize = 34.sp,
                lineHeight = 38.sp,
            ),
            color = FirstRunTokens.ink,
            modifier = Modifier
                .padding(horizontal = 4.dp)
                .semantics { heading() },
        )

        Spacer(modifier = Modifier.weight(1f))

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .clip(cardShape)
                .background(FirstRunTokens.sheet)
                .border(width = 1.dp, color = FirstRunTokens.hairline, shape = cardShape)
                .padding(vertical = 14.dp),
        ) {
            CompositionLocalProvider(LocalContentColor provides FirstRunTokens.ink) {
                SettingsFeed(render, viewState.settings)
            }
        }

        Spacer(modifier = Modifier.height(24.dp))

        if (continueButton != null && continueLabel != null) {
            WelcomePrimaryPill(
                label = continueLabel,
                onClick = continueButton.eventHandler?.onClick ?: {},
                enabledLook = continueButton.buttonAppearance == ButtonAppearance.Default,
            )
        } else {
            MenuItem(render, viewState.continueButton, modifier = Modifier.fillMaxWidth())
        }

        Spacer(modifier = Modifier.height(4.dp))

        CompositionLocalProvider(LocalContentColor provides FirstRunTokens.ink3) {
            MenuItem(render, viewState.footer, modifier = Modifier.fillMaxWidth())
        }
    }
}

/** First text label inside a (possibly nested) menu item, e.g. "Continue". */
private fun MenuItem.firstLabel(): String? = when (this) {
    is MenuItem.MenuItemLabel -> text.string
    is MenuItem.MenuItemGroup -> menuItems.firstNotNullOfOrNull { it.firstLabel() }
    else -> null
}
