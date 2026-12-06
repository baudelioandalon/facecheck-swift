import CryptoKit
import Foundation
import Testing
@testable import FaceCheckSeal

private func base64UrlEncode(_ data: Data) -> String {
    data.base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

private func signTestClaims(_ claims: LoaderSealClaims, key: Curve25519.Signing.PrivateKey) throws -> String {
    let header = base64UrlEncode(Data("{\"alg\":\"EdDSA\",\"typ\":\"JWT\",\"kid\":\"fc-seal-v1\"}".utf8))
    let payload = base64UrlEncode(try JSONEncoder().encode(claims))
    let signingInput = Data("\(header).\(payload)".utf8)
    let sig = base64UrlEncode(try key.signature(for: signingInput))
    return "\(header).\(payload).\(sig)"
}

@Test func verifiesValidEd25519SealAndRejectsInvalidOrUnpaidStates() throws {
    let privateKey = Curve25519.Signing.PrivateKey()
    let pubKeyB64 = base64UrlEncode(privateKey.publicKey.rawRepresentation)
    let now = 1_796_500_000
    let claims = LoaderSealClaims(
        iss: "https://facecheck.allentours.com",
        sub: "com.borealnetwork.clusterme",
        companyId: "allen-internal",
        billingMode: "allen_internal_exempt",
        biometricLink: "facecheck+comperson",
        allowedBindings: SealAllowedBindings(
            androidPackages: ["com.borealnetwork.clusterme"],
            iosBundles: ["com.borealnetwork.clusterme"],
            webOrigins: []
        ),
        displayMode: "double_layer",
        revocationEpoch: 1,
        iat: now,
        exp: now + 86_400
    )
    let token = try signTestClaims(claims, key: privateKey)

    let resolved = FaceCheckSealVerifier.resolveFailClosed(
        token: token,
        publicKeyBase64Url: pubKeyB64,
        expectedAppId: "com.borealnetwork.clusterme",
        bundleId: "com.borealnetwork.clusterme",
        nowEpochSec: now + 100
    )
    #expect(resolved == .verified(claims))

    let wrongBundle = FaceCheckSealVerifier.resolveFailClosed(
        token: token,
        publicKeyBase64Url: pubKeyB64,
        expectedAppId: "com.borealnetwork.clusterme",
        bundleId: "com.spoof.app",
        nowEpochSec: now + 100
    )
    #expect(wrongBundle == .hidden(reason: "bundleNotBound"))

    let expired = FaceCheckSealVerifier.resolveFailClosed(
        token: token,
        publicKeyBase64Url: pubKeyB64,
        expectedAppId: "com.borealnetwork.clusterme",
        bundleId: "com.borealnetwork.clusterme",
        nowEpochSec: now + 90_000
    )
    #expect(expired == .hidden(reason: "expired"))
}
