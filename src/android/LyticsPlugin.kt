package com.stevendecock.cordova.lytics

import com.lytics.android.Lytics
import com.lytics.android.LyticsConfiguration
import com.lytics.android.LyticsUser
import com.lytics.android.events.LyticsConsentEvent
import com.lytics.android.events.LyticsEvent
import com.lytics.android.events.LyticsIdentityEvent
import com.lytics.android.logging.LogLevel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.apache.cordova.CallbackContext
import org.apache.cordova.CordovaPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.net.URI
import java.net.URISyntaxException

class LyticsPlugin : CordovaPlugin() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val initialized: Boolean
        get() = Lytics.currentUser != null

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    override fun execute(
        action: String,
        args: JSONArray,
        callbackContext: CallbackContext
    ): Boolean {
        return try {
            when (action) {
                "initialize" -> initializeSdk(args.requiredObject(0), callbackContext)
                "identify" -> identify(args.requiredObject(0), callbackContext)
                "trackEvent" -> trackEvent(args.requiredString(0), args.optionalObject(1), callbackContext)
                "trackScreen" -> trackScreen(args.requiredString(0), args.optionalObject(1), callbackContext)
                "setConsent" -> setConsent(args.requiredObject(0), callbackContext)
                "optIn" -> runInitialized(callbackContext) { Lytics.optIn() }
                "optOut" -> runInitialized(callbackContext) { Lytics.optOut() }
                "flush" -> runInitialized(callbackContext) { Lytics.dispatch() }
                "reset" -> reset(callbackContext)
                "getProfile" -> getProfile(callbackContext)
                "getCurrentIdentifier" -> getCurrentIdentifier(callbackContext)
                else -> return false
            }
            true
        } catch (error: Exception) {
            callbackContext.error(error.message ?: "Lytics operation failed.")
            true
        }
    }

    private fun initializeSdk(options: JSONObject, callback: CallbackContext) {
        synchronized(lock) {
            validateKeys(options, COMMON_OPTIONS + "android")
            val apiKey = options.requiredString("apiKey")
            val android = options.optionalObject("android") ?: JSONObject()
            validateKeys(android, ANDROID_OPTIONS)
            val requestedPrimaryIdentityKey = options.optionalString("primaryIdentityKey") ?: "_uid"

            val configuration = LyticsConfiguration(
                apiKey = apiKey,
                defaultStream = options.optionalString("defaultStream") ?: "android_sdk",
                primaryIdentityKey = requestedPrimaryIdentityKey,
                anonymousIdentityKey = options.optionalString("anonymousIdentityKey") ?: "_uid",
                defaultTable = options.optionalString("defaultTable") ?: "user",
                requireConsent = options.optionalBoolean("requireConsent") ?: false,
                autoTrackActivityScreens = android.optionalBoolean("autoTrackActivityScreens") ?: false,
                autoTrackFragmentScreens = android.optionalBoolean("autoTrackFragmentScreens") ?: false,
                autoTrackAppOpens = android.optionalBoolean("autoTrackAppOpens") ?: false,
                maxQueueSize = options.optionalInt("maxQueueSize") ?: 10,
                maxUploadRetryAttempts = options.optionalInt("maxUploadRetryAttempts") ?: 3,
                maxLoadRetryAttempts = options.optionalInt("maxLoadRetryAttempts") ?: 1,
                uploadInterval = options.optionalSeconds("uploadInterval", 10.0),
                sessionTimeout = options.optionalSeconds("sessionDuration", 1200.0),
                logLevel = options.optionalLogLevel() ?: LogLevel.ERROR,
                sandboxMode = options.optionalBoolean("enableSandbox") ?: false,
                collectionEndpoint = options.optionalHttpsEndpoint("collectionEndpoint")
                    ?: LyticsConfiguration.DEFAULT_COLLECTION_ENDPOINT,
                entityEndpoint = options.optionalHttpsEndpoint("entityEndpoint")
                    ?: LyticsConfiguration.DEFAULT_ENTITY_ENDPOINT,
                networkRequestTimeout = android.optionalInt("networkRequestTimeout") ?: 30_000
            )

            // The SDK cannot be reconfigured once started (for example, after a WebView reload),
            // so a repeated call succeeds and keeps the original configuration.
            if (initialized) {
                callback.success()
                return
            }

            primaryIdentityKey = requestedPrimaryIdentityKey
            Lytics.init(cordova.activity.applicationContext, configuration)
            if (!initialized) {
                callback.error("The Android Lytics SDK did not initialize. Check the API key and native SDK logs.")
                return
            }
            callback.success()
        }
    }

    private fun identify(identity: JSONObject, callback: CallbackContext) {
        runInitialized(callback) {
            val identifiers = identity.requiredObject("identifiers").toMap()
            require(identifiers.isNotEmpty()) { "'identifiers' must contain at least one entry." }
            val event = LyticsIdentityEvent(
                stream = identity.optionalString("stream"),
                name = identity.optionalString("name"),
                identifiers = identifiers,
                attributes = identity.optionalObject("attributes")?.toMap(),
                sendEvent = identity.optionalBoolean("shouldSend") ?: true
            )
            Lytics.identify(event)
        }
    }

    private fun trackEvent(name: String, properties: JSONObject?, callback: CallbackContext) {
        runInitialized(callback) {
            Lytics.track(LyticsEvent(name = name, properties = properties?.toMap()))
        }
    }

    private fun trackScreen(name: String, properties: JSONObject?, callback: CallbackContext) {
        runInitialized(callback) {
            Lytics.screen(LyticsEvent(name = name, properties = properties?.toMap()))
        }
    }

    private fun setConsent(input: JSONObject, callback: CallbackContext) {
        runInitialized(callback) {
            val consent = input.requiredObject("consent").toMap()
            val consented = consent["consented"]?.let {
                it as? Boolean ?: throw IllegalArgumentException("'consent.consented' must be a boolean.")
            }
            if (consented == true) {
                Lytics.optIn()
            }
            Lytics.consent(
                LyticsConsentEvent(
                    stream = input.optionalString("stream"),
                    name = input.optionalString("name"),
                    identifiers = input.optionalObject("identifiers")?.toMap(),
                    attributes = input.optionalObject("attributes")?.toMap(),
                    consent = consent,
                    sendEvent = input.optionalBoolean("shouldSend") ?: true
                )
            )
            if (consented == false) {
                Lytics.optOut()
            }
        }
    }

    private fun reset(callback: CallbackContext) {
        runInitialized(callback) {
            Lytics.reset()
        }
    }

    private fun getProfile(callback: CallbackContext) {
        if (!requireInitialized(callback)) return
        scope.launch {
            try {
                val user = Lytics.getProfile()
                if (user == null) {
                    callback.error("The Android Lytics SDK did not return a user profile.")
                } else {
                    callback.success(user.toJson())
                }
            } catch (error: Exception) {
                callback.error(error.message ?: "Unable to retrieve the Lytics profile.")
            }
        }
    }

    private fun getCurrentIdentifier(callback: CallbackContext) {
        if (!requireInitialized(callback)) return
        val identifier = Lytics.currentUser?.identifiers?.get(primaryIdentityKey)
        if (identifier == null) {
            callback.error("The current user has no value for '$primaryIdentityKey'.")
        } else if (identifier is String) {
            callback.success(identifier)
        } else {
            callback.error("The current user identifier '$primaryIdentityKey' is not a string.")
        }
    }

    private fun runInitialized(callback: CallbackContext, operation: () -> Unit) {
        if (!requireInitialized(callback)) return
        operation()
        callback.success()
    }

    private fun requireInitialized(callback: CallbackContext): Boolean {
        if (!initialized) {
            callback.error("Call Lytics.initialize() before using the SDK.")
            return false
        }
        return true
    }

    private fun JSONObject.toMap(): Map<String, Any?> {
        val result = mutableMapOf<String, Any?>()
        val keys = keys()
        while (keys.hasNext()) {
            val key = keys.next()
            val value = get(key)
            result[key] = when (value) {
                JSONObject.NULL -> null
                is JSONObject -> value.toMap()
                is JSONArray -> value.toList()
                else -> value
            }
        }
        return result
    }

    private fun JSONArray.toList(): List<Any?> =
        (0 until length()).map { index ->
            when (val value = get(index)) {
                JSONObject.NULL -> null
                is JSONObject -> value.toMap()
                is JSONArray -> value.toList()
                else -> value
            }
        }

    private fun LyticsUser.toJson(): JSONObject {
        val result = JSONObject()
        identifiers?.let { result.put("identifiers", JSONObject(it)) }
        attributes?.let { result.put("attributes", JSONObject(it)) }
        consent?.let { result.put("consent", JSONObject(it)) }
        profile?.let { result.put("profile", JSONObject(it)) }
        return result
    }

    private fun JSONArray.requiredObject(index: Int): JSONObject =
        optJSONObject(index) ?: throw IllegalArgumentException("Argument ${index + 1} must be an object.")

    private fun JSONArray.requiredString(index: Int): String =
        (if (index < length()) get(index) as? String else null)?.takeIf { it.isNotBlank() }
            ?: throw IllegalArgumentException("Argument ${index + 1} must be a non-empty string.")

    private fun JSONArray.optionalObject(index: Int): JSONObject? =
        if (index >= length() || isNull(index)) null else optJSONObject(index)
            ?: throw IllegalArgumentException("Argument ${index + 1} must be an object.")

    private fun JSONObject.requiredString(key: String): String =
        optionalString(key)?.takeIf { it.isNotBlank() }
            ?: throw IllegalArgumentException("'$key' must be a non-empty string.")

    private fun JSONObject.optionalString(key: String): String? {
        if (!has(key) || isNull(key)) return null
        val value = opt(key) as? String
            ?: throw IllegalArgumentException("'$key' must be a string.")
        if (value.isBlank()) throw IllegalArgumentException("'$key' must not be empty.")
        return value
    }

    private fun JSONObject.optionalHttpsEndpoint(key: String): String? {
        val value = optionalString(key) ?: return null
        val uri = try {
            URI(value)
        } catch (_: URISyntaxException) {
            throw IllegalArgumentException("'$key' must be an absolute HTTPS URL.")
        }
        if (uri.scheme != "https" || uri.host.isNullOrBlank()) {
            throw IllegalArgumentException("'$key' must be an absolute HTTPS URL.")
        }
        return value
    }


    private fun JSONObject.optionalInt(key: String): Int? {
        if (!has(key) || isNull(key)) return null
        val number = opt(key) as? Number
            ?: throw IllegalArgumentException("'$key' must be an integer.")
        val value = number.toDouble()
        if (!value.isFinite() || value % 1.0 != 0.0 || value < 0 || value > Int.MAX_VALUE) {
            throw IllegalArgumentException("'$key' must be a non-negative integer.")
        }
        return value.toInt()
    }

    private fun JSONObject.optionalSeconds(key: String, default: Double): Long {
        val seconds = if (!has(key) || isNull(key)) default else {
            val value = opt(key) as? Number
                ?: throw IllegalArgumentException("'$key' must be a number of seconds.")
            value.toDouble().also {
                if (!it.isFinite() || it < 0) {
                    throw IllegalArgumentException("'$key' must be a non-negative number of seconds.")
                }
            }
        }
        if (seconds > Long.MAX_VALUE / 1000.0) {
            throw IllegalArgumentException("'$key' is too large.")
        }
        return (seconds * 1000).toLong()
    }

    private fun JSONObject.optionalLogLevel(): LogLevel? {
        val value = optionalString("logLevel") ?: return null
        val normalized = value.uppercase()
        if (normalized !in setOf("ERROR", "DEBUG", "INFO", "NONE")) {
            throw IllegalArgumentException("'logLevel' must be one of error, debug, info, or none.")
        }
        return LogLevel.valueOf(normalized)
    }

    private fun validateKeys(options: JSONObject, allowed: Set<String>) {
        val keys = options.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            if (key !in allowed) {
                throw IllegalArgumentException("Unsupported initialization option '$key' on Android.")
            }
        }
    }

    private companion object {
        // Process-wide, like the Lytics singleton, so it survives plugin instance recreation.
        val lock = Any()
        @Volatile
        var primaryIdentityKey = "_uid"

        val COMMON_OPTIONS = setOf(
            "apiKey",
            "defaultStream",
            "primaryIdentityKey",
            "anonymousIdentityKey",
            "defaultTable",
            "requireConsent",
            "maxQueueSize",
            "maxUploadRetryAttempts",
            "maxLoadRetryAttempts",
            "uploadInterval",
            "sessionDuration",
            "logLevel",
            "enableSandbox",
            "collectionEndpoint",
            "entityEndpoint"
        )
        val ANDROID_OPTIONS = setOf(
            "autoTrackActivityScreens",
            "autoTrackFragmentScreens",
            "autoTrackAppOpens",
            "networkRequestTimeout"
        )
    }
}

private fun JSONObject.requiredObject(key: String): JSONObject =
    optJSONObject(key) ?: throw IllegalArgumentException("'$key' must be an object.")

private fun JSONObject.optionalObject(key: String): JSONObject? =
    if (!has(key) || isNull(key)) null else optJSONObject(key)
        ?: throw IllegalArgumentException("'$key' must be an object.")

private fun JSONObject.optionalBoolean(key: String): Boolean? {
    if (!has(key) || isNull(key)) return null
    return opt(key) as? Boolean
        ?: throw IllegalArgumentException("'$key' must be a boolean.")
}
