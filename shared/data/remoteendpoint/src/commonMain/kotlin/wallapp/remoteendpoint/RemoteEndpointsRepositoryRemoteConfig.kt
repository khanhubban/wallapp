package wallapp.remoteendpoint

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Builds [RemoteEndpoints] locally from the Remote Config catalog version instead of
 * downloading api/v0/spec.json. The RC param is the version pointer (delivery design §7);
 * its percentage conditions provide canary and rollback.
 *
 * [builtInDefaultVersions] are the versions compiled into the app as Remote Config defaults, and
 * [endpointsInUse] the endpoints saved from the last session (export string, blank if none).
 *
 * On a first run (no catalog in use yet) Remote Config still reports the built-in default for the
 * first second or so, so the app used to download the old built-in catalog and then the real one.
 * [firstRunRemoteConfigWaitMillis] waits that long at most for Remote Config's own version before
 * the first load; after the wait it loads whatever Remote Config reports (the default if offline,
 * or if Remote Config really is set to the default). Later launches never wait.
 */
class RemoteEndpointsRepositoryRemoteConfig(
    private val catalogVersion: StateFlow<String>,
    private val config: ContentDeliveryConfig,
    private val builtInDefaultVersions: Set<String> = emptySet(),
    private val endpointsInUse: StateFlow<String>? = null,
    private val firstRunRemoteConfigWaitMillis: Long = 0,
) : RemoteEndpointsRepositoryNetwork {

    private fun versionInUse(): String? =
        endpointsInUse?.value?.let { catalogVersionOf(it, config.baseUrl) }

    private suspend fun awaitRemoteConfigOnFirstRun() {
        if (firstRunRemoteConfigWaitMillis <= 0 || !versionInUse().isNullOrBlank()) return
        if (catalogVersion.value !in builtInDefaultVersions) return
        withTimeoutOrNull(firstRunRemoteConfigWaitMillis) {
            catalogVersion.first { it.isNotBlank() && it !in builtInDefaultVersions }
        }
    }

    override fun getRemoteEndpoints(
        track: RemoteEndpointTrack,
        forceRefresh: Boolean,
        forceCache: Boolean,
    ): Flow<RemoteEndpoints?> = flow {
        awaitRemoteConfigOnFirstRun()
        emitAll(
            catalogVersion
                .filter { it.isNotBlank() }
                .map { version ->
                    catalogVersionToLoad(
                        remoteConfigVersion = version,
                        builtInDefaultVersions = builtInDefaultVersions,
                        versionInUse = versionInUse(),
                    )
                }
                .distinctUntilChanged()
                .map { version -> endpointsFor(version) }
        )
    }

    private fun endpointsFor(version: String): RemoteEndpoints {
        val root = "${config.baseUrl}/api/$version"
        return RemoteEndpoints(
            content = "$root/content-1a",
            search = "$root/content-metadata-1a",
            media = RemoteEndpointMediaMap(
                root = "$root/media-1a",
                imageHostPlatformKeys = listOf("i", "c"),
                imageBucketSpecKeys = listOf(
                    "p~s", "p~five0", "p~a~n", "p~a~xl", "p~uhd", "f~fo", "t~s", "t~m", "t~l",
                ),
            ),
        )
    }
}

/**
 * The catalog version to load. Remote Config reports the app's built-in default until it has
 * been read (and on every launch before its fetch completes), so the built-in default is only used
 * when no catalog is in use yet: it must never replace the catalog the app already shows.
 *
 * Without this, every launch went cached catalog -> built-in default (the old 4-photo staging
 * catalog) -> Remote Config's catalog, downloading and saving the old catalog's media map and
 * content in between (photos missing or old for seconds), and stayed on the old catalog if the
 * Remote Config fetch failed.
 */
internal fun catalogVersionToLoad(
    remoteConfigVersion: String,
    builtInDefaultVersions: Set<String>,
    versionInUse: String?,
): String =
    if (remoteConfigVersion in builtInDefaultVersions && !versionInUse.isNullOrBlank()) {
        versionInUse
    } else {
        remoteConfigVersion
    }

/** The catalog version of saved endpoints ("<baseUrl>/api/<version>/content-1a"), or null. */
internal fun catalogVersionOf(endpointsExport: String, baseUrl: String): String? {
    if (endpointsExport.isBlank()) return null
    val content = try {
        RemoteEndpoints.from(endpointsExport).content
    } catch (e: Exception) {
        return null
    }
    val prefix = "$baseUrl/api/"
    if (!content.startsWith(prefix)) return null
    return content.removePrefix(prefix).substringBefore('/').ifBlank { null }
}
