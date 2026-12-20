import Foundation

@main struct CameraAuditWorkerTests {
    static func main() {
        cancelsBeforeWorkStarts()
        cancelsRunningWorkWithoutJoining()
        rejectsResultAfterDelivery()
        replacesPreviousAuthorityAndSkipsNilResult()
        releasesWorkerWhileWorkIsBlocked()
        print("PASS: five camera audit worker race tests")
    }

    private static func wait(_ semaphore: DispatchSemaphore, _ message: String) {
        precondition(semaphore.wait(timeout: .now() + 5) == .success, message)
    }

    private static func cancelsBeforeWorkStarts() {
        let queue = DispatchQueue(label: "test.camera-audit.before-start")
        let releaseQueue = DispatchSemaphore(value: 0)
        queue.async {
            wait(releaseQueue, "test never released audit queue")
        }
        let worker = CameraAuditWorker(queue: queue)

        precondition(worker.start(work: { _ -> Int? in
            preconditionFailure("cancelled audit started work")
        }, completion: { _, _ in
            preconditionFailure("cancelled audit delivered")
        }))
        worker.invalidate()
        releaseQueue.signal()
        queue.sync {}

        precondition(worker.start(work: { _ in 1 }, completion: { _, _ in }))
        queue.sync {}
    }

    private static func cancelsRunningWorkWithoutJoining() {
        let queue = DispatchQueue(label: "test.camera-audit.running")
        let worker = CameraAuditWorker(queue: queue)
        let workEntered = DispatchSemaphore(value: 0)
        let releaseWork = DispatchSemaphore(value: 0)
        let eventReturned = DispatchSemaphore(value: 0)

        precondition(worker.start(work: { token -> Int? in
            workEntered.signal()
            wait(releaseWork, "test never released blocked work")
            precondition(token.isCancelled, "work did not observe cancellation at its checkpoint")
            // An indivisible operation may still finish with a result after its
            // authority was revoked. The worker must suppress that result.
            return 1
        }, completion: { _, _ in
            preconditionFailure("invalidated running audit delivered")
        }))
        wait(workEntered, "audit did not enter work")
        DispatchQueue.global().async {
            worker.invalidate()
            eventReturned.signal()
        }
        wait(eventReturned, "invalidation waited for blocked work")
        precondition(!worker.start(work: { _ -> Int? in
            preconditionFailure("work submitted while occupied was queued")
        }, completion: { _, _ in
            preconditionFailure("rejected work delivered")
        }))
        releaseWork.signal()
        queue.sync {}

        precondition(worker.start(work: { token in
            precondition(!token.isCancelled)
            return 2
        }, completion: { token, result in
            precondition(worker.isCurrent(token))
            precondition(result == 2)
        }))
        queue.sync {}
    }

    private static func rejectsResultAfterDelivery() {
        let queue = DispatchQueue(label: "test.camera-audit.delivery")
        let owner = DispatchQueue(label: "test.camera-audit.owner")
        let worker = CameraAuditWorker(queue: queue)
        let resultOffered = DispatchSemaphore(value: 0)
        let invalidateNow = DispatchSemaphore(value: 0)
        let eventReturned = DispatchSemaphore(value: 0)
        let releaseCompletion = DispatchSemaphore(value: 0)
        let rejectionChecked = DispatchSemaphore(value: 0)

        owner.async {
            wait(invalidateNow, "test never advanced the owner event")
            worker.invalidate()
            eventReturned.signal()
        }
        precondition(worker.start(work: { _ in 7 }, completion: { token, _ in
            precondition(worker.isCurrent(token), "completion must run outside the worker lock")
            owner.async {
                precondition(!worker.isCurrent(token), "invalidated result could commit")
                rejectionChecked.signal()
            }
            resultOffered.signal()
            wait(releaseCompletion, "test never released completion")
        }))
        wait(resultOffered, "worker did not offer a current result")
        invalidateNow.signal()
        wait(eventReturned, "invalidation waited for the completion callback")
        wait(rejectionChecked, "owner did not revalidate the stale result")
        precondition(!worker.start(work: { _ -> Int? in
            preconditionFailure("new work was queued during completion")
        }, completion: { _, _ in }))
        releaseCompletion.signal()
        queue.sync {}
    }

    private static func replacesPreviousAuthorityAndSkipsNilResult() {
        let queue = DispatchQueue(label: "test.camera-audit.replace")
        let owner = DispatchQueue(label: "test.camera-audit.delayed-owner")
        let worker = CameraAuditWorker(queue: queue)
        let releaseOwner = DispatchSemaphore(value: 0)
        let rejectionChecked = DispatchSemaphore(value: 0)
        owner.async {
            wait(releaseOwner, "test never released delayed owner")
        }

        precondition(worker.start(work: { _ in 1 }, completion: { token, _ in
            precondition(worker.isCurrent(token))
            owner.async {
                precondition(token.isCancelled && !worker.isCurrent(token))
                rejectionChecked.signal()
            }
        }))
        queue.sync {}
        precondition(worker.start(work: { _ -> Int? in nil }, completion: { _, _ in
            preconditionFailure("nil result delivered")
        }))
        queue.sync {}
        releaseOwner.signal()
        wait(rejectionChecked, "replacement did not revoke the prior token")
    }

    private static func releasesWorkerWhileWorkIsBlocked() {
        let queue = DispatchQueue(label: "test.camera-audit.release")
        var worker: CameraAuditWorker? = CameraAuditWorker(queue: queue)
        weak let weakWorker = worker
        let workEntered = DispatchSemaphore(value: 0)
        let releaseWork = DispatchSemaphore(value: 0)

        precondition(worker!.start(work: { token -> Int? in
            workEntered.signal()
            wait(releaseWork, "test never released blocked work")
            precondition(token.isCancelled, "worker teardown did not cancel active work")
            return 1
        }, completion: { _, _ in
            preconditionFailure("finished work published after worker teardown")
        }))
        wait(workEntered, "audit did not enter work")
        worker = nil
        precondition(weakWorker == nil, "blocked job retained its worker")
        releaseWork.signal()
        queue.sync {}
    }
}
