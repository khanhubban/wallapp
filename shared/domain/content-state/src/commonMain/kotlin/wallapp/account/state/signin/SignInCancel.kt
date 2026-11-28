package wallapp.account.state.signin

/**
 * Tells a sign-in the person cancelled apart from one that failed. The platform error only reaches
 * shared code as text, so this matches the known cancel signatures:
 * - Apple: ASAuthorizationError.canceled = 1001 ("...AuthorizationError error 1001.")
 * - Google iOS: GIDSignInError.canceled = -5 ("The user canceled the sign-in flow.")
 * - Google Android: "...16: Cancelled by user." / "canceled"
 */
object SignInCancel {
    private val patterns = listOf(
        Regex("""AuthorizationError error 1001\b"""),
        Regex("""GIDSignIn\w* error -5\b"""),
        Regex("""(?i)\buser cancel+ed\b"""),
        Regex("""(?i)\bcancel+ed by (the )?user\b"""),
    )

    fun isUserCancelled(message: String): Boolean = patterns.any { it.containsMatchIn(message) }
}
