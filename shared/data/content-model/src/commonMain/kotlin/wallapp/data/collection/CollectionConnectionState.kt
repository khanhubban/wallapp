package wallapp.data.collection

import wallapp.data.entitlement.FreeLaunch
import wallapp.content.model.Id.CollectionId

data class CollectionConnectionState(
    val id: CollectionId,
    val isPurchased: Boolean?,
    val isUnlockedViaSubscription: Boolean?,
    /** A collection with no store product cannot be bought, so it is never locked. */
    val isFree: Boolean = false,
) {
    val isUnlocked: Boolean
        // FreeLaunch: all collections are unlocked; billing returns in 1.1.
        get() = FreeLaunch.ENABLED || isFree || isPurchased == true || isUnlockedViaSubscription == true
}
