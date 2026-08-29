import Foundation

/// Validates the read-only company identity attached by the FaceCheck backend.
enum CompanyIdentity {
    static func isValid(_ companyId: String?) -> Bool {
        guard let companyId else { return true }
        return companyId.range(of: #"^cmp_[A-Za-z0-9_-]{22}$"#, options: .regularExpression) != nil
    }

    static func decode<Key: CodingKey>(
        from container: KeyedDecodingContainer<Key>,
        forKey key: Key
    ) throws -> String? {
        guard let companyId = try container.decodeIfPresent(String.self, forKey: key) else {
            return nil
        }
        guard isValid(companyId) else {
            throw DecodingError.dataCorruptedError(
                forKey: key,
                in: container,
                debugDescription: "Company identity returned by the server is invalid."
            )
        }
        return companyId
    }
}
