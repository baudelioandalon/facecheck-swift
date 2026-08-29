import Foundation
import XCTest
@testable import FaceCheck

final class MobileCompanyContractTests: XCTestCase {
    func testCompanyIdentityIsAdditiveAndNullableInSafeResults() throws {
        let omitted = try JSONDecoder().decode(
            EnrollResult.self,
            from: Data(#"{"enrolled":true,"subjectId":"shared_person_01"}"#.utf8)
        )
        let explicitNull = try JSONDecoder().decode(
            VerifyResult.self,
            from: Data(#"{"verified":true,"companyId":null}"#.utf8)
        )
        let valid = try JSONDecoder().decode(
            EnrollResult.self,
            from: Data(#"{"enrolled":true,"subjectId":"shared_person_01","companyId":"cmp_AAAAAAAAAAAAAAAAAAAAAA"}"#.utf8)
        )

        XCTAssertNil(omitted.companyId)
        XCTAssertNil(explicitNull.companyId)
        XCTAssertEqual(valid.companyId, "cmp_AAAAAAAAAAAAAAAAAAAAAA")
    }

    func testHostedEnrollmentCarriesTheSameOptionalServerOwnedCompany() throws {
        let data = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"enroll","subjectId":"shared_person_01","companyId":"cmp_AAAAAAAAAAAAAAAAAAAAAA","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=fcw_launch.ws_12345678901234567890.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)
        let session = try JSONDecoder().decode(HostedEnrollmentSession.self, from: data)
        XCTAssertEqual(session.companyId, "cmp_AAAAAAAAAAAAAAAAAAAAAA")
    }

    func testMalformedNonNullCompanyIdentityRejectsTheResponse() {
        XCTAssertThrowsError(try JSONDecoder().decode(
            EnrollResult.self,
            from: Data(#"{"enrolled":true,"subjectId":"shared_person_01","companyId":"editable-company"}"#.utf8)
        ))
        XCTAssertThrowsError(try JSONDecoder().decode(
            VerifyResult.self,
            from: Data(#"{"verified":true,"companyId":"cmp_short"}"#.utf8)
        ))
    }

    func testMapsEveryCompanyLifecycleFailureAsNonRetryable() {
        let expected = [
            "COMPANY_NOT_ASSIGNED",
            "COMPANY_NOT_FOUND",
            "COMPANY_ACCESS_DENIED",
            "COMPANY_MIGRATION_IN_PROGRESS",
            "COMPANY_SERVICE_ENDED",
            "COMPANY_DELETE_NOT_APPROVED",
            "COMPANY_DELETING",
            "COMPANY_DELETION_FAILED",
        ]
        for wire in expected {
            let code = FaceCheckErrorCode.fromWire(wire)
            XCTAssertEqual(code.rawValue, wire)
            XCTAssertFalse(code.isRetryable)
        }
    }
}
