package wallapp.ui.content.signup

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.StartOffset
import androidx.compose.animation.core.StartOffsetType
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import wallapp.content.state.signin.SignInButtonViewState
import wallapp.content.state.signup.SignUpViewState
import wallapp.content.state.upgrade.plus.button.UpgradeButtonViewState
import wallapp.image.Image
import wallapp.pixel.render.Render
import wallapp.pixel.text.Text
import wallapp.pixel.theme.AppTheme
import wallapp.resource.Resource
import wallapp.system.platform.PlatformFeature
import wallapp.ui.content.firstrun.FirstRunTokens
import wallapp.ui.content.signin.SignInButton
import wallapp.ui.content.upgrade.plus.button.UpgradeButton

@Composable
fun SignUp(
    render: Render,
    viewState: SignUpViewState,
    modifier: Modifier = Modifier,
) {

    AppTheme(
        render = render,
    ) {
        SignUpContent(
            render = render,
            viewState = viewState,
            modifier = modifier,
        )
    }
}

@Composable
fun SignUpContent(
    render: Render,
    viewState: SignUpViewState,
    modifier: Modifier = Modifier,
) {
    val welcomeLabel = viewState.welcomeLabel
    val skipLabel = viewState.skipLabel
    val skipOnClick = viewState.skipOnClick

    val buttonWidth = 300.dp
    val buttonHeight = 48.dp
    val appleSignInButton = viewState.appleSignInButtonViewState
    val googleSignInButton = viewState.googleSignButtonInViewState

    val upgradeButton = viewState.upgradeButton

    if (FirstRunTokens.enabled) {
        // iOS redesign: photo welcome ("Still scenes, for your screen.").
        Welcome(
            render = render,
            appleSignInButtonViewState = appleSignInButton,
            googleSignInButtonViewState = googleSignInButton,
            startBrowsing = skipOnClick,
            modifier = modifier,
        )
        return
    }

    Box(
        modifier = modifier.fillMaxHeight(),
    ) {
        SignUpContent(
            render,
            welcomeLabel,
            buttonWidth,
            buttonHeight,
            appleSignInButton,
            googleSignInButton,
            upgradeButton,
            skipOnClick,
            skipLabel,
        )
    }
}

@Composable
private fun BoxScope.SignUpContent(
    render: Render,
    welcomeLabel: Text,
    buttonWidth: Dp,
    buttonHeight: Dp,
    appleSignInButtonViewState: SignInButtonViewState.Apple?,
    googleSignInButtonViewState: SignInButtonViewState.Google?,
    upgradeButton: UpgradeButtonViewState?,
    skipOnClick: () -> Unit,
    skipLabel: Text,
    contentColor: Color = MaterialTheme.colorScheme.onBackground,
) {
    val paddingDefault = render.defaultViewSpec.paddingDefault
    val upgradeButtonHeight = buttonHeight * 1.2f

    Column(
        modifier = Modifier
            .align(Alignment.BottomCenter)
            .padding(bottom = render.windowFrame.navigationBarHeight + paddingDefault),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        appleSignInButtonViewState?.let {
            SignInButton(
                render = render,
                viewState = appleSignInButtonViewState,
                lightTheme = true,
                modifier = Modifier
                    .width(buttonWidth)
                    .height(buttonHeight),
            )

            Spacer(modifier = Modifier.height(paddingDefault))
        }

        googleSignInButtonViewState?.let {
            SignInButton(
                render = render,
                viewState = googleSignInButtonViewState,
                lightTheme = true,
                modifier = Modifier
                    .width(buttonWidth)
                    .height(buttonHeight),
            )
        }

        Spacer(modifier = Modifier.height(paddingDefault))

        if (upgradeButton != null) {
            UpgradeButton(
                render = render,
                viewState = upgradeButton,
                modifier = Modifier
                    .width(buttonWidth)
                    .height(upgradeButtonHeight),
            )

            Spacer(modifier = Modifier.height(paddingDefault))
        }

        TextButton(
            onClick = skipOnClick,
            colors = ButtonDefaults.textButtonColors(contentColor = contentColor),
        ) {
            Text(skipLabel, colorOverride = contentColor)
        }
    }
}

@Composable
fun BoxScope.SignUpLogo(
    render: Render,
    logo: Image?,
    showAnimatedLogo: Boolean,
    welcomeLabel: Text,
    contentColor: Color,
) {
    val paddingLarge = render.defaultViewSpec.paddingLarge
    val paddingDefault = render.defaultViewSpec.paddingDefault

    if (logo == null) return
    if (!PlatformFeature.ShowFirstRunLogoSplash) return

    if (showAnimatedLogo) {
        Image(render, logo, modifier = Modifier.fillMaxWidth().fillMaxHeight())
    } else {
        Column(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .padding(top = render.windowFrame.statusBarHeight + paddingDefault),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Image(render, logo, modifier = Modifier.size(160.dp))

            Spacer(modifier = Modifier.height(paddingLarge))

            Text(
                welcomeLabel,
                colorOverride = contentColor,
            )
        }
    }
}

// region Welcome (iOS redesign)

/**
 * Inputs the iOS host (FirstRunView.swift) hands to the Compose welcome screen, because this
 * module cannot reach them itself:
 * - [photos]: the three bundled welcome photos (`WelcomePhotos.all` from shared/data/resources,
 *   which wallapp-ui does not depend on). Bundled, so the welcome looks right offline.
 * - [reduceMotion]: iOS Reduce Motion (`UIAccessibility.isReduceMotionEnabled`). When on, the
 *   photos do not drift and the sign-in choices only cross-fade.
 *
 * Swift: `WelcomeConfig.shared.photos = WelcomePhotos.shared.all`. Backed by Compose state, so
 * changes recompose. Android never sets these and does not use the redesign.
 */
object WelcomeConfig {
    var photos: List<Resource> by mutableStateOf(emptyList())
    var reduceMotion: Boolean by mutableStateOf(false)

    val hasPhotos: Boolean
        get() = photos.isNotEmpty()
}

private object WelcomeCopy {
    const val TITLE_START = "Still scenes,\n"
    const val TITLE_ITALIC = "for your screen."
    const val PROMISE = "Calm wallpapers for your iPhone: nature, sky, sea and city, hand-picked."
    val CHIPS = listOf("Free", "No ads", "No account")
    const val START_BROWSING = "Start browsing"
    const val SIGN_IN_LINK = "Sign in to sync favourites"
    const val NOT_NOW = "Not now"
}

/** One floating photo card, positioned in fractions of the screen (from the approved mockup). */
private class WelcomeCard(
    val photoIndex: Int,
    val left: Float,
    val top: Float,
    val width: Float,
    val rotation: Float,
    val driftDelayMillis: Int,
)

private val welcomeCards = listOf(
    // Left: aurora, middle (front): orbital sunset, right: Bahamas.
    WelcomeCard(photoIndex = 1, left = -0.06f, top = 0.09f, width = 0.38f, rotation = -8f, driftDelayMillis = 0),
    WelcomeCard(photoIndex = 2, left = 0.70f, top = 0.14f, width = 0.38f, rotation = 9f, driftDelayMillis = 6000),
    WelcomeCard(photoIndex = 0, left = 0.33f, top = 0.05f, width = 0.40f, rotation = 3f, driftDelayMillis = 3000),
)

private const val WelcomeDriftMillis = 9000
private const val WelcomeFadeMillis = 400

@Composable
private fun Welcome(
    render: Render,
    appleSignInButtonViewState: SignInButtonViewState.Apple?,
    googleSignInButtonViewState: SignInButtonViewState.Google?,
    startBrowsing: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val reduceMotion = WelcomeConfig.reduceMotion
    val photos = WelcomeConfig.photos
    val hasSignIn = appleSignInButtonViewState != null || googleSignInButtonViewState != null
    var showSignIn by remember { mutableStateOf(false) }

    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val screenWidth = maxWidth
        val screenHeight = maxHeight

        if (photos.isNotEmpty()) {
            WelcomePhotoCards(
                render = render,
                photos = photos,
                screenWidth = screenWidth,
                screenHeight = screenHeight,
                reduceMotion = reduceMotion,
            )
        }

        // Photos fade into the page background behind the copy.
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        0.30f to Color.Transparent,
                        0.55f to FirstRunTokens.bg.copy(alpha = 0.85f),
                        0.68f to FirstRunTokens.bg,
                    )
                ),
        )

        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .padding(horizontal = 28.dp)
                .padding(bottom = render.windowFrame.navigationBarHeight + 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            WelcomeTitle()

            Spacer(modifier = Modifier.height(14.dp))

            androidx.compose.material3.Text(
                text = WelcomeCopy.PROMISE,
                style = welcomeSans(17.sp, lineHeight = 24.sp),
                color = FirstRunTokens.ink2,
                textAlign = TextAlign.Center,
            )

            Spacer(modifier = Modifier.height(24.dp))

            Crossfade(
                targetState = showSignIn && hasSignIn,
                animationSpec = tween(durationMillis = WelcomeFadeMillis),
                label = "welcomeActions",
            ) { signInVisible ->
                if (signInVisible) {
                    WelcomeSignInChoices(
                        render = render,
                        appleSignInButtonViewState = appleSignInButtonViewState,
                        googleSignInButtonViewState = googleSignInButtonViewState,
                        onBack = { showSignIn = false },
                    )
                } else {
                    WelcomeActions(
                        startBrowsing = startBrowsing,
                        showSignInLink = hasSignIn,
                        onSignIn = { showSignIn = true },
                    )
                }
            }
        }
    }
}

@Composable
private fun WelcomePhotoCards(
    render: Render,
    photos: List<Resource>,
    screenWidth: Dp,
    screenHeight: Dp,
    reduceMotion: Boolean,
) {
    val transition = rememberInfiniteTransition(label = "welcomeDrift")
    // Drift up by 5 % of the screen width and back, 9 s each way.
    val driftDistance = screenWidth * 0.05f

    welcomeCards.forEach { card ->
        val photo = photos.getOrNull(card.photoIndex) ?: photos.getOrNull(card.photoIndex % photos.size) ?: return@forEach
        val drift = if (reduceMotion) {
            null
        } else {
            transition.animateFloat(
                initialValue = 0f,
                targetValue = 1f,
                animationSpec = infiniteRepeatable(
                    animation = tween(durationMillis = WelcomeDriftMillis, easing = FastOutSlowInEasing),
                    repeatMode = RepeatMode.Reverse,
                    initialStartOffset = StartOffset(card.driftDelayMillis, StartOffsetType.FastForward),
                ),
                label = "drift${card.photoIndex}",
            )
        }
        val cardWidth = screenWidth * card.width
        val cardHeight = cardWidth * (19.5f / 9f)
        val shape = RoundedCornerShape(screenWidth * 0.04f)

        Box(
            modifier = Modifier
                .offset(x = screenWidth * card.left, y = screenHeight * card.top)
                .size(width = cardWidth, height = cardHeight)
                .graphicsLayer {
                    rotationZ = card.rotation
                    translationY = -(drift?.value ?: 0f) * driftDistance.toPx()
                }
                .shadow(elevation = 24.dp, shape = shape, ambientColor = Color.Black, spotColor = Color.Black)
                .clip(shape)
                .background(FirstRunTokens.raised),
        ) {
            Image(
                render = render,
                image = Image.from(photo),
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Crop,
            )
        }
    }
}

@Composable
private fun WelcomeTitle() {
    val title = buildAnnotatedString {
        append(WelcomeCopy.TITLE_START)
        withStyle(SpanStyle(fontStyle = FontStyle.Italic, color = FirstRunTokens.skyPale)) {
            append(WelcomeCopy.TITLE_ITALIC)
        }
    }
    androidx.compose.material3.Text(
        text = title,
        // Display slot = bundled serif on iOS (PlatformFeature.SerifHeadings).
        style = MaterialTheme.typography.headlineLarge.copy(
            fontWeight = FontWeight.Normal,
            fontSize = 44.sp,
            lineHeight = 46.sp,
            letterSpacing = (-0.6).sp,
        ),
        color = FirstRunTokens.ink,
        textAlign = TextAlign.Center,
        modifier = Modifier.semantics { heading() },
    )
}

@Composable
private fun WelcomeActions(
    startBrowsing: () -> Unit,
    showSignInLink: Boolean,
    onSignIn: () -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            WelcomeCopy.CHIPS.forEach { chip -> WelcomeChip(chip) }
        }

        Spacer(modifier = Modifier.height(22.dp))

        WelcomePrimaryPill(label = WelcomeCopy.START_BROWSING, onClick = startBrowsing)

        if (showSignInLink) {
            Spacer(modifier = Modifier.height(6.dp))
            WelcomeTextLink(label = WelcomeCopy.SIGN_IN_LINK, onClick = onSignIn)
        } else {
            Spacer(modifier = Modifier.height(50.dp))
        }
    }
}

@Composable
private fun WelcomeSignInChoices(
    render: Render,
    appleSignInButtonViewState: SignInButtonViewState.Apple?,
    googleSignInButtonViewState: SignInButtonViewState.Google?,
    onBack: () -> Unit,
) {
    val buttonModifier = Modifier
        .fillMaxWidth()
        .height(52.dp)
        .clip(RoundedCornerShape(percent = 50))

    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        appleSignInButtonViewState?.let {
            SignInButton(render = render, viewState = it, lightTheme = true, modifier = buttonModifier)
        }
        if (appleSignInButtonViewState != null && googleSignInButtonViewState != null) {
            Spacer(modifier = Modifier.height(10.dp))
        }
        googleSignInButtonViewState?.let {
            SignInButton(render = render, viewState = it, lightTheme = true, modifier = buttonModifier)
        }
        Spacer(modifier = Modifier.height(6.dp))
        WelcomeTextLink(label = WelcomeCopy.NOT_NOW, onClick = onBack)
    }
}

@Composable
private fun WelcomeChip(label: String) {
    androidx.compose.material3.Text(
        text = label,
        style = welcomeSans(14.sp),
        color = FirstRunTokens.ink2,
        modifier = Modifier
            .border(width = 1.dp, color = FirstRunTokens.chipLine, shape = RoundedCornerShape(percent = 50))
            .padding(horizontal = 13.dp, vertical = 5.dp),
    )
}

@Composable
internal fun WelcomePrimaryPill(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabledLook: Boolean = true,
) {
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    val alpha = when {
        !enabledLook -> 0.45f
        pressed -> 0.82f
        else -> 1f
    }

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(52.dp)
            .alpha(alpha)
            .clip(RoundedCornerShape(percent = 50))
            .background(FirstRunTokens.pill)
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                role = Role.Button,
                onClick = onClick,
            ),
        contentAlignment = Alignment.Center,
    ) {
        androidx.compose.material3.Text(
            text = label,
            style = welcomeSans(16.sp, weight = FontWeight.SemiBold),
            color = FirstRunTokens.pillInk,
        )
    }
}

@Composable
private fun WelcomeTextLink(
    label: String,
    onClick: () -> Unit,
) {
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    androidx.compose.material3.Text(
        text = label,
        style = welcomeSans(15.sp),
        color = if (pressed) FirstRunTokens.ink2 else FirstRunTokens.ink3,
        modifier = Modifier
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                role = Role.Button,
                onClick = onClick,
            )
            .padding(horizontal = 16.dp, vertical = 12.dp),
    )
}

/** System sans (SF Pro on iOS), to match the SwiftUI screens. */
private fun welcomeSans(
    size: TextUnit,
    weight: FontWeight = FontWeight.Normal,
    lineHeight: TextUnit = TextUnit.Unspecified,
): TextStyle = TextStyle(
    fontFamily = FontFamily.Default,
    fontWeight = weight,
    fontSize = size,
    lineHeight = lineHeight,
)

// endregion
