import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import FaceCheck

final class ActiveLivenessContractTests: XCTestCase {

    func testServerDrivenMachineCapturesTheCanonicalFiveEvidenceRoles() throws {
        let machine = try ChallengeMachine.serverDriven([.turnLeft, .turnRight], config: testConfig)

        machine.onFrame(frame(atMs: 0))
        let positionedAt = testConfig.positioningHoldMs + 100
        machine.onFrame(frame(atMs: positionedAt))
        XCTAssertEqual(machine.state.value.asCapturingEvidence, .frontInitial)

        try machine.completeEvidenceCapture(.frontInitial)
        XCTAssertEqual(machine.state.value.asChallengeActive?.challenge, .turnLeft)

        machine.onFrame(frame(atMs: positionedAt + 100, yaw: -35))
        XCTAssertEqual(machine.state.value.asCapturingEvidence, .turnFirst)
        try machine.completeEvidenceCapture(.turnFirst)

        machine.onFrame(frame(atMs: positionedAt + 200, yaw: 0))
        XCTAssertEqual(machine.state.value.asCapturingEvidence, .centerBetween)
        try machine.completeEvidenceCapture(.centerBetween)
        XCTAssertEqual(machine.state.value.asChallengeActive?.challenge, .turnRight)

        machine.onFrame(frame(atMs: positionedAt + 300, yaw: 35))
        XCTAssertEqual(machine.state.value.asCapturingEvidence, .turnSecond)
        try machine.completeEvidenceCapture(.turnSecond)

        machine.onFrame(frame(atMs: positionedAt + 400, yaw: 0))
        XCTAssertEqual(machine.state.value.asCapturingEvidence, .frontFinal)
        try machine.completeEvidenceCapture(.frontFinal)

        XCTAssertNotNil(machine.state.value.asDone)
    }

    func testActiveSessionModelsDecodeServerOwnedPolicyAndProfile() throws {
        let payload = Data(
            #"{"sessionId":"ls_12345678","expiresAt":"2026-08-29T18:30:00Z","modelProfile":{"id":"arcface-r100","displayName":"ArcFace R100","rank":1},"protocolVersion":"active-liveness-v1","challengePlan":["turn_right","turn_left"],"capturePolicy":{"visibleSteps":3,"maxEvidenceImages":5,"sessionTimeoutSeconds":120},"documentCapturePolicy":"FACE_PLUS_INE"}"#.utf8
        )

        let wire = try JSONDecoder().decode(LivenessSessionWire.self, from: payload)
        XCTAssertEqual(wire.challengePlan, ["turn_right", "turn_left"])
        XCTAssertEqual(wire.modelProfile.id, "arcface-r100")
        XCTAssertEqual(wire.documentCapturePolicy, .facePlusIne)
    }

    func testLocationAndIdentityDocumentRejectInvalidDeviceInput() throws {
        XCTAssertThrowsError(
            try LocationContext(
                latitude: 91,
                longitude: -99.13,
                accuracyMeters: 8,
                capturedAt: "2026-08-29T18:30:00Z"
            )
        )
        XCTAssertThrowsError(try IdentityDocument(front: Data(), back: Data([0x01])))
    }

    func testActiveRunnerCapturesFiveRealJPEGsInCanonicalOrder() async throws {
        let positionedAt = testConfig.positioningHoldMs + 100
        let camera = ActiveScriptedCamera(
            frames: [
                frame(atMs: 0),
                frame(atMs: positionedAt),
                frame(atMs: positionedAt + 100, yaw: -35),
                frame(atMs: positionedAt + 200),
                frame(atMs: positionedAt + 300, yaw: 35),
                frame(atMs: positionedAt + 400)
            ],
            jpeg: try makeTestJPEG()
        )
        let machine = try ChallengeMachine.serverDriven([.turnLeft, .turnRight], config: testConfig)

        let result = try await runLivenessSession(
            camera: camera,
            machine: machine,
            timeoutMs: 5_000
        )

        XCTAssertEqual(result.evidenceBundle.images.map(\.role), EvidenceRole.allCases)
        XCTAssertEqual(camera.captureCount, 5)
        XCTAssertTrue(result.evidenceBundle.images.allSatisfy { $0.jpeg.width == 2 && $0.jpeg.height == 2 })
    }
}

private final class ActiveScriptedCamera: CameraController, @unchecked Sendable {
    private let scriptedFrames: [FaceFrame]
    private let jpeg: Data
    private let lock = NSLock()
    private var captures = 0

    init(frames: [FaceFrame], jpeg: Data) {
        self.scriptedFrames = frames
        self.jpeg = jpeg
    }

    var captureCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return captures
    }

    var frames: AsyncThrowingStream<FaceFrame, any Error> {
        AsyncThrowingStream { continuation in
            let script = scriptedFrames
            Task {
                for item in script {
                    continuation.yield(item)
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                continuation.finish()
            }
        }
    }

    func captureStill() async throws -> Data {
        recordCapture()
        return jpeg
    }

    private func recordCapture() {
        lock.lock()
        captures += 1
        lock.unlock()
    }

    nonisolated func start() {}
    nonisolated func stop() {}
}

private func makeTestJPEG() throws -> Data {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard
        let context = CGContext(
            data: nil,
            width: 2,
            height: 2,
            bitsPerComponent: 8,
            bytesPerRow: 8,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ),
        let image = context.makeImage()
    else {
        throw FaceCheckError(code: .livenessEvidenceInvalid)
    }
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(
        data,
        UTType.jpeg.identifier as CFString,
        1,
        nil
    ) else {
        throw FaceCheckError(code: .livenessEvidenceInvalid)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw FaceCheckError(code: .livenessEvidenceInvalid)
    }
    return data as Data
}
