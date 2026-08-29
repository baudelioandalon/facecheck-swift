import Foundation

/// Public non-sensitive description of a backend recognition profile.
public struct ModelProfileSummary: Decodable, Sendable, Equatable {
    public let id: String
    public let rank: Int
    public let displayName: String
    public let availability: String
    public let badge: String?
    public let recognizerArtifactBytes: Int64
    public let passivePadArtifactBytes: Int64?
    public let totalArtifactBytes: Int64

    private enum CodingKeys: String, CodingKey {
        case id, rank, displayName, availability, badge
        case recognizerArtifactBytes = "artifactBytes"
        case passivePadArtifactBytes, totalArtifactBytes
    }

    public var sizeLabel: String {
        var pieces = ["Reconocimiento \(Self.decimalMB(recognizerArtifactBytes))"]
        if let passivePadArtifactBytes {
            pieces.append("Anti-spoof \(Self.decimalMB(passivePadArtifactBytes))")
        }
        pieces.append("Total backend \(Self.decimalMB(totalArtifactBytes))")
        return pieces.joined(separator: " · ")
    }

    private static func decimalMB(_ bytes: Int64) -> String {
        String(format: "%.1f MB", Double(bytes) / 1_000_000)
    }
}

public struct ModelProfileCatalog: Decodable, Sendable, Equatable {
    public let defaultProfileId: String?
    public let profiles: [ModelProfileSummary]

    public var defaultProfile: ModelProfileSummary? {
        guard let defaultProfileId else { return nil }
        return profiles.first { $0.id == defaultProfileId }
    }

    public func requireDefault() throws -> ModelProfileSummary {
        guard let defaultProfile else {
            throw FaceCheckError(
                code: .modelProfileUnavailable,
                message: "El servicio no devolvió un modelo de enrolamiento disponible."
            )
        }
        return defaultProfile
    }
}

/// Recognition profile pinned to a server-owned active-liveness session.
public struct SessionModelProfile: Codable, Sendable, Equatable {
    public let id: String
    public let displayName: String
    public let rank: Int
}
