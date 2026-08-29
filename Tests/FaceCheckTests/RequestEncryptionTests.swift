import CryptoKit
import Foundation
import Security
import XCTest

@testable import FaceCheck

final class RequestEncryptionTests: XCTestCase {
    func testProductionEnvelopeRoundTripsWithRSAOAEPAndAESGCM() throws {
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits: 2048
        ]
        var creationError: Unmanaged<CFError>?
        let privateKey = try XCTUnwrap(
            SecKeyCreateRandomKey(attributes as CFDictionary, &creationError),
            "\(String(describing: creationError?.takeRetainedValue()))"
        )
        let publicKey = try XCTUnwrap(SecKeyCopyPublicKey(privateKey))
        var exportError: Unmanaged<CFError>?
        let pkcs1 = try XCTUnwrap(
            SecKeyCopyExternalRepresentation(publicKey, &exportError) as Data?,
            "\(String(describing: exportError?.takeRetainedValue()))"
        )
        let pem = spkiPEM(fromPKCS1: pkcs1)
        let plaintext = Data("biometric-payload".utf8)

        let envelope = try RequestEncryption.encrypt(
            plaintext,
            key: RequestEncryptionKey(keyId: "key-live-1", publicKeyPem: pem)
        )

        var unwrapError: Unmanaged<CFError>?
        let contentKey = try XCTUnwrap(
            SecKeyCreateDecryptedData(
                privateKey,
                .rsaEncryptionOAEPSHA256,
                try decodeBase64URL(envelope.wrappedKey) as CFData,
                &unwrapError
            ) as Data?,
            "\(String(describing: unwrapError?.takeRetainedValue()))"
        )
        let sealed = try AES.GCM.SealedBox(
            nonce: AES.GCM.Nonce(data: try decodeBase64URL(envelope.iv)),
            ciphertext: try decodeBase64URL(envelope.ciphertext),
            tag: try decodeBase64URL(envelope.tag)
        )
        let opened = try AES.GCM.open(
            sealed,
            using: SymmetricKey(data: contentKey),
            authenticating: Data("facecheck-request-v1".utf8)
        )

        XCTAssertEqual(opened, plaintext)
        XCTAssertEqual(envelope.keyId, "key-live-1")
        XCTAssertEqual(envelope.version, 1)
    }
}

private func spkiPEM(fromPKCS1 pkcs1: Data) -> String {
    let rsaAlgorithm = Data([0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86,
                             0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00])
    let bitString = der(tag: 0x03, value: Data([0x00]) + pkcs1)
    let spki = der(tag: 0x30, value: rsaAlgorithm + bitString)
    let base64 = spki.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
    return "-----BEGIN PUBLIC KEY-----\n\(base64)-----END PUBLIC KEY-----"
}

private func der(tag: UInt8, value: Data) -> Data {
    Data([tag]) + derLength(value.count) + value
}

private func derLength(_ length: Int) -> Data {
    if length < 0x80 { return Data([UInt8(length)]) }
    var value = length
    var bytes: [UInt8] = []
    while value > 0 {
        bytes.insert(UInt8(value & 0xff), at: 0)
        value >>= 8
    }
    return Data([0x80 | UInt8(bytes.count)] + bytes)
}

private func decodeBase64URL(_ raw: String) throws -> Data {
    var base64 = raw.replacingOccurrences(of: "-", with: "+")
        .replacingOccurrences(of: "_", with: "/")
    base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
    guard let decoded = Data(base64Encoded: base64) else {
        throw FaceCheckError(code: .encryptedRequestInvalid)
    }
    return decoded
}
