import Foundation

enum MembershipRequestError: Error {
    case timedOut
}

/// 给读取和恢复请求设置等待上限；购买付款本身不使用此超时。
/// SDK 可能不响应取消，因此不能用会等待所有子任务结束的 task group。
@MainActor
enum MembershipRequest {
    /// 返回操作结果；等待超过 timeout 抛 timedOut，父任务取消时立即抛 CancellationError。
    static func run<Value: Sendable>(
        _ stage: String,
        timeout: Duration = .seconds(30),
        operation: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        let race = RequestRace<Value>()
        let started = ContinuousClock.now
        MembershipDiagnostics.record(stage, "started")
        do {
            let value = try await withTaskCancellationHandler {
                try Task.checkCancellation()
                return try await withCheckedThrowingContinuation { continuation in
                    race.continuation = continuation
                    race.operationTask = Task { @MainActor in
                        do { race.finish(.success(try await operation())) }
                        catch { race.finish(.failure(error)) }
                    }
                    race.timeoutTask = Task { @MainActor in
                        do { try await Task.sleep(for: timeout) }
                        catch { return }
                        race.finish(.failure(MembershipRequestError.timedOut))
                    }
                }
            } onCancel: {
                // MainActor 串行处理完成、取消和超时，保证 continuation 只恢复一次。
                Task { @MainActor in race.finish(.failure(CancellationError())) }
            }
            MembershipDiagnostics.record(stage, "completed elapsed=\(started.duration(to: .now))")
            return value
        } catch {
            let outcome: String
            switch error {
            case MembershipRequestError.timedOut: outcome = "timedOut"
            case is CancellationError: outcome = "cancelled"
            default: outcome = "failed"
            }
            MembershipDiagnostics.record(stage, "\(outcome) elapsed=\(started.duration(to: .now))", error: error)
            throw error
        }
    }
}

/// 超时后丢弃迟到结果；取消只是通知 SDK，不把它当作已经停止底层请求的保证。
@MainActor
private final class RequestRace<Value: Sendable> {
    var continuation: CheckedContinuation<Value, Error>?
    var operationTask: Task<Void, Never>?
    var timeoutTask: Task<Void, Never>?

    func finish(_ result: Result<Value, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        operationTask?.cancel()
        timeoutTask?.cancel()
        operationTask = nil
        timeoutTask = nil
        continuation.resume(with: result)
    }
}
