import CryptoKit
import Foundation
import Security

struct RequestEncryptionKey: Codable, Sendable, Equatable {
    let keyId: String
    let publicKeyPem: String
    let version: Int

    init(keyId: String, publicKeyPem: String, version: Int = 1) {
        self.keyId = keyId
        self.publicKeyPem = publicKeyPem
        self.version = version
    }
}

struct EncryptedEnvelope: Codable, Sendable, Equatable {
    let version: Int
    let keyId: String
    let wrappedKey: String
    let iv: String
    let ciphertext: String
    let tag: String
}

struct EncryptedJSONRequest: Codable, Sendable, Equatable {
    let keyId: String
    let encryptedPayload: EncryptedEnvelope
}

enum RequestEncryption {
    private static let aad = Data("facecheck-request-v1".utf8)

    static func encrypt(_ plaintext: Data, key: RequestEncryptionKey) throws -> EncryptedEnvelope {
        do {
            let contentKeyBytes = try secureRandomBytes(count: 32)
            let iv = try secureRandomBytes(count: 12)
            let contentKey = SymmetricKey(data: contentKeyBytes)
            let nonce = try AES.GCM.Nonce(data: iv)
            let sealed = try AES.GCM.seal(
                plaintext,
                using: contentKey,
                nonce: nonce,
                authenticating: aad
            )
            let wrappedKey = try wrap(contentKeyBytes, with: key.publicKeyPem)
            return EncryptedEnvelope(
                version: 1,
                keyId: key.keyId,
                wrappedKey: base64URL(wrappedKey),
                iv: base64URL(iv),
                ciphertext: base64URL(sealed.ciphertext),
                tag: base64URL(sealed.tag)
            )
        } catch let failure as FaceCheckError {
            throw failure
        } catch {
            throw FaceCheckError(code: .encryptedRequestInvalid, underlying: error)
        }
    }

    private static func secureRandomBytes(count: Int) throws -> Data {
        var bytes = Data(count: count)
        let status = bytes.withUnsafeMutableBytes { buffer in
            SecRandomCopyBytes(kSecRandomDefault, count, buffer.baseAddress!)
        }
        guard status == errSecSuccess else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "No se pudo generar aleatoriedad segura para proteger la solicitud."
            )
        }
        return bytes
    }

    private static func wrap(_ plaintext: Data, with publicKeyPEM: String) throws -> Data {
        let derText = publicKeyPEM
            .replacingOccurrences(of: "-----BEGIN PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END PUBLIC KEY-----", with: "")
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard let subjectPublicKeyInfo = Data(base64Encoded: derText) else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "La clave pública de cifrado no tiene un formato válido."
            )
        }

        // The control plane publishes X.509 SubjectPublicKeyInfo, while
        // SecKeyCreateWithData expects the embedded PKCS#1 RSA payload.
        let pkcs1 = try subjectPublicKeyInfoPayload(subjectPublicKeyInfo)
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPublic
        ]
        var creationError: Unmanaged<CFError>?
        guard let publicKey = SecKeyCreateWithData(
            pkcs1 as CFData,
            attributes as CFDictionary,
            &creationError
        ) else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                underlying: creationError?.takeRetainedValue()
            )
        }
        guard SecKeyIsAlgorithmSupported(publicKey, .encrypt, .rsaEncryptionOAEPSHA256) else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "La clave pública no soporta RSA-OAEP con SHA-256."
            )
        }

        var encryptionError: Unmanaged<CFError>?
        guard let encrypted = SecKeyCreateEncryptedData(
            publicKey,
            .rsaEncryptionOAEPSHA256,
            plaintext as CFData,
            &encryptionError
        ) else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                underlying: encryptionError?.takeRetainedValue()
            )
        }
        return encrypted as Data
    }

    private struct DERElement {
        let value: Data
        let next: Int
    }

    private static func subjectPublicKeyInfoPayload(_ der: Data) throws -> Data {
        let outer = try readDERElement(in: der, at: 0, expectedTag: 0x30)
        let algorithm = try readDERElement(in: outer.value, at: 0, expectedTag: 0x30)
        let bitString = try readDERElement(in: outer.value, at: algorithm.next, expectedTag: 0x03)
        guard bitString.value.first == 0 else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "La clave pública RSA no contiene un BIT STRING válido."
            )
        }
        return bitString.value.dropFirst()
    }

    private static func readDERElement(
        in data: Data,
        at start: Int,
        expectedTag: UInt8
    ) throws -> DERElement {
        guard start >= 0, start + 2 <= data.count, data[start] == expectedTag else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "La clave pública RSA no contiene DER válido."
            )
        }
        var cursor = start + 1
        let firstLength = Int(data[cursor])
        cursor += 1
        let length: Int
        if firstLength & 0x80 == 0 {
            length = firstLength
        } else {
            let count = firstLength & 0x7f
            guard (1...4).contains(count), cursor + count <= data.count else {
                throw FaceCheckError(
                    code: .encryptedRequestInvalid,
                    message: "La clave pública RSA contiene una longitud DER inválida."
                )
            }
            var parsed = 0
            for _ in 0..<count {
                parsed = (parsed << 8) | Int(data[cursor])
                cursor += 1
            }
            length = parsed
        }
        let end = cursor + length
        guard end <= data.count else {
            throw FaceCheckError(
                code: .encryptedRequestInvalid,
                message: "La clave pública RSA contiene datos DER incompletos."
            )
        }
        return DERElement(value: data.subdata(in: cursor..<end), next: end)
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
