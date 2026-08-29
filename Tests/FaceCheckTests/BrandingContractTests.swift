import XCTest

@testable import FaceCheck

final class BrandingContractTests: XCTestCase {
    func testLocalOverrideRecomputesOnlyPaletteAndPreservesCanonicalIdentity() throws {
        let canonical = FaceCheckBranding(
            revision: 7,
            appName: "Empresa Demo",
            primaryColor: "#0066CC",
            palette: FaceCheckBrandingPalette.derive(primaryColor: "#0066CC"),
            iconUrl: "https://storage.example.test/icon.webp",
            iconUrlExpiresAt: "2026-08-29T20:15:00.000Z",
            shortMessage: "Tu identidad segura"
        )

        let effective = canonical.applying(try FaceCheckBrandingOverride(primaryColor: "#006400"))

        XCTAssertEqual(effective.appName, "Empresa Demo")
        XCTAssertEqual(effective.revision, 7)
        XCTAssertEqual(effective.iconUrl, canonical.iconUrl)
        XCTAssertEqual(effective.shortMessage, canonical.shortMessage)
        XCTAssertEqual(effective.primaryColor, "#006400")
        XCTAssertEqual(effective.palette.surface, "#1A741A")
        XCTAssertEqual(effective.palette.outline, "#6AA56A")
    }

    func testConfigRejectsANonHexBrandingOverride() {
        XCTAssertThrowsError(try FaceCheckBrandingOverride(primaryColor: "blue")) { error in
            XCTAssertEqual((error as? FaceCheckError)?.code, .invalidConfig)
        }
    }

    func testWireContractRejectsInvalidBranding() throws {
        let tooLong = String(repeating: "a", count: 121)
        let body = """
        {
          "version":"1.0",
          "revision":1,
          "appName":"\(tooLong)",
          "primaryColor":"#0066CC",
          "palette":{
            "primary":"#0066CC",
            "onPrimary":"#FFFFFF",
            "background":"#0066CC",
            "onBackground":"#FFFFFF",
            "surface":"#1A75D1",
            "onSurface":"#FFFFFF",
            "outline":"#6AA5E1"
          },
          "iconUrl":null,
          "iconUrlExpiresAt":null,
          "shortMessage":null
        }
        """

        XCTAssertThrowsError(try JSONDecoder().decode(FaceCheckBranding.self, from: Data(body.utf8)))
    }

    func testWireContractRequiresIconURLAndExpirationTogether() throws {
        let body = """
        {
          "version":"1.0",
          "revision":1,
          "appName":"Empresa Demo",
          "primaryColor":"#0066CC",
          "palette":{
            "primary":"#0066CC",
            "onPrimary":"#FFFFFF",
            "background":"#0066CC",
            "onBackground":"#FFFFFF",
            "surface":"#1A75D1",
            "onSurface":"#FFFFFF",
            "outline":"#6AA5E1"
          },
          "iconUrl":"https://storage.example.test/icon.webp",
          "iconUrlExpiresAt":null,
          "shortMessage":null
        }
        """

        XCTAssertThrowsError(try JSONDecoder().decode(FaceCheckBranding.self, from: Data(body.utf8)))
    }
}
