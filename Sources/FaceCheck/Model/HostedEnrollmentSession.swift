import Foundation

/// Safe contract returned by the owner's trusted backend for hosted web enrollment.
///
/// Native apps consume/share ``hostedUrl``. They never generate this bearer
/// credential or receive an owner API key/enrollment secret through this type.
public struct HostedEnrollmentSession: Decodable, Sendable, Equatable {

    public let version: String
    public let sessionId: String
    public let operation: String
    public let subjectId: String
    /// Backend-derived company identity; nil until the account's first real payment.
    public let companyId: String?
    public let mode: String
    public let hostedUrl: String
    public let expiresAt: String
    private let expiresAtDate: Date

    /// Exact URL that the host may send to `UIApplication.open` or a share sheet.
    public var shareURL: URL? { shareURL(at: Date()) }

    /// Returns the bearer URL only while the owner-generated session is valid.
    public func shareURL(at now: Date) -> URL? {
        guard now < expiresAtDate else { return nil }
        return URL(string: hostedUrl)
    }

    private enum CodingKeys: String, CodingKey {
        case version, sessionId, operation, subjectId, companyId, mode, hostedUrl, expiresAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(String.self, forKey: .version)
        sessionId = try container.decode(String.self, forKey: .sessionId)
        operation = try container.decode(String.self, forKey: .operation)
        subjectId = try container.decode(String.self, forKey: .subjectId)
        companyId = try CompanyIdentity.decode(from: container, forKey: .companyId)
        mode = try container.decode(String.self, forKey: .mode)
        hostedUrl = try container.decode(String.self, forKey: .hostedUrl)
        expiresAt = try container.decode(String.self, forKey: .expiresAt)

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standardFormatter = ISO8601DateFormatter()
        guard let parsedExpiry = fractionalFormatter.date(from: expiresAt) ?? standardFormatter.date(from: expiresAt) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid hosted enrollment expiry.")
            )
        }
        expiresAtDate = parsedExpiry

        let launchPrefix = "token=fcw_launch.\(sessionId)."
        let tokenSecret = URL(string: hostedUrl)?.fragment.map { fragment in
            fragment.hasPrefix(launchPrefix) ? String(fragment.dropFirst(launchPrefix.count)) : ""
        } ?? ""
        let tokenAlphabet = CharacterSet(
            charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
        )

        guard
            version == "1.0",
            operation == "enroll",
            mode == "test" || mode == "live",
            !subjectId.isEmpty,
            sessionId.range(
                of: #"^ws_[A-Za-z0-9_-]{20,80}$"#,
                options: .regularExpression
            ) != nil,
            let url = URL(string: hostedUrl),
            url.scheme == "https",
            url.path == "/session/\(sessionId)",
            tokenSecret.utf8.count == 43,
            tokenSecret.unicodeScalars.allSatisfy({ tokenAlphabet.contains($0) })
        else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid hosted enrollment contract.")
            )
        }
    }
}
