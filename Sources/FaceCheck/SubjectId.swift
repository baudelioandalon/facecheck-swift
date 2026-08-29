import CryptoKit
import Foundation
import Security

/// Opaque biometric subject identifiers compatible with the KMP and Android SDKs.
public enum SubjectId {
    public static func generate(apiKey: String) throws -> String {
        let digest = Data(SHA256.hash(data: Data(apiKey.utf8)))
        let randomByteCount = 16
        var random = Data(count: randomByteCount)
        let status = random.withUnsafeMutableBytes { buffer in
            SecRandomCopyBytes(kSecRandomDefault, randomByteCount, buffer.baseAddress!)
        }
        guard status == errSecSuccess else {
            throw FaceCheckError(
                code: .invalidConfig,
                message: "No se pudo generar un identificador seguro para la persona."
            )
        }
        return "sub_\(base32(digest).prefix(10))_\(base64URL(random))"
    }

    static func isValid(_ subjectId: String) -> Bool {
        subjectId.range(
            of: #"^[A-Za-z][A-Za-z0-9_-]{7,127}$"#,
            options: .regularExpression
        ) != nil
    }

    private static func base32(_ data: Data) -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var output = ""
        var buffer = 0
        var bits = 0
        for byte in data {
            buffer = (buffer << 8) | Int(byte)
            bits += 8
            while bits >= 5 {
                output.append(alphabet[(buffer >> (bits - 5)) & 31])
                bits -= 5
            }
        }
        if bits > 0 { output.append(alphabet[(buffer << (5 - bits)) & 31]) }
        return output
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
