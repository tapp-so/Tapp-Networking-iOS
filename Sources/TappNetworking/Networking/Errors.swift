import Foundation

public enum TappServiceError: Error {
    case invalidRequest
    case invalidURL
    case invalidData
    case invalidID
    case unauthorized
    case unprocessableEntity
    case noNetwork
    case notFound
}

public struct ServerError: Error, Codable, Equatable {
    public let error: Bool
    public let reason: String

    public init(error: Bool, reason: String) {
        self.error = error
        self.reason = reason
    }

    public enum ErrorType: String {
        case other
    }

    public var type: ErrorType {
        return ErrorType(rawValue: reason) ?? .other
    }
}

/// The Tapp API answered with an HTTP status outside 200-299.
public struct HTTPStatusError: Error, Equatable {
    public let statusCode: Int
    /// The `message` field of the response body, when the body has one.
    public let message: String?

    public init(statusCode: Int, message: String?) {
        self.statusCode = statusCode
        self.message = message
    }

    /// Returns `nil` when the response is not an HTTP response or its status is 200-299.
    public init?(response: URLResponse?, data: Data?) {
        guard let statusCode = (response as? HTTPURLResponse)?.statusCode,
              !(200...299).contains(statusCode) else {
            return nil
        }

        var message: String?
        if let data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            message = (json["message"] as? String) ?? (json["reason"] as? String)
        }

        self.init(statusCode: statusCode, message: message)
    }

    public var isUnauthorized: Bool {
        return statusCode == 401 || statusCode == 403
    }
}

extension HTTPStatusError: LocalizedError {
    public var errorDescription: String? {
        let detail = message.map { ": \($0)" } ?? ""
        if isUnauthorized {
            return "Tapp rejected the credentials (HTTP \(statusCode)\(detail)). Check the auth token and the Tapp token, and that the configured environment matches the Tapp account they belong to."
        }
        return "The Tapp API request failed with HTTP \(statusCode)\(detail)."
    }
}

extension TappServiceError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidRequest: return "The Tapp request could not be built."
        case .invalidURL: return "The URL is not a valid Tapp URL."
        case .invalidData: return "Required Tapp data is missing. Check that Tapp.start(config:delegate:) was called with a bundle identifier and both tokens."
        case .invalidID: return "The identifier is invalid."
        case .unauthorized: return "No Tapp configuration is stored. Call Tapp.start(config:delegate:) first."
        case .unprocessableEntity: return "The URL is not a Tapp URL for this configuration."
        case .noNetwork: return "No network connection."
        case .notFound: return "No Tapp link data was found."
        }
    }
}

extension ServerError: LocalizedError {
    public var errorDescription: String? {
        return "Tapp API error: \(reason)"
    }
}
