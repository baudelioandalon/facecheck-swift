import Foundation

/// The `/enroll` response body: the subject's reference face is now stored.
///
/// Enrollment is the primitive that binds a face to a subject ID, so it is
/// also the primitive an attacker would use to impersonate one. Replacing an
/// existing enrollment therefore needs both an explicit `overwrite` flag and a
/// selfie that already matches the stored template — possession of the API key
/// is not by itself authority to replace someone's reference face. The backend
/// enforces that; this type only documents it.
public struct EnrollResult: Decodable, Sendable, Equatable {

    public let enrolled: Bool
    public let subjectId: String

    /// Backend-derived company identity; nil until the account's first real payment.
    public let companyId: String?

    /// `"test"` or `"live"`, decided by the API key's prefix, not by the caller.
    public let mode: String

    /// True when this call replaced an existing reference face.
    public let overwritten: Bool

    public let faceQuality: FaceQuality?
    public let ineEnrolled: Bool
    public let ineSavedAt: String?
    public let ineQuality: FaceQuality?
    public let documentStatus: IdentityDocumentStatus
    public let identityDocument: IdentityDocumentResult?
    public let modelVersion: String?
    public let location: OperationLocation?

    /// Telemetry only, and currently always nil.
    ///
    /// The available anti-spoofing model scores ~1.0 ("attack") for every input,
    /// live faces included, so the backend records it and never gates on it. Do
    /// not build a decision on this field.
    /// See <https://facecheck.com.mx/docs/umbrales>.
    public let spoofScore: Double?

    public init(
        enrolled: Bool,
        subjectId: String,
        mode: String = "",
        overwritten: Bool = false,
        faceQuality: FaceQuality? = nil,
        ineEnrolled: Bool = false,
        ineSavedAt: String? = nil,
        ineQuality: FaceQuality? = nil,
        documentStatus: IdentityDocumentStatus = .none,
        identityDocument: IdentityDocumentResult? = nil,
        modelVersion: String? = nil,
        location: OperationLocation? = nil,
        spoofScore: Double? = nil,
        companyId: String? = nil
    ) {
        precondition(CompanyIdentity.isValid(companyId), "Company identity returned by the server is invalid.")
        self.enrolled = enrolled
        self.subjectId = subjectId
        self.companyId = companyId
        self.mode = mode
        self.overwritten = overwritten
        self.faceQuality = faceQuality
        self.ineEnrolled = ineEnrolled
        self.ineSavedAt = ineSavedAt
        self.ineQuality = ineQuality
        self.documentStatus = documentStatus
        self.identityDocument = identityDocument
        self.modelVersion = modelVersion
        self.location = location
        self.spoofScore = spoofScore
    }

    private enum CodingKeys: String, CodingKey {
        case enrolled, subjectId, companyId, mode, overwritten
        case faceQuality, ineEnrolled, ineSavedAt, ineQuality, documentStatus, identityDocument
        case modelVersion, location, spoofScore
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `enrolled` and `subjectId` are the only genuinely required fields, and
        // they must keep throwing when absent. The network layer turns that
        // throw into `.invalidResponse`; defaulting them "for robustness" would
        // hand the caller an empty EnrollResult that reads as a success.
        enrolled = try container.decode(Bool.self, forKey: .enrolled)
        subjectId = try container.decode(String.self, forKey: .subjectId)
        companyId = try CompanyIdentity.decode(from: container, forKey: .companyId)
        mode = try container.decodeIfPresent(String.self, forKey: .mode) ?? ""
        overwritten = try container.decodeIfPresent(Bool.self, forKey: .overwritten) ?? false
        faceQuality = try container.decodeIfPresent(FaceQuality.self, forKey: .faceQuality)
        ineEnrolled = try container.decodeIfPresent(Bool.self, forKey: .ineEnrolled) ?? false
        ineSavedAt = try container.decodeIfPresent(String.self, forKey: .ineSavedAt)
        ineQuality = try container.decodeIfPresent(FaceQuality.self, forKey: .ineQuality)
        documentStatus = try container.decodeIfPresent(IdentityDocumentStatus.self, forKey: .documentStatus) ?? .none
        identityDocument = try container.decodeIfPresent(IdentityDocumentResult.self, forKey: .identityDocument)
        modelVersion = try container.decodeIfPresent(String.self, forKey: .modelVersion)
        location = try container.decodeIfPresent(OperationLocation.self, forKey: .location)
        spoofScore = try container.decodeIfPresent(Double.self, forKey: .spoofScore)
    }
}
