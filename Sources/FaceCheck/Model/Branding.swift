import Foundation

/// A local color override. It is applied in memory and cannot mutate tenant branding.
public struct FaceCheckBrandingOverride: Sendable, Equatable, Hashable {
    public let primaryColor: String

    public init(primaryColor: String) throws {
        guard Self.isColor(primaryColor) else {
            throw FaceCheckError(
                code: .invalidConfig,
                message: "primaryColor debe usar el formato hexadecimal #RRGGBB."
            )
        }
        self.primaryColor = primaryColor.uppercased()
    }

    private static func isColor(_ value: String) -> Bool {
        value.range(of: #"^#[0-9A-Fa-f]{6}$"#, options: .regularExpression) != nil
    }
}

public struct FaceCheckBrandingPalette: Codable, Sendable, Equatable, Hashable {
    public let primary: String
    public let onPrimary: String
    public let background: String
    public let onBackground: String
    public let surface: String
    public let onSurface: String
    public let outline: String

    public init(
        primary: String,
        onPrimary: String,
        background: String,
        onBackground: String,
        surface: String,
        onSurface: String,
        outline: String
    ) {
        self.primary = primary
        self.onPrimary = onPrimary
        self.background = background
        self.onBackground = onBackground
        self.surface = surface
        self.onSurface = onSurface
        self.outline = outline
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        primary = try container.decode(String.self, forKey: .primary)
        onPrimary = try container.decode(String.self, forKey: .onPrimary)
        background = try container.decode(String.self, forKey: .background)
        onBackground = try container.decode(String.self, forKey: .onBackground)
        surface = try container.decode(String.self, forKey: .surface)
        onSurface = try container.decode(String.self, forKey: .onSurface)
        outline = try container.decode(String.self, forKey: .outline)

        guard [primary, background, surface, outline].allSatisfy(isCanonicalBrandingColor),
              [onPrimary, onBackground, onSurface].allSatisfy({ $0 == "#FFFFFF" || $0 == "#08111F" }) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid branding palette.")
            )
        }
    }

    static func derive(primaryColor: String) -> FaceCheckBrandingPalette {
        let primary = primaryColor.uppercased()
        let onPrimary = betterText(background: primary)
        let surface = onPrimary == "#FFFFFF"
            ? mix(primary, target: "#FFFFFF", weight: 0.10)
            : mix(primary, target: "#000000", weight: 0.08)
        let onSurface = betterText(background: surface)
        return FaceCheckBrandingPalette(
            primary: primary,
            onPrimary: onPrimary,
            background: primary,
            onBackground: onPrimary,
            surface: surface,
            onSurface: onSurface,
            outline: mix(onSurface, target: surface, weight: 0.65)
        )
    }
}

/// Public, read-only identity supplied by `GET /branding`.
public struct FaceCheckBranding: Codable, Sendable, Equatable, Hashable {
    public let version: String
    public let revision: Int
    public let appName: String
    public let primaryColor: String
    public let palette: FaceCheckBrandingPalette
    public let iconUrl: String?
    public let iconUrlExpiresAt: String?
    public let shortMessage: String?

    public init(
        version: String = "1.0",
        revision: Int,
        appName: String,
        primaryColor: String,
        palette: FaceCheckBrandingPalette,
        iconUrl: String? = nil,
        iconUrlExpiresAt: String? = nil,
        shortMessage: String? = nil
    ) {
        self.version = version
        self.revision = revision
        self.appName = appName
        self.primaryColor = primaryColor
        self.palette = palette
        self.iconUrl = iconUrl
        self.iconUrlExpiresAt = iconUrlExpiresAt
        self.shortMessage = shortMessage
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(String.self, forKey: .version)
        revision = try container.decode(Int.self, forKey: .revision)
        appName = try container.decode(String.self, forKey: .appName)
        primaryColor = try container.decode(String.self, forKey: .primaryColor)
        palette = try container.decode(FaceCheckBrandingPalette.self, forKey: .palette)
        iconUrl = try container.decodeIfPresent(String.self, forKey: .iconUrl)
        iconUrlExpiresAt = try container.decodeIfPresent(String.self, forKey: .iconUrlExpiresAt)
        shortMessage = try container.decodeIfPresent(String.self, forKey: .shortMessage)

        let validAppName = !appName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && appName.unicodeScalars.count <= 120
            && hasNoBrandingControlCharacters(appName)
        let validMessage = shortMessage.map {
            !$0.isEmpty && $0.unicodeScalars.count <= 120 && hasNoBrandingControlCharacters($0)
        } ?? true
        let iconFieldsMatch = (iconUrl == nil) == (iconUrlExpiresAt == nil)
        let validIcon = iconUrl.map {
            $0.hasPrefix("https://") && $0.utf8.count >= 9 && $0.utf8.count <= 4096
        } ?? true
        let validExpiration = iconUrlExpiresAt.map(isBrandingTimestamp) ?? true

        guard version == "1.0",
              revision >= 0,
              validAppName,
              isCanonicalBrandingColor(primaryColor),
              palette.primary == primaryColor,
              palette.background == primaryColor,
              validMessage,
              iconFieldsMatch,
              validIcon,
              validExpiration else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid public branding contract.")
            )
        }
    }

    public func applying(_ override: FaceCheckBrandingOverride?) -> FaceCheckBranding {
        guard let override, override.primaryColor != primaryColor else { return self }
        return FaceCheckBranding(
            version: version,
            revision: revision,
            appName: appName,
            primaryColor: override.primaryColor,
            palette: .derive(primaryColor: override.primaryColor),
            iconUrl: iconUrl,
            iconUrlExpiresAt: iconUrlExpiresAt,
            shortMessage: shortMessage
        )
    }
}

private func isCanonicalBrandingColor(_ value: String) -> Bool {
    value.range(of: #"^#[0-9A-F]{6}$"#, options: .regularExpression) != nil
}

private func hasNoBrandingControlCharacters(_ value: String) -> Bool {
    value.unicodeScalars.allSatisfy { scalar in
        !(scalar.value <= 0x1F || (0x7F...0x9F).contains(scalar.value))
    }
}

private func isBrandingTimestamp(_ value: String) -> Bool {
    value.range(
        of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]{1,6})?Z$"#,
        options: .regularExpression
    ) != nil
}

private func parseColor(_ value: String) -> (Double, Double, Double) {
    let start = value.index(after: value.startIndex)
    let redEnd = value.index(start, offsetBy: 2)
    let greenEnd = value.index(redEnd, offsetBy: 2)
    let blueEnd = value.index(greenEnd, offsetBy: 2)
    return (
        Double(Int(value[start..<redEnd], radix: 16) ?? 0),
        Double(Int(value[redEnd..<greenEnd], radix: 16) ?? 0),
        Double(Int(value[greenEnd..<blueEnd], radix: 16) ?? 0)
    )
}

private func linearChannel(_ channel: Double) -> Double {
    let value = channel / 255
    return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
}

private func luminance(_ color: String) -> Double {
    let (red, green, blue) = parseColor(color)
    return (0.2126 * linearChannel(red)) + (0.7152 * linearChannel(green)) + (0.0722 * linearChannel(blue))
}

private func contrastRatio(_ left: String, _ right: String) -> Double {
    let leftLuminance = luminance(left)
    let rightLuminance = luminance(right)
    return (max(leftLuminance, rightLuminance) + 0.05) / (min(leftLuminance, rightLuminance) + 0.05)
}

private func betterText(background: String) -> String {
    contrastRatio(background, "#FFFFFF") >= contrastRatio(background, "#08111F")
        ? "#FFFFFF" : "#08111F"
}

private func mix(_ color: String, target: String, weight: Double) -> String {
    let source = parseColor(color)
    let destination = parseColor(target)
    let red = Int((source.0 * (1 - weight) + destination.0 * weight).rounded())
    let green = Int((source.1 * (1 - weight) + destination.1 * weight).rounded())
    let blue = Int((source.2 * (1 - weight) + destination.2 * weight).rounded())
    return String(format: "#%02X%02X%02X", red, green, blue)
}
