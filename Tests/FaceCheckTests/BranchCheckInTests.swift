import Foundation
import XCTest
@testable import FaceCheck

final class BranchCheckInTests: XCTestCase {

    func testConfigAcceptsBranchTokensAndDerivesMode() throws {
        let liveToken = "fc_branch_live_" + String(repeating: "A", count: 43)
        let liveConfig = try FaceCheckConfig(
            apiKey: liveToken,
            baseUrl: "https://us-central1-facecheck-mx.cloudfunctions.net"
        )
        XCTAssertTrue(liveConfig.isBranchToken)
        XCTAssertEqual(liveConfig.mode, .live)

        let testToken = "fc_branch_test_" + String(repeating: "B", count: 43)
        let testConfig = try FaceCheckConfig(
            apiKey: testToken,
            baseUrl: "http://127.0.0.1:5001"
        )
        XCTAssertTrue(testConfig.isBranchToken)
        XCTAssertEqual(testConfig.mode, .test)
    }

    func testBranchCheckInResultDecodesMatchedResponse() throws {
        let json = """
        {
          "verified": true,
          "matched": true,
          "operation": "checkin",
          "verificationId": "ver_001",
          "branchId": "br_centro",
          "branchName": "Sucursal Centro",
          "similarity": 0.94,
          "similarityPercent": 94.0,
          "units": 1,
          "completedAt": "2026-11-21T09:00:00Z"
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(BranchCheckInResult.self, from: json)
        XCTAssertTrue(decoded.verified)
        XCTAssertTrue(decoded.matched)
        XCTAssertEqual(decoded.branchName, "Sucursal Centro")
        XCTAssertEqual(decoded.units, 1)
    }
}
