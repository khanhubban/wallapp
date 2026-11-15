package wallapp.account.state.signin

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SignInCancelTest {
    @Test
    fun appleCancelIsCancel() {
        assertTrue(SignInCancel.isUserCancelled(
            "Account Error: Server sign in:\nThe operation couldn\u2019t be completed. (com.apple.AuthenticationServices.AuthorizationError error 1001.)"
        ))
    }

    @Test
    fun googleCancelIsCancel() {
        assertTrue(SignInCancel.isUserCancelled("Account Error: Server sign in:\nThe user canceled the sign-in flow."))
        assertTrue(SignInCancel.isUserCancelled("16: Cancelled by user."))
    }

    @Test
    fun realFailuresAreNotCancel() {
        assertFalse(SignInCancel.isUserCancelled(
            "Account Error: Server sign in:\nThe operation couldn\u2019t be completed. (com.apple.AuthenticationServices.AuthorizationError error 1000.)"
        ))
        assertFalse(SignInCancel.isUserCancelled("An internal error has occurred. [ I/O error during system call ]"))
        assertFalse(SignInCancel.isUserCancelled(""))
    }
}
