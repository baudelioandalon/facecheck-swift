import Foundation

/// Fresh exact location captured immediately before a biometric operation.
public struct LocationContext: Codable, Sendable, Equatable {
    public let latitude: Double
    public let longitude: Double
    public let accuracyMeters: Double
    public let capturedAt: String

    public init(
        latitude: Double,
        longitude: Double,
        accuracyMeters: Double,
        capturedAt: String
    ) throws {
        guard latitude.isFinite, (-90...90).contains(latitude) else {
            throw FaceCheckError(code: .invalidConfig, message: "latitude debe estar entre -90 y 90.")
        }
        guard longitude.isFinite, (-180...180).contains(longitude) else {
            throw FaceCheckError(code: .invalidConfig, message: "longitude debe estar entre -180 y 180.")
        }
        guard accuracyMeters.isFinite, accuracyMeters > 0 else {
            throw FaceCheckError(code: .invalidConfig, message: "accuracyMeters debe ser positiva.")
        }
        guard ISO8601DateFormatter().date(from: capturedAt) != nil else {
            throw FaceCheckError(code: .invalidConfig, message: "capturedAt debe ser ISO-8601.")
        }
        self.latitude = latitude
        self.longitude = longitude
        self.accuracyMeters = accuracyMeters
        self.capturedAt = capturedAt
    }

    public init(
        latitude: Double,
        longitude: Double,
        accuracyMeters: Double,
        capturedAt: Date = Date()
    ) throws {
        try self.init(
            latitude: latitude,
            longitude: longitude,
            accuracyMeters: accuracyMeters,
            capturedAt: ISO8601DateFormatter().string(from: capturedAt)
        )
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            latitude: container.decode(Double.self, forKey: .latitude),
            longitude: container.decode(Double.self, forKey: .longitude),
            accuracyMeters: container.decode(Double.self, forKey: .accuracyMeters),
            capturedAt: container.decode(String.self, forKey: .capturedAt)
        )
    }
}

/// Host seam. Implementations request permission before returning a fresh fix.
public protocol LocationContextProvider: Sendable {
    func currentLocation() async throws -> LocationContext
}
