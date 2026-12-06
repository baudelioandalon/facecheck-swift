import CryptoKit
import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

public struct SealAllowedBindings: Codable, Equatable, Sendable {
    public let androidPackages: [String]
    public let iosBundles: [String]
    public let webOrigins: [String]

    public init(androidPackages: [String], iosBundles: [String], webOrigins: [String]) {
        self.androidPackages = androidPackages
        self.iosBundles = iosBundles
        self.webOrigins = webOrigins
    }
}

public struct LoaderSealClaims: Codable, Equatable, Sendable {
    public let iss: String
    public let sub: String
    public let companyId: String?
    public let billingMode: String
    public let biometricLink: String
    public let allowedBindings: SealAllowedBindings
    public let displayMode: String
    public let revocationEpoch: Int
    public let iat: Int
    public let exp: Int

    public init(
        iss: String,
        sub: String,
        companyId: String?,
        billingMode: String,
        biometricLink: String,
        allowedBindings: SealAllowedBindings,
        displayMode: String,
        revocationEpoch: Int,
        iat: Int,
        exp: Int
    ) {
        self.iss = iss
        self.sub = sub
        self.companyId = companyId
        self.billingMode = billingMode
        self.biometricLink = biometricLink
        self.allowedBindings = allowedBindings
        self.displayMode = displayMode
        self.revocationEpoch = revocationEpoch
        self.iat = iat
        self.exp = exp
    }
}

public enum FaceCheckSealError: Error, Equatable, Sendable {
    case malformedToken
    case unsupportedAlgorithm
    case invalidPublicKey
    case invalidSignature
    case expired
    case appIdMismatch
    case revoked
    case bundleNotBound
}

public enum FaceCheckSealState: Equatable, Sendable {
    case verified(LoaderSealClaims)
    case hidden(reason: String)
}

public enum FaceCheckSealVerifier {
    public static func base64UrlDecode(_ segment: String) -> Data? {
        var str = segment.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let remainder = str.count % 4
        if remainder > 0 {
            str += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: str)
    }

    public static func verify(
        token: String,
        publicKeyBase64Url: String,
        expectedAppId: String? = nil,
        bundleId: String? = nil,
        nowEpochSec: Int = Int(Date().timeIntervalSince1970),
        minRevocationEpoch: Int? = nil
    ) throws -> LoaderSealClaims {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { throw FaceCheckSealError.malformedToken }

        let headerStr = String(parts[0])
        let payloadStr = String(parts[1])
        let sigStr = String(parts[2])

        guard let headerData = base64UrlDecode(headerStr),
              let payloadData = base64UrlDecode(payloadStr),
              let sigData = base64UrlDecode(sigStr),
              let keyData = base64UrlDecode(publicKeyBase64Url) else {
            throw FaceCheckSealError.malformedToken
        }

        struct Header: Decodable { let alg: String? }
        guard let header = try? JSONDecoder().decode(Header.self, from: headerData),
              header.alg == "EdDSA" else {
            throw FaceCheckSealError.unsupportedAlgorithm
        }

        guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData) else {
            throw FaceCheckSealError.invalidPublicKey
        }

        let signingInput = Data("\(headerStr).\(payloadStr)".utf8)
        guard key.isValidSignature(sigData, for: signingInput) else {
            throw FaceCheckSealError.invalidSignature
        }

        guard let claims = try? JSONDecoder().decode(LoaderSealClaims.self, from: payloadData) else {
            throw FaceCheckSealError.malformedToken
        }

        if claims.exp <= nowEpochSec {
            throw FaceCheckSealError.expired
        }
        if let expectedAppId, claims.sub != expectedAppId {
            throw FaceCheckSealError.appIdMismatch
        }
        if let minRevocationEpoch, claims.revocationEpoch < minRevocationEpoch {
            throw FaceCheckSealError.revoked
        }
        if let bundleId, !claims.allowedBindings.iosBundles.contains(bundleId) {
            throw FaceCheckSealError.bundleNotBound
        }

        return claims
    }

    public static func resolveFailClosed(
        token: String?,
        publicKeyBase64Url: String,
        expectedAppId: String,
        bundleId: String? = Bundle.main.bundleIdentifier,
        nowEpochSec: Int = Int(Date().timeIntervalSince1970)
    ) -> FaceCheckSealState {
        guard let token, !token.isEmpty else {
            return .hidden(reason: "MISSING_TOKEN")
        }
        do {
            let claims = try verify(
                token: token,
                publicKeyBase64Url: publicKeyBase64Url,
                expectedAppId: expectedAppId,
                bundleId: bundleId,
                nowEpochSec: nowEpochSec
            )
            return .verified(claims)
        } catch let err as FaceCheckSealError {
            return .hidden(reason: "\(err)")
        } catch {
            return .hidden(reason: "VERIFICATION_FAILED")
        }
    }
}

#if canImport(SwiftUI)
public struct AllenMarkTriangleShape: Shape {
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let sx = rect.width / 190.0
        let sy = rect.height / 162.0
        var path = Path()
        path.move(to: CGPoint(x: 103.28 * sx, y: 0))
        path.addLine(to: CGPoint(x: 189.93 * sx, y: 161.01 * sy))
        path.addLine(to: CGPoint(x: 155.62 * sx, y: 161.09 * sy))
        path.addLine(to: CGPoint(x: 94.41 * sx, y: 44.07 * sy))
        path.addLine(to: CGPoint(x: 32.91 * sx, y: 161.09 * sy))
        path.addLine(to: CGPoint(x: 0, y: 161.01 * sy))
        path.addLine(to: CGPoint(x: 86.94 * sx, y: 0.05 * sy))
        path.closeSubpath()
        return path
    }
}

public struct PoweredByAllenSealView: View {
    private let state: FaceCheckSealState
    private let dark: Bool
    @State private var showProof = false

    public init(state: FaceCheckSealState, dark: Bool = true) {
        self.state = state
        self.dark = dark
    }

    public var body: some View {
        VStack(spacing: 6) {
            if case .verified(let claims) = state {
                Button {
                    showProof.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Verified by FaceCheck")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(dark ? Color.teal.opacity(0.22) : Color.teal.opacity(0.12))
                    .foregroundStyle(dark ? Color(red: 0.84, green: 1.0, blue: 0.96) : Color(red: 0.04, green: 0.37, blue: 0.32))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.teal.opacity(0.55), lineWidth: 1))
                }
                .buttonStyle(.plain)

                if showProof {
                    Text("\(claims.sub) · \(claims.biometricLink)")
                        .font(.system(size: 10, design: .monospaced))
                        .opacity(0.85)
                }
            }

            HStack(spacing: 6) {
                AllenMarkTriangleShape()
                    .fill(dark ? Color(red: 0.97, green: 0.95, blue: 0.91) : Color(red: 0.09, green: 0.09, blue: 0.1))
                    .frame(width: 12, height: 10)
                Text("Powered by")
                    .font(.system(size: 11, weight: .medium))
                    .opacity(0.74)
                Text("ALLEN")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(0.6)
            }
            .foregroundStyle(dark ? Color(red: 0.97, green: 0.95, blue: 0.91) : Color(red: 0.09, green: 0.09, blue: 0.1))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12), lineWidth: 1))
            .accessibilityLabel("Powered by Allen")
        }
    }
}
#endif
