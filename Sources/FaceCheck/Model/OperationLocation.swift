import Foundation

/// Location captured by the operation that produced a FaceCheck result.
///
/// The backend owns `mapsUrl`; SDK consumers should open it directly instead of
/// reconstructing provider-specific map URLs.
public struct OperationLocation: Decodable, Sendable, Equatable {

    public let latitude: Double
    public let longitude: Double
    public let accuracyMeters: Double
    public let capturedAt: String?
    public let source: String
    public let mapsUrl: String

    public init(
        latitude: Double,
        longitude: Double,
        accuracyMeters: Double,
        capturedAt: String? = nil,
        source: String = "unknown",
        mapsUrl: String = ""
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracyMeters = accuracyMeters
        self.capturedAt = capturedAt
        self.source = source
        self.mapsUrl = mapsUrl
    }
}
