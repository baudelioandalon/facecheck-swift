import Foundation

/// Result of a single-frame read-only branch terminal check-in (`POST /checkin`).
public struct BranchCheckInResult: Decodable, Sendable, Equatable {
    public let verified: Bool
    public let matched: Bool
    public let operation: String
    public let verificationId: String
    public let branchId: String
    public let branchName: String
    public let similarity: Double
    public let similarityPercent: Double
    public let units: Int
    public let completedAt: String
    public let reason: String?
    public let location: OperationLocation?
}

/// Metadata returned by `GET /branchBootstrap` for a paired terminal.
public struct BranchBootstrap: Decodable, Sendable, Equatable {
    public let version: String
    public let branchId: String
    public let branchName: String
    public let appId: String
    public let companyId: String?
    public let mode: String
    public let appName: String
    public let branding: FaceCheckBranding
}
