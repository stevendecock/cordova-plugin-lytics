#if canImport(Cordova)
import Cordova
#endif
import AnyCodable
import CoreFoundation
import Foundation
import Lytics

@objc(LyticsPlugin)
final class LyticsPlugin: CDVPlugin {
    // Process-wide, like Lytics.shared, so it survives plugin instance recreation.
    private static let lock = NSLock()
    private static var primaryIdentityKey = "_uid"

    @objc(initialize:)
    func initialize(_ command: CDVInvokedUrlCommand) {
        do {
            let options = try objectArgument(command, at: 0)
            try validateKeys(options, allowed: Self.commonOptions.union(["ios"]))
            let iosOptions = try optionalObject(options["ios"], name: "ios") ?? [:]
            try validateKeys(iosOptions, allowed: Self.iosOptions)

            let apiKey = try requiredString(options["apiKey"], name: "apiKey")
            let defaultStream = try optionalString(options["defaultStream"], name: "defaultStream") ?? "ios_sdk"
            let primaryIdentityKey = try optionalString(options["primaryIdentityKey"], name: "primaryIdentityKey") ?? "_uid"
            let anonymousIdentityKey = try optionalString(options["anonymousIdentityKey"], name: "anonymousIdentityKey") ?? "_uid"
            let defaultTable = try optionalString(options["defaultTable"], name: "defaultTable") ?? "user"
            let requireConsent = try optionalBoolean(options["requireConsent"], name: "requireConsent") ?? false
            let uploadInterval = try optionalDouble(options["uploadInterval"], name: "uploadInterval") ?? 10
            let maxQueueSize = try optionalInteger(options["maxQueueSize"], name: "maxQueueSize") ?? 10
            let maxLoadRetryAttempts = try optionalInteger(options["maxLoadRetryAttempts"], name: "maxLoadRetryAttempts") ?? 1
            let maxUploadRetryAttempts = try optionalInteger(options["maxUploadRetryAttempts"], name: "maxUploadRetryAttempts") ?? 3
            let sessionDuration = try optionalDouble(options["sessionDuration"], name: "sessionDuration") ?? 1_200
            let enableSandbox = try optionalBoolean(options["enableSandbox"], name: "enableSandbox") ?? false
            let trackLifecycle = try optionalBoolean(
                iosOptions["trackApplicationLifecycleEvents"],
                name: "ios.trackApplicationLifecycleEvents"
            ) ?? false
            let collectionEndpoint = try optionalURL(options["collectionEndpoint"], name: "collectionEndpoint")
            let entityEndpoint = try optionalURL(options["entityEndpoint"], name: "entityEndpoint")
            let logLevel = (try optionalString(options["logLevel"], name: "logLevel") ?? "error").lowercased()
            guard ["error", "debug", "info", "none"].contains(logLevel) else {
                throw BridgeError("'logLevel' must be one of error, debug, info, or none.")
            }

            Self.lock.lock()
            defer { Self.lock.unlock() }
            // The SDK cannot be reconfigured once started (for example, after a WebView reload),
            // so a repeated call succeeds and keeps the original configuration.
            guard !Lytics.shared.hasStarted else {
                sendSuccess(command)
                return
            }

            Self.primaryIdentityKey = primaryIdentityKey

            Lytics.shared.start(apiToken: apiKey) { configuration in
                configuration.defaultStream = defaultStream
                configuration.primaryIdentityKey = primaryIdentityKey
                configuration.anonymousIdentityKey = anonymousIdentityKey
                configuration.defaultTable = defaultTable
                configuration.requireConsent = requireConsent
                configuration.uploadInterval = uploadInterval
                configuration.maxQueueSize = maxQueueSize
                configuration.maxLoadRetryAttempts = maxLoadRetryAttempts
                configuration.maxUploadRetryAttempts = maxUploadRetryAttempts
                configuration.sessionDuration = sessionDuration
                configuration.enableSandbox = enableSandbox
                configuration.trackApplicationLifecycleEvents = trackLifecycle
                if let collectionEndpoint {
                    configuration.collectionEndpoint = collectionEndpoint
                }
                if let entityEndpoint {
                    configuration.entityEndpoint = entityEndpoint
                }
                switch logLevel {
                case "error":
                    configuration.logLevel = .error
                case "debug":
                    configuration.logLevel = .debug
                case "info":
                    configuration.logLevel = .info
                case "none":
                    configuration.logLevel = nil
                default: break
                }
            }

            guard Lytics.shared.hasStarted else {
                throw BridgeError("The iOS Lytics SDK did not initialize. Check the API token and native SDK logs.")
            }
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(identify:)
    func identify(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            let identity = try objectArgument(command, at: 0)
            let identifiers = try requiredObject(identity["identifiers"], name: "identifiers")
            guard !identifiers.isEmpty else {
                throw BridgeError("'identifiers' must contain at least one entry.")
            }
            let attributes = try optionalObject(identity["attributes"], name: "attributes") ?? [:]
            let stream = try optionalString(identity["stream"], name: "stream")
            let name = try optionalString(identity["name"], name: "name")
            let shouldSend = try optionalBoolean(identity["shouldSend"], name: "shouldSend") ?? true
            Lytics.shared.identify(
                stream: stream,
                name: name,
                identifiers: Self.codable(identifiers),
                attributes: Self.codable(attributes),
                shouldSend: shouldSend
            )
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(trackEvent:)
    func trackEvent(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            let eventName = try requiredString(argument(command, at: 0), name: "eventName")
            let properties = try optionalObject(argument(command, at: 1), name: "properties") ?? [:]
            Lytics.shared.track(name: eventName, properties: Self.codable(properties))
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(trackScreen:)
    func trackScreen(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            let screenName = try requiredString(argument(command, at: 0), name: "screenName")
            let properties = try optionalObject(argument(command, at: 1), name: "properties") ?? [:]
            Lytics.shared.screen(name: screenName, properties: Self.codable(properties))
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(setConsent:)
    func setConsent(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            let input = try objectArgument(command, at: 0)
            let consent = try requiredObject(input["consent"], name: "consent")
            let consented = try optionalBoolean(consent["consented"], name: "consent.consented")
            if consented == true {
                Lytics.shared.optIn()
            }
            Lytics.shared.consent(
                stream: try optionalString(input["stream"], name: "stream"),
                name: try optionalString(input["name"], name: "name"),
                identifiers: Self.codable(try optionalObject(input["identifiers"], name: "identifiers") ?? [:]),
                attributes: Self.codable(try optionalObject(input["attributes"], name: "attributes") ?? [:]),
                consent: Self.codable(consent),
                shouldSend: try optionalBoolean(input["shouldSend"], name: "shouldSend") ?? true
            )
            if consented == false {
                Lytics.shared.optOut()
            }
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(optIn:)
    func optIn(_ command: CDVInvokedUrlCommand) {
        runInitialized(command) {
            Lytics.shared.optIn()
        }
    }

    @objc(optOut:)
    func optOut(_ command: CDVInvokedUrlCommand) {
        runInitialized(command) {
            Lytics.shared.optOut()
        }
    }

    @objc(flush:)
    func flush(_ command: CDVInvokedUrlCommand) {
        runInitialized(command) {
            Lytics.shared.dispatch()
        }
    }

    @objc(reset:)
    func reset(_ command: CDVInvokedUrlCommand) {
        runInitialized(command) {
            Lytics.shared.reset()
        }
    }

    @objc(getProfile:)
    func getProfile(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            Task {
                do {
                    let user = try await Lytics.shared.getProfile()
                    let result = try Self.jsonObject(user)
                    sendSuccess(command, value: result)
                } catch {
                    sendError(command, error.localizedDescription)
                }
            }
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    @objc(getCurrentIdentifier:)
    func getCurrentIdentifier(_ command: CDVInvokedUrlCommand) {
        do {
            try requireInitialized()
            Task {
                do {
                    let primaryIdentityKey = Self.currentPrimaryIdentityKey()
                    let user = await Lytics.shared.user
                    let userObject = try Self.jsonObject(user)
                    guard
                        let identifiers = userObject["identifiers"] as? [String: Any],
                        let identifier = identifiers[primaryIdentityKey] as? String,
                        !identifier.isEmpty
                    else {
                        throw BridgeError("The current user has no string value for '\(primaryIdentityKey)'.")
                    }
                    sendSuccess(command, value: identifier)
                } catch {
                    sendError(command, error.localizedDescription)
                }
            }
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    private func runInitialized(_ command: CDVInvokedUrlCommand, operation: () -> Void) {
        do {
            try requireInitialized()
            operation()
            sendSuccess(command)
        } catch {
            sendError(command, error.localizedDescription)
        }
    }

    private func requireInitialized() throws {
        guard Lytics.shared.hasStarted else {
            throw BridgeError("Call Lytics.initialize() before using the SDK.")
        }
    }

    private static func currentPrimaryIdentityKey() -> String {
        lock.lock()
        defer { lock.unlock() }
        return primaryIdentityKey
    }

    // Cordova passes JSON numbers and booleans as NSNumber. AnyCodable tests `as Bool` before
    // `as NSNumber`, so 0 and 1 would be encoded as false/true without this conversion.
    private static func codable(_ object: [String: Any]) -> AnyCodable {
        AnyCodable(object.mapValues(nativeJSONValue))
    }

    private static func nativeJSONValue(_ value: Any) -> Any {
        switch value {
        case let string as String:
            return string
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue
            }
            if CFNumberIsFloatType(number as CFNumber) {
                return number.doubleValue
            }
            return number.int64Value
        case let array as [Any]:
            return array.map(nativeJSONValue)
        case let object as [String: Any]:
            return object.mapValues(nativeJSONValue)
        default:
            return value
        }
    }

    private func argument(_ command: CDVInvokedUrlCommand, at index: Int) -> Any? {
        guard index < command.arguments.count else { return nil }
        return command.arguments[index]
    }

    private func objectArgument(_ command: CDVInvokedUrlCommand, at index: Int) throws -> [String: Any] {
        try requiredObject(argument(command, at: index), name: "Argument \(index + 1)")
    }

    private func requiredObject(_ value: Any?, name: String) throws -> [String: Any] {
        guard let object = value as? [String: Any] else {
            throw BridgeError("'\(name)' must be an object.")
        }
        return object
    }

    private func optionalObject(_ value: Any?, name: String) throws -> [String: Any]? {
        guard let value, !(value is NSNull) else { return nil }
        guard let object = value as? [String: Any] else {
            throw BridgeError("'\(name)' must be an object.")
        }
        return object
    }

    private func requiredString(_ value: Any?, name: String) throws -> String {
        guard let string = value as? String, !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw BridgeError("'\(name)' must be a non-empty string.")
        }
        return string
    }

    private func optionalString(_ value: Any?, name: String) throws -> String? {
        guard let value, !(value is NSNull) else { return nil }
        guard let string = value as? String,
              !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw BridgeError("'\(name)' must be a non-empty string.")
        }
        return string
    }

    private func optionalBoolean(_ value: Any?, name: String) throws -> Bool? {
        guard let value, !(value is NSNull) else { return nil }
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
            throw BridgeError("'\(name)' must be a boolean.")
        }
        return number.boolValue
    }

    private func optionalInteger(_ value: Any?, name: String) throws -> Int? {
        guard let value, !(value is NSNull) else { return nil }
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            throw BridgeError("'\(name)' must be a non-negative integer.")
        }
        let double = number.doubleValue
        guard double.isFinite, double >= 0, double.rounded(.towardZero) == double, double < Double(Int.max) else {
            throw BridgeError("'\(name)' must be a non-negative integer.")
        }
        return Int(double)
    }

    private func optionalDouble(_ value: Any?, name: String) throws -> Double? {
        guard let value, !(value is NSNull) else { return nil }
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            throw BridgeError("'\(name)' must be a non-negative number.")
        }
        let double = number.doubleValue
        guard double.isFinite, double >= 0 else {
            throw BridgeError("'\(name)' must be a non-negative number.")
        }
        return double
    }

    private func optionalURL(_ value: Any?, name: String) throws -> URL? {
        guard let string = try optionalString(value, name: name) else { return nil }
        guard let url = URL(string: string), url.scheme == "https", url.host != nil else {
            throw BridgeError("'\(name)' must be an absolute HTTPS URL.")
        }
        return url
    }

    private func validateKeys(_ object: [String: Any], allowed: Set<String>) throws {
        if let key = object.keys.first(where: { !allowed.contains($0) }) {
            throw BridgeError("Unsupported initialization option '\(key)' on iOS.")
        }
    }

    private func sendSuccess(_ command: CDVInvokedUrlCommand, value: Any? = nil) {
        let result = CDVPluginResult(status: .ok, messageAs: value)
        commandDelegate.send(result, callbackId: command.callbackId)
    }

    private func sendError(_ command: CDVInvokedUrlCommand, _ message: String) {
        let result = CDVPluginResult(status: .error, messageAs: message)
        commandDelegate.send(result, callbackId: command.callbackId)
    }

    private static func jsonObject<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw BridgeError("The Lytics SDK returned data that could not be converted to JSON.")
        }
        return object
    }

    private static let commonOptions: Set<String> = [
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
    ]

    private static let iosOptions: Set<String> = [
        "trackApplicationLifecycleEvents"
    ]
}

private struct BridgeError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}
