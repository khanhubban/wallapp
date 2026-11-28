package wallapp.di.module

import org.koin.dsl.module
import wallapp.ads.appopen.AppOpenAdManager
import wallapp.ads.appopen.AppOpenAdManagerNoOp
import wallapp.ads.image.AdImageLoader
import wallapp.ads.image.AdImageLoaderCoil
import wallapp.ads.inline.InlineAdCreator
import wallapp.ads.inline.InlineAdCreatorDefault
import wallapp.ads.inline.InlineAdInitFactory
import wallapp.ads.inline.InlineAdInitFactoryAndroid
import wallapp.ads.inline.InlineAdManager
import wallapp.ads.inline.InlineAdManagerDefault
import wallapp.ads.inline.types.InlineAdInitDescriptorsInternal
import wallapp.ads.interstitial.InterstitialAdManager
import wallapp.ads.interstitial.InterstitialAdManagerNoOp
import wallapp.ads.reward.internal.RewardAdInternalNavigatorAndroid
import wallapp.di.FactoryAndroid
import wallapp.di.NamedScope

@Suppress("RemoveExplicitTypeArguments")
val AdsPlatformModule = module {
    single<AdImageLoader> { AdImageLoaderCoil() }
    single<AppOpenAdManager> { AppOpenAdManagerNoOp() }
    single<InlineAdCreator> { InlineAdCreatorDefault(get(), get(), get()) }
    single<InlineAdInitFactory> { InlineAdInitFactoryAndroid(get(), get(), get(NamedScope.CoroutineScopeMain), get(NamedScope.CoroutineScopeIo), get()) }
    single<InlineAdInitDescriptorsInternal> { InlineAdInitDescriptorsInternal() }
    single<InlineAdManager> { FactoryAndroid.inlineAdManager(this) }
    single<InlineAdManagerDefault> { InlineAdManagerDefault(get(), get(), get()) }
    single<InterstitialAdManager> { InterstitialAdManagerNoOp() }
    single<RewardAdInternalNavigatorAndroid> { RewardAdInternalNavigatorAndroid(get()) }
}