package wallapp.privacymessaging

import wallapp.system.ui.controller.UiController

object PrivacyMessagingManagerNoOp : PrivacyMessagingManager {

    override val canRequestAds: Boolean
        get() = false

    override fun consentGather(
        uiController: UiController,
        listener: PrivacyMessagingConsentGatheringListener
    ) {
        // No consent flow without an ads SDK: report completion immediately with no error.
        listener.consentGatheringComplete(null)
    }

    override val privacyOptionsRequired: Boolean
        get() = false

    override fun showPrivacyOptions() { }
}