import Foundation

/// Runs one discretionary audit at a time. Invalidating an audit releases its
/// authority immediately. A replacement can start when the old work exits.
final class CameraAuditWorker: @unchecked Sendable {
    final class Token: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false

        fileprivate init() {}

        /// Check before each expensive stage and between bounded units of work.
        var isCancelled: Bool {
            lock.withLock { cancelled }
        }

        fileprivate func cancel() {
            lock.withLock { cancelled = true }
        }
    }

    private let queue: DispatchQueue
    private let lock = NSLock()
    private var occupied = false
    private var current: Token?

    init(queue: DispatchQueue = DispatchQueue(label: "physicalgo.camera-audit", qos: .background)) {
        self.queue = queue
    }

    deinit {
        current?.cancel()
    }

    /// Returns false while another audit is still exiting. Rejected work is
    /// discarded immediately. Return nil from work to skip delivery.
    ///
    /// Completion runs on the worker queue outside the lock. Invalidation may
    /// race with delivery. Revalidate the token and the audit inputs on the
    /// caller's state owner before applying any result, with invalidation events
    /// serialized on that same owner.
    @discardableResult
    func start<Result: Sendable>(
        work: @escaping @Sendable (Token) -> Result?,
        completion: @escaping @Sendable (Token, Result) -> Void
    ) -> Bool {
        let token = lock.withLock { () -> Token? in
            guard !occupied else { return nil }
            occupied = true
            current?.cancel()
            let token = Token()
            current = token
            return token
        }
        guard let token else { return false }

        queue.async { [weak self] in
            defer { self?.finish() }
            guard self != nil, !token.isCancelled,
                  let result = work(token), self?.isCurrent(token) == true else { return }
            completion(token, result)
        }
        return true
    }

    /// Cancels outstanding authority without waiting for the worker or callback.
    func invalidate() {
        lock.withLock {
            current?.cancel()
            current = nil
        }
    }

    func isCurrent(_ token: Token) -> Bool {
        lock.withLock { current === token }
    }

    private func finish() {
        lock.withLock { occupied = false }
    }
}
