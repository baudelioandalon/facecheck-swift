import Foundation

/// How much document capture the host requests for a server-owned session.
public enum DocumentCapturePolicy: String, Codable, Sendable, CaseIterable {
    case faceOnly = "FACE_ONLY"
    case facePlusIne = "FACE_PLUS_INE"
}

/// Lifecycle state returned for the two-sided identity document.
public enum IdentityDocumentStatus: String, Codable, Sendable, CaseIterable {
    case none
    case legacyFrontOnly = "legacy_front_only"
    case complete
    case processingFailed = "processing_failed"
}

/// The two JPEG sides of an INE. Both are mandatory for a complete attachment.
public struct IdentityDocument: Sendable, Equatable {
    public let front: Data
    public let back: Data

    public init(front: Data, back: Data) throws {
        guard !front.isEmpty, !back.isEmpty else {
            throw FaceCheckError(
                code: .emptyFile,
                message: "Debes capturar el frente y el reverso de la INE."
            )
        }
        self.front = front
        self.back = back
    }
}

/// Immediate face-to-INE-front validation, before the reverse side is captured.
public struct IneFrontValidationResult: Decodable, Sendable, Equatable {
    public let subjectId: String
    public let matched: Bool
    public let matchScore: Double
    public let similarityPercent: Double
    public let validatedBy: String
    public let validatedAt: String
    public let modelProfileId: String
    public let embeddingSchemaId: String
}
