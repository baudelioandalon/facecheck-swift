import Foundation

public enum ServerChallenge: String, Codable, Sendable, CaseIterable {
    case turnLeft = "turn_left"
    case turnRight = "turn_right"

    var challenge: Challenge {
        switch self {
        case .turnLeft: return .turnLeft
        case .turnRight: return .turnRight
        }
    }
}

public struct CapturePolicy: Codable, Sendable, Equatable {
    public let visibleSteps: Int
    public let maxEvidenceImages: Int
    public let sessionTimeoutSeconds: Int

    public init(visibleSteps: Int = 3, maxEvidenceImages: Int = 5, sessionTimeoutSeconds: Int = 120) {
        self.visibleSteps = visibleSteps
        self.maxEvidenceImages = maxEvidenceImages
        self.sessionTimeoutSeconds = sessionTimeoutSeconds
    }
}

struct LivenessSessionWire: Decodable, Sendable, Equatable {
    let sessionId: String
    let expiresAt: String
    let modelProfile: SessionModelProfile
    let protocolVersion: String
    let challengePlan: [String]
    let capturePolicy: CapturePolicy
    let documentCapturePolicy: DocumentCapturePolicy

    private enum CodingKeys: String, CodingKey {
        case sessionId, expiresAt, modelProfile, protocolVersion, challengePlan
        case capturePolicy, documentCapturePolicy
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sessionId = try container.decode(String.self, forKey: .sessionId)
        expiresAt = try container.decode(String.self, forKey: .expiresAt)
        modelProfile = try container.decode(SessionModelProfile.self, forKey: .modelProfile)
        protocolVersion = try container.decode(String.self, forKey: .protocolVersion)
        challengePlan = try container.decode([String].self, forKey: .challengePlan)
        capturePolicy = try container.decodeIfPresent(CapturePolicy.self, forKey: .capturePolicy)
            ?? CapturePolicy()
        documentCapturePolicy = try container.decodeIfPresent(
            DocumentCapturePolicy.self,
            forKey: .documentCapturePolicy
        ) ?? .faceOnly
    }
}

public struct LivenessSessionDescriptor: Sendable, Equatable {
    public let sessionId: String
    public let subjectId: String
    public let operation: String
    public let expiresAt: String
    public let modelProfile: SessionModelProfile
    public let protocolVersion: String
    public let challengePlan: [ServerChallenge]
    public let capturePolicy: CapturePolicy
    public let documentCapturePolicy: DocumentCapturePolicy

    public var modelProfileId: String { modelProfile.id }
}
