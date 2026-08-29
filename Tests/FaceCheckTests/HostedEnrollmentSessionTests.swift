import Foundation
import XCTest
@testable import FaceCheck

final class HostedEnrollmentSessionTests: XCTestCase {
    func testDecodesTheOwnerGeneratedSevenDayLinkContract() throws {
        let data = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"enroll","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=fcw_launch.ws_12345678901234567890.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)

        let session = try JSONDecoder().decode(HostedEnrollmentSession.self, from: data)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let beforeExpiry = try XCTUnwrap(formatter.date(from: "2026-08-27T19:00:00.000Z"))

        XCTAssertEqual(session.subjectId, "shared_person_01")
        XCTAssertEqual(session.mode, "test")
        XCTAssertEqual(session.shareURL(at: beforeExpiry)?.absoluteString, session.hostedUrl)
    }

    func testRejectsAContractThatIsNotForEnrollment() {
        let data = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"verify","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=token","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(HostedEnrollmentSession.self, from: data))
    }

    func testRejectsAMalformedOneTimeCredential() {
        let data = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"enroll","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=fcw_launch.ws_12345678901234567890.short","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(HostedEnrollmentSession.self, from: data))
    }

    func testRejectsMalformedExpirationAndSessionID() {
        let invalidDate = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"enroll","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=fcw_launch.ws_12345678901234567890.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","expiresAt":"not-a-date"}"#.utf8)
        let invalidSession = Data(#"{"version":"1.0","sessionId":"ws_short","operation":"enroll","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_short#token=fcw_launch.ws_short.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(HostedEnrollmentSession.self, from: invalidDate))
        XCTAssertThrowsError(try JSONDecoder().decode(HostedEnrollmentSession.self, from: invalidSession))
    }

    func testRefusesToShareAtTheExpirationBoundary() throws {
        let data = Data(#"{"version":"1.0","sessionId":"ws_12345678901234567890","operation":"enroll","subjectId":"shared_person_01","mode":"test","hostedUrl":"https://capture.borealnetwork.org/session/ws_12345678901234567890#token=fcw_launch.ws_12345678901234567890.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","expiresAt":"2026-08-31T19:00:00.000Z"}"#.utf8)
        let session = try JSONDecoder().decode(HostedEnrollmentSession.self, from: data)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let before = try XCTUnwrap(formatter.date(from: "2026-08-31T18:59:59.000Z"))
        let boundary = try XCTUnwrap(formatter.date(from: session.expiresAt))

        XCTAssertEqual(session.shareURL(at: before)?.absoluteString, session.hostedUrl)
        XCTAssertNil(session.shareURL(at: boundary))
    }
}
