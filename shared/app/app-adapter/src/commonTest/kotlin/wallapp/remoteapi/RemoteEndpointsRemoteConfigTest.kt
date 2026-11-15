package wallapp.remoteapi

import app.cash.turbine.test
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.runTest
import wallapp.remoteconfig.data.RemoteConfigDataDefaultsProviderDefault
import wallapp.remoteconfig.data.RemoteConfigDataMock
import wallapp.remoteconfig.data.RemoteConfigEntry
import wallapp.remoteendpoint.ContentDeliveryConfig
import wallapp.remoteendpoint.RemoteEndpointMediaMap
import wallapp.remoteendpoint.RemoteEndpointTrack
import wallapp.remoteendpoint.RemoteEndpoints
import wallapp.remoteendpoint.RemoteEndpointsRepositoryRemoteConfig
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class CatalogVersionConfigTest {

    @Test
    fun catalogVersionEntry_hasStableKeyAndDefault() {
        assertEquals("catalog_version", RemoteConfigEntry.CatalogVersion.key)
        assertEquals("20260709-06", RemoteConfigEntry.CatalogVersion.default)
    }

    @Test
    fun catalogVersionStagingEntry_hasStableKeyAndDefault() {
        assertEquals("catalog_version_staging", RemoteConfigEntry.CatalogVersionStaging.key)
        assertEquals("20260709-06", RemoteConfigEntry.CatalogVersionStaging.default)
    }

    @Test
    fun mockData_exposesBothCatalogVersionDefaults() {
        val data = RemoteConfigDataMock(RemoteConfigDataDefaultsProviderDefault)
        assertEquals("20260709-06", data.catalogVersion.value)
        assertEquals("20260709-06", data.catalogVersionStaging.value)
    }

    @Test
    fun defaultsArray_registersBothCatalogKeys() {
        val keys = RemoteConfigEntry.asDefaultsArray().map { it.first }
        assertTrue("catalog_version" in keys)
        assertTrue("catalog_version_staging" in keys)
    }
}

class RemoteEndpointsRemoteConfigTest {

    private val config = ContentDeliveryConfig(baseUrl = "https://media-staging.example.com")

    @Test
    fun buildsAbsoluteEndpointsFromVersion() = runTest {
        val version = MutableStateFlow("99999999")
        val repo = RemoteEndpointsRepositoryRemoteConfig(version, config)
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            val endpoints = awaitItem()!!
            assertEquals("https://media-staging.example.com/api/99999999/content-1a", endpoints.content)
            assertEquals("https://media-staging.example.com/api/99999999/content-metadata-1a", endpoints.search)
            assertEquals(
                "https://media-staging.example.com/api/99999999/media-1a-c-p~s",
                endpoints.media.getEndpoint("c", "p~s"),
            )
            cancelAndIgnoreRemainingEvents()
        }
    }

    @Test
    fun blankVersionEmitsNothing() = runTest {
        val version = MutableStateFlow("")
        val repo = RemoteEndpointsRepositoryRemoteConfig(version, config)
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            expectNoEvents()
            cancelAndIgnoreRemainingEvents()
        }
    }

    // Catalog version on launch: Remote Config reports the built-in default until it has been read.

    private val builtInDefault = "20260709-06"

    private fun savedEndpoints(version: String, baseUrl: String = config.baseUrl) = MutableStateFlow(
        RemoteEndpoints(
            content = "$baseUrl/api/$version/content-1a",
            search = "$baseUrl/api/$version/content-metadata-1a",
            media = RemoteEndpointMediaMap("$baseUrl/api/$version/media-1a", listOf("i"), listOf("p~s")),
        ).exportString
    )

    private fun repo(version: MutableStateFlow<String>, inUse: MutableStateFlow<String>) =
        RemoteEndpointsRepositoryRemoteConfig(version, config, setOf(builtInDefault), inUse)

    @Test
    fun builtInDefault_doesNotReplaceTheCatalogInUse() = runTest {
        val repo = repo(MutableStateFlow(builtInDefault), savedEndpoints("20261114-03"))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/20261114-03/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
    }

    @Test
    fun remoteConfigVersion_replacesTheCatalogInUse() = runTest {
        val version = MutableStateFlow(builtInDefault)
        val repo = repo(version, savedEndpoints("20261114-03"))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/20261114-03/content-1a", awaitItem()!!.content)
            version.value = "20261115-01"
            assertEquals("https://media-staging.example.com/api/20261115-01/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
    }

    @Test
    fun firstRun_usesTheBuiltInDefault() = runTest {
        val repo = repo(MutableStateFlow(builtInDefault), MutableStateFlow(""))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/$builtInDefault/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
    }

    @Test
    fun catalogSavedForAnotherServer_isNotReused() = runTest {
        val repo = repo(MutableStateFlow(builtInDefault), savedEndpoints("20261114-03", baseUrl = "https://media.example.com"))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/$builtInDefault/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
    }

    // First run: wait briefly for Remote Config instead of loading the built-in default first.

    private fun firstRunRepo(version: MutableStateFlow<String>) =
        RemoteEndpointsRepositoryRemoteConfig(
            version, config, setOf(builtInDefault), MutableStateFlow(""), firstRunRemoteConfigWaitMillis = 4_000,
        )

    @Test
    fun firstRun_waitsForRemoteConfig_andNeverLoadsTheBuiltInDefault() = runTest {
        val version = MutableStateFlow(builtInDefault)
        val repo = firstRunRepo(version)
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            expectNoEvents()
            version.value = "20261115-01"
            assertEquals("https://media-staging.example.com/api/20261115-01/content-1a", awaitItem()!!.content)
            expectNoEvents()
            cancelAndIgnoreRemainingEvents()
        }
    }

    @Test
    fun firstRun_remoteConfigNeverArrives_loadsTheBuiltInDefaultAfterTheWait() = runTest {
        val repo = firstRunRepo(MutableStateFlow(builtInDefault))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/$builtInDefault/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
        assertEquals(4_000L, testScheduler.currentTime)
    }

    @Test
    fun firstRun_remoteConfigAlreadyRead_loadsWithoutWaiting() = runTest {
        val repo = firstRunRepo(MutableStateFlow("20261115-01"))
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/20261115-01/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
        assertEquals(0L, testScheduler.currentTime)
    }

    @Test
    fun laterLaunch_neverWaits() = runTest {
        val repo = RemoteEndpointsRepositoryRemoteConfig(
            MutableStateFlow(builtInDefault), config, setOf(builtInDefault), savedEndpoints("20261114-03"),
            firstRunRemoteConfigWaitMillis = 4_000,
        )
        repo.getRemoteEndpoints(RemoteEndpointTrack.Production).test {
            assertEquals("https://media-staging.example.com/api/20261114-03/content-1a", awaitItem()!!.content)
            cancelAndIgnoreRemainingEvents()
        }
        assertEquals(0L, testScheduler.currentTime)
    }
}
