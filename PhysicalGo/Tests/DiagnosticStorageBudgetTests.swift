import Foundation
import CoreGraphics

#if DIAGNOSTIC_STORAGE_STANDALONE
// Only unrelated image-analysis context types are stubbed in the small runner.
// Actual archive allocation/locks, recorder queue, writer, manifest and files run.
struct HandOutlineTracker {struct Checkpoint:Encodable {}}
struct AutoGridDetector {struct TrackingAnchor {var calibration=[String:Int]();var fittedGrid=[String:Int]();var frame=StorageTestFrame()}}
struct StorageTestFrame {var width=1,height=1;var pixels:[UInt8]=[0]}
#endif

@main struct DiagnosticStorageBudgetTests {
    @MainActor static func main()throws {
        let fm=FileManager.default
        let root=fm.temporaryDirectory.appendingPathComponent("diagnostic-storage-budget-"+UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:root)}
        var checks=0
        func check(_ value:Bool,_ reason:String) {checks+=1;precondition(value,reason)}
        func wait(_ done:()->Bool) {
            let end=Date().addingTimeInterval(5)
            while !done() && Date()<end {RunLoop.main.run(until:Date().addingTimeInterval(0.005))}
            check(done(),"writer timed out")
        }
        func object(_ folder:URL,_ name:String="session.json")throws->[String:Any] {
            try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(name))) as! [String:Any]
        }
        let good: (URL,Bool)throws->DiagnosticStorageCapacity = {_,important in
            .init(immediateBytes:8_000_000_000,importantBytes:important ? 49_000_000_000:nil,checkedAt:123)
        }
        check(DiagnosticRecordingLimits.recordingGB.contains(200) && DiagnosticRecordingLimits.archiveGB.contains(500),"larger limits unavailable")
        let low=DiagnosticStorageCapacity(immediateBytes:1_900_000_000,importantBytes:49_000_000_000,checkedAt:123)
        do {try low.requireImmediateSpace(amount:1,reserve:2_000_000_000);check(false,"purgeable estimate bypassed immediate reserve")}
        catch {check(error.localizedDescription.contains("immediate free disk"),"wrong low-free cause")}
        try DiagnosticStorageCapacity(immediateBytes:2_000_000_100,importantBytes:nil,checkedAt:123).requireImmediateSpace(amount:100,reserve:2_000_000_000)
        check(true,"exact reserve boundary")

        let invalid=DiagnosticRecorder(root:root.appendingPathComponent("invalid-input"),capacityProbe:good)
        invalid.limitGB=Int.max
        do {try invalid.start(context:[:]);check(false,"overflowing choice accepted")}
        catch {check(invalid.canStart && !fm.fileExists(atPath:root.appendingPathComponent("invalid-input").path),"invalid configuration wrote files")}
        do {try invalid.start(context:[:],byteLimit:Int64.max);check(false,"overflowing explicit allowance accepted")}
        catch {check(invalid.canStart,"invalid explicit allowance opened writer")}

        let archive=root.appendingPathComponent("archive"),kept=archive.appendingPathComponent("Diagnostic kept")
        try fm.createDirectory(at:kept,withIntermediateDirectories:true)
        try Data().write(to:kept.appendingPathComponent("KEEP"))
        try JSONSerialization.data(withJSONObject:["schemaVersion":1,"startedAt":1,"status":"complete"]).write(to:kept.appendingPathComponent("session.json"))
        let payload=kept.appendingPathComponent("sparse-fixture")
        fm.createFile(atPath:payload.path,contents:nil)
        let file=try FileHandle(forWritingTo:payload);try file.truncate(atOffset:75_000_000);try file.close()
        let originalKept=try Data(contentsOf:kept.appendingPathComponent("session.json"))
        let store=DiagnosticArchiveStorage(roots:[archive],limit:200_000_000)
        let recorder=DiagnosticRecorder(root:archive,archiveStorage:store,capacityProbe:good)
        recorder.limitGB=1
        try recorder.start(context:["test":"granted remainder"])
        wait {recorder.grantedRecordingBytes != nil}
        let grant=recorder.grantedRecordingBytes!
        check(recorder.requestedRecordingBytes==1_000_000_000 && grant<125_000_000 && grant>120_000_000,"grant does not reflect protected bytes")
        recorder.stop();wait {recorder.canStart}
        let manifest=try object(recorder.folder!),progress=try object(recorder.folder!,"progress.json")
        check(manifest["requestedByteLimit"] as? Int64==1_000_000_000 && manifest["byteLimit"] as? Int64==grant,"selected/granted manifest mismatch")
        check(manifest["archiveByteLimit"] as? Int64==200_000_000,"effective archive cap missing")
        check(progress["grantedByteLimit"] as? Int64==grant,"advisory grant missing")
        check(recorder.storageCapacity?.importantBytes==49_000_000_000 && recorder.storageCapacity?.immediateBytes==8_000_000_000,"capacity estimates conflated")
        check(try Data(contentsOf:kept.appendingPathComponent("session.json"))==originalKept && fm.fileExists(atPath:payload.path),"kept evidence changed")

        // Updating configuration must not wait for a slow allocation callback/UI.
        let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0),finished=DispatchSemaphore(value:0)
        DispatchQueue.global().async {
            _=try! store.allocate(payload:1_000_000) {_,_ in entered.signal();release.wait();return true};finished.signal()
        }
        check(entered.wait(timeout:.now()+2) == .success,"allocation boundary missing")
        store.setLimit(300_000_000);check(store.limit==300_000_000,"future cap not updated")
        release.signal();check(finished.wait(timeout:.now()+2) == .success,"allocation did not retire")
        check(recorder.grantedRecordingBytes==grant,"changing shared cap renewed closed session grant")

        let largeRoot=root.appendingPathComponent("large-software-budget")
        let largeStore=DiagnosticArchiveStorage(roots:[largeRoot],limit:100_000_000_000)
        let large=DiagnosticRecorder(root:largeRoot,archiveStorage:largeStore,capacityProbe:good)
        large.limitGB=50
        try large.start(context:["totalArchiveByteLimit":20_000_000_000 as Int64],recordStartEvent:true);wait {large.grantedRecordingBytes != nil}
        check(large.grantedRecordingBytes==50_000_000_000,"old fixed20GB clamp survived configurable cap")
        largeStore.setLimit(20_000_000_000)
        do {_=try largeStore.allocate(payload:1_000_000) {_,_ in true};check(false,"lower cap forgot active larger reservation")}
        catch {check(large.grantedRecordingBytes==50_000_000_000,"lower cap modified running grant")}
        large.stop();wait {large.canStart}
        let largeManifest=try object(large.folder!)
        check(largeManifest["byteLimit"] as? Int64==50_000_000_000,"manifest reduced existing reservation")
        check(largeManifest["totalArchiveByteLimit"] as? Int64==100_000_000_000 && largeManifest["archiveByteLimit"] as? Int64==100_000_000_000,"legacy automatic-clip alias contradicted allocation snapshot")
        let firstLine=try String(contentsOf:large.folder!.appendingPathComponent("events.jsonl")).split(separator:"\n")[0]
        let firstEvent=try JSONSerialization.jsonObject(with:Data(firstLine.utf8)) as! [String:Any]
        check(firstEvent["totalArchiveByteLimit"] as? Int64==100_000_000_000,"capture-start event retained stale global cap")

        let disk=DiagnosticRecorder(root:root.appendingPathComponent("low-space"),capacityProbe:{_,_ in low})
        try disk.start(context:[:],recordStartEvent:true,byteLimit:4096)
        wait {disk.state == .failed}
        check(disk.status.contains("immediate free disk") && !disk.status.contains("storage limit reached"),"disk guard confused with software cap")
        let failed=try object(disk.folder!)
        check(failed["status"] as? String=="failed" && disk.savedFrames==0,"low disk failure not terminal")
        let atStart=failed["storageAtStart"] as! [String:Any]
        check(atStart["importantUsageAvailableBytes"] as? Int64==49_000_000_000,"advisory estimate omitted")

        let quota=DiagnosticRecorder(root:root.appendingPathComponent("quota"),capacityProbe:good)
        try quota.start(context:[:],byteLimit:100)
        quota.event("large",details:["data":String(repeating:"x",count:200)])
        wait {quota.state == .failed}
        check(quota.status.contains("recording storage limit reached") && quota.status.contains("selected maximum"),"software quota not explained")

        // A favorable estimate never converts actual ENOSPC into success.
        let io=DiagnosticRecorder(root:root.appendingPathComponent("write-failure"),capacityProbe:good,writeFile:{data,url in
            if url.pathExtension=="png" {throw CocoaError(.fileWriteOutOfSpace)}
            try data.write(to:url,options:.atomic)
        })
        try io.start(context:[:],byteLimit:100_000)
        let context=CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:32,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        _=io.capture(context.makeImage()!,at:1,context:[:],reference:nil,anchor:nil,anchorRevision:0)
        wait {io.state == .failed}
        check(try io.savedFrames==0 && object(io.folder!)["status"] as? String=="failed","actual out-of-space error hidden")
        check(fm.fileExists(atPath:io.folder!.appendingPathComponent("events.jsonl").path),"failure lost diagnostic journal")
        print("DiagnosticStorageBudgetTests passed \(checks) checks; temporary files and synthetic capacity only")
    }
}
