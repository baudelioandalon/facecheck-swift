import Foundation

public enum ActiveLivenessState: Sendable, Equatable {
    case ready
    case capturing(LivenessState)
    case uploading
    case processing
    case completed
    case failed(FaceCheckError)
    case cancelled
}

public class PreparedLivenessSession: @unchecked Sendable {
    public let descriptor: LivenessSessionDescriptor
    public let state = StateStream<ActiveLivenessState>(.ready)

    let api: FaceCheckAPIClient
    let config: FaceCheckConfig
    private let consumed = LockedBox(false)

    init(
        descriptor: LivenessSessionDescriptor,
        api: FaceCheckAPIClient,
        config: FaceCheckConfig
    ) {
        self.descriptor = descriptor
        self.api = api
        self.config = config
    }

    public var sessionId: String { descriptor.sessionId }
    public var subjectId: String { descriptor.subjectId }
    public var expiresAt: String { descriptor.expiresAt }
    public var modelProfile: SessionModelProfile { descriptor.modelProfile }
    public var challengePlan: [ServerChallenge] { descriptor.challengePlan }
    public var capturePolicy: CapturePolicy { descriptor.capturePolicy }
    public var documentCapturePolicy: DocumentCapturePolicy { descriptor.documentCapturePolicy }

    func capture(camera: any CameraController) async throws -> CapturedEvidenceBundle {
        let alreadyConsumed = consumed.withLock { value -> Bool in
            if value { return true }
            value = true
            return false
        }
        if alreadyConsumed {
            let error = FaceCheckError(
                code: .livenessSessionConsumed,
                message: "Esta sesión de liveness ya fue usada. Inicia un nuevo intento."
            )
            state.send(.failed(error))
            throw error
        }

        let machine = try ChallengeMachine.serverDriven(
            descriptor.challengePlan,
            config: config.liveness
        )
        let observer = Task { [state] in
            for await presentation in machine.state.values {
                state.send(.capturing(presentation))
            }
        }
        defer { observer.cancel() }

        do {
            let capture = try await runLivenessSession(
                camera: camera,
                machine: machine,
                timeoutMs: Int64(config.livenessTimeoutMs)
            )
            state.send(.uploading)
            return capture.evidenceBundle
        } catch let error as FaceCheckError {
            state.send(error.code == .cancelled ? .cancelled : .failed(error))
            throw error
        } catch is CancellationError {
            state.send(.cancelled)
            throw CancellationError()
        } catch {
            let wrapped = FaceCheckError(code: .networkError, underlying: error)
            state.send(.failed(wrapped))
            throw wrapped
        }
    }

    func completed<T>(_ result: T) -> T {
        state.send(.completed)
        return result
    }

    func failed(_ error: FaceCheckError) throws -> Never {
        state.send(.failed(error))
        throw error
    }
}

public final class EnrollmentSession: PreparedLivenessSession, @unchecked Sendable {
    public func run(
        camera: any CameraController,
        grant: String? = nil,
        overwrite: Bool = false,
        ine: Data? = nil
    ) async throws -> EnrollResult {
        let evidence = try await capture(camera: camera)
        do {
            return completed(
                try await api.enroll(
                    session: descriptor,
                    evidence: evidence,
                    grant: grant,
                    overwrite: overwrite,
                    ine: ine
                )
            )
        } catch let error as FaceCheckError {
            try failed(error)
        }
    }
}

public final class VerificationSession: PreparedLivenessSession, @unchecked Sendable {
    public func run(
        camera: any CameraController,
        compareWith: CompareWith = .enrollment
    ) async throws -> VerifyResult {
        let evidence = try await capture(camera: camera)
        do {
            return completed(
                try await api.verify(
                    session: descriptor,
                    evidence: evidence,
                    compareWith: compareWith
                )
            )
        } catch let error as FaceCheckError {
            try failed(error)
        }
    }
}
