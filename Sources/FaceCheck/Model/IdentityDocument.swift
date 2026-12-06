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

/// Current and historical INE layouts accepted by the server-side document pipeline.
public enum IneModel: String, Codable, Sendable, CaseIterable {
    case e = "E"
    case f = "F"
    case g = "G"
    case h = "H"
    case i = "I"
    case j = "J"
    case unknown
}

public enum IdentityDocumentSide: String, Codable, Sendable, CaseIterable {
    case front
    case back
}

public enum IdentityDocumentResultStatus: String, Codable, Sendable, CaseIterable {
    case complete
}

public enum IdentityDocumentWarning: String, Codable, Sendable, CaseIterable {
    case modelUncertain = "INE_MODEL_UNCERTAIN"
    case ocrPartial = "INE_OCR_PARTIAL"
    case signatureNotFound = "INE_SIGNATURE_NOT_FOUND"
}

/// One OCR value accepted by the backend after format and confidence validation.
public struct IdentityDocumentField: Codable, Sendable, Equatable {
    public let value: String
    public let confidence: Double
    public let side: IdentityDocumentSide
    public let valid: Bool
}

/// Stable OCR surface. Missing or low-confidence values remain nil.
public struct IdentityDocumentOCR: Codable, Sendable, Equatable {
    public let curp: IdentityDocumentField?
    public let cic: IdentityDocumentField?
    public let claveElector: IdentityDocumentField?
    public let nombre: IdentityDocumentField?
    public let fechaNacimiento: IdentityDocumentField?
    public let sexo: IdentityDocumentField?
    public let domicilio: IdentityDocumentField?
    public let seccion: IdentityDocumentField?
    public let vigencia: IdentityDocumentField?
}

/// Safe document result. No image bytes, object paths, signed URLs or embeddings are exposed.
public struct IdentityDocumentResult: Codable, Sendable, Equatable {
    public let version: Int
    public let status: IdentityDocumentResultStatus
    public let model: IneModel
    public let modelConfidence: Double?
    public let faceSimilarity: Double
    public let ocr: IdentityDocumentOCR
    public let signatureAvailable: Bool
    public let warnings: [IdentityDocumentWarning]
    public let validatedAt: String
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
