package wallapp.data.collection

import wallapp.data.entitlement.EntitlementState
import wallapp.data.entitlement.FreeLaunch
import wallapp.entitlement.EntitlementArbitrator.arbitrateEntitlementState
import wallapp.license.state.LicenseStateType
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class FreeLaunchEntitlementTest {

    private fun arbitrate(
        license: LicenseStateType = LicenseStateType.Unlicensed,
        isPurchased: Boolean = false,
        isRewardUnlocked: Boolean = false,
        isFree: Boolean = false,
        isInCollection: Boolean = false,
    ) = arbitrateEntitlementState(license, isPurchased, isRewardUnlocked, isFree, isInCollection)

    @Test fun switchIsOnForFreeLaunch() {
        assertTrue(FreeLaunch.ENABLED)
    }

    @Test fun nonFreeWallpaperInCollection_isHdUnlocked() {
        assertEquals(EntitlementState.UnlockedFreeHd, arbitrate(isInCollection = true, isFree = false))
    }

    @Test fun nonFreeSingle_isHdUnlocked() {
        assertEquals(EntitlementState.UnlockedFreeHd, arbitrate(isInCollection = false, isFree = false))
    }

    @Test fun freeSingle_isHdUnlocked() {
        assertEquals(EntitlementState.UnlockedFreeHd, arbitrate(isFree = true))
    }

    @Test fun higherStatesStillWin() {
        assertEquals(
            EntitlementState.SubscriberPlus,
            arbitrate(license = LicenseStateType.Plus, isInCollection = true),
        )
        assertEquals(EntitlementState.Purchased, arbitrate(isPurchased = true, isInCollection = true))
        assertEquals(
            EntitlementState.SubscriberAdFree,
            arbitrate(license = LicenseStateType.AdFree, isInCollection = true),
        )
        assertEquals(EntitlementState.UnlockedReward, arbitrate(isRewardUnlocked = true, isInCollection = true))
    }
}
