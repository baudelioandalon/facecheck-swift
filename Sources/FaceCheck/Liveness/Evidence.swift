import CryptoKit
import Foundation
import ImageIO

/// Canonical Active Liveness v1 image roles, in multipart order.
public enum EvidenceRole: String, Codable, Sendable, CaseIterable {
    case frontInitial = "front_initial"
    case turnFirst = "turn_first"
    case centerBetween = "center_between"
    case turnSecond = "turn_second"
    case frontFinal = "front_final"
}

public struct CapturedJPEG: Sendable, Equatable {
    public let bytes: Data
    public let width: Int
    public let height: Int

    public init(bytes: Data, width: Int, height: Int) throws {
        guard !bytes.isEmpty, width > 0, height > 0 else {
            throw FaceCheckError(code: .livenessEvidenceInvalid)
        }
        self.bytes = bytes
        self.width = width
        self.height = height
    }

    init(jpegData: Data) throws {
        guard
            !jpegData.isEmpty,
            let source = CGImageSourceCreateWithData(jpegData as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            throw FaceCheckError(
                code: .livenessEvidenceInvalid,
                message: "La cámara no produjo un JPEG válido para la evidencia."
            )
        }
        try self.init(bytes: jpegData, width: width, height: height)
    }
}

public struct CapturedEvidence: Sendable, Equatable {
    public let role: EvidenceRole
    public let jpeg: CapturedJPEG
    public let sha256: String

    public init(role: EvidenceRole, jpeg: CapturedJPEG, sha256: String? = nil) {
        self.role = role
        self.jpeg = jpeg
        self.sha256 = sha256 ?? SHA256.hash(data: jpeg.bytes).map { String(format: "%02x", $0) }.joined()
    }
}

public struct CapturedEvidenceBundle: Sendable, Equatable {
    public let images: [CapturedEvidence]

    public init(images: [CapturedEvidence]) throws {
        guard images.map(\.role) == EvidenceRole.allCases else {
            throw FaceCheckError(
                code: .livenessEvidenceInvalid,
                message: "La evidencia debe contener las cinco capturas en el orden esperado."
            )
        }
        self.images = images
    }
}
