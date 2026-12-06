import CoreGraphics
import Foundation
import ImageIO

@main @MainActor struct IncidentCameraRecordingTests {
    struct TestError: Error, CustomStringConvertible {
        let description: String
    }

    struct Run {
        let bridge: URL
        let captures: URL
        let endpoint: URL
        let id: String
        let session: String
        let pid=ProcessInfo.processInfo.processIdentifier

        init(root: URL) throws {
            id=UUID().uuidString.lowercased();session="offline-\(id)"
            bridge=root.appendingPathComponent("LaserBridge",isDirectory:true)
            captures=root.appendingPathComponent("Captures",isDirectory:true)
            endpoint=bridge.appendingPathComponent("incident-recording",isDirectory:true)
                .appendingPathComponent(id,isDirectory:true)
            try FileManager.default.createDirectory(at:endpoint,withIntermediateDirectories:true)
            try FileManager.default.createDirectory(at:captures,withIntermediateDirectories:true)
        }

        func request(duration: Int=30, pid requestedPID: Int32?=nil, now: Double=Date().timeIntervalSince1970)
        -> IncidentCameraRecording.Request {
            .init(schemaVersion:1,runId:id,sessionKey:session,appPID:requestedPID ?? pid,action:"start",
                issuedAtUnix:now,expiresAtUnix:now+Double(duration),durationSeconds:duration,byteLimit:1_000_000)
        }

        func save<Value: Encodable>(_ value: Value,as leaf: String) throws {
            try JSONEncoder().encode(value).write(to:endpoint.appendingPathComponent(leaf),options:.atomic)
        }

        func stop(pid requestedPID: Int32?=nil) throws {
            try save(IncidentCameraRecording.Stop(schemaVersion:1,runId:id,sessionKey:session,appPID:requestedPID ?? pid),
                     as:"stop.json")
        }

        var statusPath: URL {endpoint.appendingPathComponent("status.json")}
        var status: IncidentCameraRecording.Status? {
            guard let data=try? Data(contentsOf:statusPath) else {return nil}
            return try? JSONDecoder().decode(IncidentCameraRecording.Status.self,from:data)
        }

        var output: URL {captures.appendingPathComponent("Incidents").appendingPathComponent(id)}
    }

    static var checks=0
    static func check(_ okay: Bool,_ reason: String) throws {
        guard okay else {throw TestError(description:reason)}
        checks+=1
    }

    static func wait<Value>(_ description: String,_ read: ()->Value?) async throws -> Value {
        let until=ProcessInfo.processInfo.systemUptime+5
        while ProcessInfo.processInfo.systemUptime<until {
            if let value=read() {return value}
            try await Task.sleep(nanoseconds:20_000_000)
        }
        throw TestError(description:"Timed out: \(description)")
    }

    static func image(_ level: CGFloat) -> CGImage {
        let size=160
        let ctx=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(CGColor(red:0.65+level,green:0.53,blue:0.39,alpha:1))
        ctx.fill(CGRect(x:0,y:0,width:size,height:size))
        return ctx.makeImage()!
    }

    static func document(_ url: URL) throws -> [String:Any] {
        try JSONSerialization.jsonObject(with:Data(contentsOf:url)) as! [String:Any]
    }

    static func frameRows(_ folder: URL) throws -> [[String:Any]] {
        let text=try String(contentsOf:folder.appendingPathComponent("events.jsonl"),encoding:.utf8)
        return try text.split(separator:"\n").map {
            try JSONSerialization.jsonObject(with:Data($0.utf8)) as! [String:Any]
        }.filter {$0["event"] as? String == "frame"}
    }

    static func readPNG(_ row: [String:Any],in folder: URL) throws -> Data {
        let data=try Data(contentsOf:folder.appendingPathComponent(row["image"] as! String))
        guard let source=CGImageSourceCreateWithData(data as CFData,nil),
              let decoded=CGImageSourceCreateImageAtIndex(source,0,nil) else {
            throw TestError(description:"Journal PNG does not decode")
        }
        try check(decoded.width==row["width"] as? Int && decoded.height==row["height"] as? Int,
                  "Journal dimensions do not match the saved PNG")
        return data
    }

    static func live(_ root: URL,emit: Bool) async throws {
        let run=try Run(root:root)
        let incident=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures)
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.10,y:0.10625),.init(x:0.88625,y:0.10625),
            .init(x:0.88625,y:0.89375),.init(x:0.10,y:0.89375)])!
        let reference=ReferenceArchive(url:root.appendingPathComponent("synthetic-reference.plist"))
        try reference.save(image:image(0),referenceCalibration:calibration,calibration:calibration,
            cameraID:"fixture-camera",cameraName:"Synthetic fixture")
        let model=IsolatedExperimentModel.make(automaticGridDetection:false,restoreViewSettings:false,
            referenceArchive:reference,incidentRecording:incident)
        model.soundMode = .off;model.recoverySpeechEnabled=false
        model.playMode = .ai
        model.cameraID="fixture-camera"
        model.running=true;model.handleCameraStatus("Synthetic live camera",state:.live)
        model.tracksCameraMotion=false
        model.straightenBoard=false
        try check(model.referenceCalibration==calibration,"Synthetic reference was not loaded by the app")
        let sgf=model.recorder.sgf(),clock=model.recorder.clock.engine
        try check(!model.ai.laser.enabled,"Offline camera test unexpectedly enabled laser guidance")

        // Reproduce the runner's post-Popen publication to the opted-in reader.
        incident.start()
        try await Task.sleep(nanoseconds:130_000_000)
        try check(run.status==nil,"Pending request created a status or started recording")
        let startedAt=Date().timeIntervalSince1970
        let request=run.request(now:startedAt)
        try run.save(request,as:"request.json")
        let starting=try await wait("native incident writer opened") {
            run.status.flatMap {$0.state == .starting && $0.recordingFolder != nil ? $0:nil}
        }
        let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
        try check(starting.savedFrames==0,"Writer initialization manufactured recorded proof")

        func deliver(_ tone: CGFloat) async throws -> PhysicalLaserFrameBroker.Frame {
            let now=ProcessInfo.processInfo.systemUptime
            let timestamp=CameraFrameTimestamp(capturedAt:now,arrivedAt:now,source:"cameraPresentation",
                presentationSeconds:now-0.005)
            let frame=model.ai.laser.frames.frame(capturedAt:now,timestamp:timestamp,now:now,wall:Date().timeIntervalSince1970)
            model.receiveCameraFrame(image(tone),capturedAt:now,frameTimestamp:timestamp,laserFrame:frame)
            _=try await wait("journal source frame \(frame.frameID), fixture tone \(tone)") {
                guard let row=(try? frameRows(folder))?.last,let source=row["sourceFrame"] as? [String:Any],
                      source["frameID"] as? UInt64 == frame.frameID,
                      source["streamEpoch"] as? String == frame.streamEpoch.uuidString else {return nil as [String:Any]?}
                return row
            }
            return frame
        }

        let first=try await deliver(0.0)
        let anchorAt=Date().timeIntervalSince1970
        let second=try await deliver(0.05)
        let liveStatus=try await wait("two committed pictures and advancing live status") {
            run.status.flatMap {$0.state == .recording && $0.savedFrames>=2 ? $0:nil}
        }
        let liveStatusBytes=try Data(contentsOf:run.statusPath)
        let proofAtUnix=Date().timeIntervalSince1970,proofAtUptime=ProcessInfo.processInfo.systemUptime
        let firstRows=try frameRows(folder)
        try check(firstRows.count==2 && first.streamEpoch==second.streamEpoch,"Fixture capture scope changed prematurely")
        let pngs=try firstRows.map {try readPNG($0,in:folder)}
        try check(pngs[0] != pngs[1],"Distinct source pixels decoded to identical PNGs")
        for (row,frame) in zip(firstRows,[first,second]) {
            let source=row["sourceFrame"] as! [String:Any]
            try check(row["runId"] as? String==run.id && row["cameraID"] as? String=="fixture-camera",
                     "Recording lost its run or camera ownership")
            try check(source["capturedAtUptime"] as? Double==frame.capturedAtUptime &&
                      source["capturedAtUnix"] as? Double==frame.capturedAtUnix &&
                      source["arrivedAtUptime"] as? Double==frame.arrivedAtUptime &&
                      source["presentationSeconds"] as? Double==frame.presentationSeconds,
                      "Recording altered the original camera clocks")
            try check(row["imageCommittedAtUnix"] as? Double ?? 0 >= frame.capturedAtUnix &&
                      row["captureUptime"] as? Double == frame.capturedAtUptime,
                      "Writer lost its original and commit time boundaries")
        }

        // The tested app path must not fabricate broker output when guidance is off.
        let safetyPath=model.ai.laser.frames.directory.appendingPathComponent("safety.json")
        try check(!FileManager.default.fileExists(atPath:safetyPath.path),"Diagnostic-only input granted safety publication")
        if !emit {
            let photo=image(0.11)
            model.receive(photo) // Display/test picture without camera provenance.
            _=try await wait("photo analysis completion") {model.image === photo ? true:nil}
            model.receiveCameraFrame(image(0.10),capturedAt:ProcessInfo.processInfo.systemUptime-2)
            try await Task.sleep(nanoseconds:150_000_000)
            try check(try frameRows(folder).count==2,"Photo or stale delivery appeared as recorded source evidence")

            model.ai.laser.frames.resetStream()
            let replacement=try await deliver(0.1)
            let rows=try frameRows(folder)
            try check(replacement.streamEpoch != first.streamEpoch && rows.last?["frameID"] as? Int==3 &&
                      replacement.frameID==1,"Recorder and replacement broker sequences became interchangeable")
            try run.stop(pid:run.pid+1)
            try await Task.sleep(nanoseconds:150_000_000)
            try check(run.status?.state == .recording,"Wrong-PID stop retired the recorder")
        }

        try run.stop()
        let stopped=try await wait("retired recording and final flush") {
            run.status.flatMap {$0.state == .stopped ? $0:nil}
        }
        let manifest=try document(folder.appendingPathComponent("session.json"))
        try check(manifest["status"] as? String=="complete" &&
                  manifest["framesSaved"] as? Int==stopped.savedFrames &&
                  manifest["rotatedArchives"]==nil,"Final manifest or nonrotation binding is wrong")
        try check(model.recorder.sgf()==sgf && model.recorder.clock.engine==clock && model.calibration==calibration,
                  "Recording changed the game, clocks or calibration")

        if emit {
            let stoppedStatus=try Data(contentsOf:run.statusPath)
            try stoppedStatus.write(to:root.appendingPathComponent("stopped-status.json"),options:.withoutOverwriting)
            // Keep actual native status bytes at the point sampled for proof.
            // The process has stopped. Downstream gets explicit synthetic clocks.
            try liveStatusBytes.write(to:run.statusPath,options:.atomic)
            let requestObject=try document(run.endpoint.appendingPathComponent("request.json"))
            let firstRow=firstRows[0]
            let metadata: [String:Any]=["syntheticFixture":true,"bridge":run.bridge.path,
                "session":["key":run.session,"app_pid":run.pid,"started_at_unix":startedAt,
                           "capture_root":run.captures.path,"incident_recording":requestObject],
                "proofAtUnix":max(proofAtUnix,liveStatus.updatedAtUnix),"proofAtUptime":proofAtUptime,
                "anchors":[["schemaVersion":1,"runId":run.id,"sessionKey":run.session,"appPID":run.pid,
                    "event":"synthetic pre/post image bracket","atUnix":anchorAt,"cameraID":firstRow["cameraID"]!,
                    "cameraContext":firstRow["cameraContext"]!,"streamEpoch":first.streamEpoch.uuidString]]]
            let data=try JSONSerialization.data(withJSONObject:metadata,options:[.prettyPrinted,.sortedKeys])
            try data.write(to:root.appendingPathComponent("meta.json"),options:.withoutOverwriting)
            print("Native incident fixture: \(root.appendingPathComponent("meta.json").path)")
        } else {
            let originalStatus=try Data(contentsOf:run.statusPath)
            let duplicate=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures)
            duplicate.start()
            try await Task.sleep(nanoseconds:180_000_000)
            try check(try Data(contentsOf:run.statusPath)==originalStatus,
                      "Restart replay overwrote terminal status or reserved recording")
        }
    }

    static func fault(_ root: URL) async throws {
        let run=try Run(root:root)
        let record=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,
            makeRecorder:{folder in DiagnosticRecorder(root:folder,writeFile:{data,url in
                if url.lastPathComponent=="000002.png" {throw TestError(description:"Injected image write failure")}
                try data.write(to:url,options:.atomic)
            })})
        try run.save(run.request(),as:"request.json");record.start()
        let starting=try await wait("fault-test writer starting") {
            run.status.flatMap {$0.state == .starting ? $0:nil}
        }
        let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
        let epoch=UUID()
        func offer(_ id: UInt64) {
            let time=ProcessInfo.processInfo.systemUptime
            let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:epoch,frameID:id,
                capturedAtUptime:time,arrivedAtUptime:time,capturedAtUnix:Date().timeIntervalSince1970,
                timestampSource:"callback",presentationSeconds:nil)
            record.mailbox.offer(.init(image:image(0),frame:frame,cameraID:"fixture-camera",cameraContext:"fault-scope",
                evidence:.init(aligned:nil,handObstructed:true,exposureFailure:false,lightingBlocked:false),
                alignmentNeedsRecovery:false))
        }
        offer(4)
        _=try await wait("readable frame before fault") {
            run.status.flatMap {$0.state == .recording && $0.savedFrames==1 ? $0:nil}
        }
        offer(7)
        let failed=try await wait("incident failure status") {run.status.flatMap {$0.state == .failed ? $0:nil}}
        let rows=try frameRows(folder)
        try check(failed.savedFrames==1 && rows.count==1 &&
                  (rows[0]["sourceFrame"] as? [String:Any])?["frameID"] as? Int==4,
                  "Writer failure or source gap lost the prior committed frame")
        _=try readPNG(rows[0],in:folder)
        let before=try Data(contentsOf:run.statusPath)
        offer(9);try run.stop()
        try await Task.sleep(nanoseconds:150_000_000)
        try check(try Data(contentsOf:run.statusPath)==before,"Terminal writer failure was replaced")
    }

    static func rejected(_ root: URL) async throws {
        let wrong=try Run(root:root.appendingPathComponent("wrong"))
        try wrong.save(wrong.request(pid:wrong.pid+1),as:"request.json")
        let wrongOwner=IncidentCameraRecording(runId:wrong.id,bridge:wrong.bridge,captures:wrong.captures)
        wrongOwner.start()
        let stale=try Run(root:root.appendingPathComponent("stale"))
        try stale.save(stale.request(now:Date().timeIntervalSince1970-20),as:"request.json")
        let staleOwner=IncidentCameraRecording(runId:stale.id,bridge:stale.bridge,captures:stale.captures)
        staleOwner.start()
        let link=try Run(root:root.appendingPathComponent("link"))
        try link.save(link.request(),as:"other.json")
        try FileManager.default.createSymbolicLink(at:link.endpoint.appendingPathComponent("request.json"),
            withDestinationURL:link.endpoint.appendingPathComponent("other.json"))
        let linkOwner=IncidentCameraRecording(runId:link.id,bridge:link.bridge,captures:link.captures)
        linkOwner.start()
        try await Task.sleep(nanoseconds:200_000_000)
        for run in [wrong,stale,link] {
            try check(run.status==nil && !FileManager.default.fileExists(atPath:run.output.path),
                      "Wrong-PID, stale or redirected request obtained a writer")
        }
        withExtendedLifetime([wrongOwner,staleOwner,linkOwner]) {}
    }

    static func directSafety(_ root: URL) async throws {
        let run=try Run(root:root)
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures)
        try run.save(run.request(),as:"request.json");owner.start()
        _=try await wait("direct safety writer starting") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        let broker=PhysicalLaserFrameBroker(directory:run.bridge.appendingPathComponent("frames"),qualificationLoss:nil)
        let pipeline=CameraAnalysisPipeline()
        let lock=NSLock()
        var published: PhysicalLaserFrameBroker.Frame?
        var observedAfterPublication=false
        let lane=CameraSafetyLane(pipeline:pipeline,broker:broker,publish:{frame,_,_,_ in
            lock.lock();published=frame;lock.unlock()
        },observe:{image,ticket,evidence in
            lock.lock();observedAfterPublication=published==ticket.frame;lock.unlock()
            owner.mailbox.offer(.init(image:image,frame:ticket.frame,cameraID:ticket.cameraID,
                cameraContext:ticket.context,evidence:evidence,alignmentNeedsRecovery:ticket.alignmentNeedsRecovery))
        })
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
            .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let now=ProcessInfo.processInfo.systemUptime,target=image(0)
        let template=broker.frame(capturedAt:now,timestamp:nil,now:now,wall:Date().timeIntervalSince1970)
        let ticket=broker.workerTicket(frame:template,cameraID:"direct-camera",context:"direct-scope",
            reference:calibration,alignmentNeedsRecovery:false)!
        let input=CameraAnalysisPipeline.Input(target:target,calibration:calibration,threshold:0.2,
            reference:GrayFrame(image:target),referenceCalibration:calibration,straighten:false,longAxisRows:false,
            checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,trackingAnchor:nil,
            alignmentExpected:[],checkAlignment:false,trackingState:EstablishedStoneTracker(),trackingExpected:[],
            trackingContext:"offline-direct-safety",trackingManualPoints:[],trackingFresh:true,
            trackingTime:now,checkHands:false,originalCaptureUptime:now)
        lane.install(.init(input:input,revision:1,ticket:ticket))
        let captured=ProcessInfo.processInfo.systemUptime
        let frame=lane.submit(target,timestamp:.init(capturedAt:captured,arrivedAt:captured,
            source:"cameraPresentation",presentationSeconds:captured))!
        let ready=try await wait("direct safety frame journal commit") {
            run.status.flatMap {$0.state == .recording && $0.savedFrames==1 ? $0:nil}
        }
        broker.flushSafetyForTesting()
        let safety=try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,
            from:Data(contentsOf:broker.directory.appendingPathComponent("safety.json")))
        let folder=URL(fileURLWithPath:ready.recordingFolder!,isDirectory:true)
        let row=try frameRows(folder).first!,source=row["sourceFrame"] as! [String:Any]
        try check(lock.withLock {observedAfterPublication} && safety.frame==frame &&
                  source["frameID"] as? UInt64==frame.frameID &&
                  source["streamEpoch"] as? String==frame.streamEpoch.uuidString &&
                  row["cameraContext"] as? String == safety.cameraContext,
                  "Diagnostic sink overtook or changed direct camera safety provenance")
        _=try readPNG(row,in:folder)
        try run.stop()
        _=try await wait("direct recording stopped") {run.status.flatMap {$0.state == .stopped ? $0:nil}}
    }

    static func expired(_ root: URL) async throws {
        let run=try Run(root:root)
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures)
        try run.save(run.request(duration:1),as:"request.json")
        owner.start()
        _=try await wait("short recording open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        try run.save(run.request(duration:30),as:"request.json")
        let final=try await wait("original one-second capture bound") {
            run.status.flatMap {$0.state == .stopped ? $0:nil}
        }
        try check(final.savedFrames==0 && final.reason?.contains("deadline")==true,
                  "An empty recording became ready or a rewritten request prolonged its original window")
    }

    static func main() async throws {
        defer {IsolatedExperimentModel.cleanup()}
        let arguments=CommandLine.arguments
        let emit=arguments.count==3 && arguments[1]=="--emit"
        let root: URL
        if emit {
            root=URL(fileURLWithPath:arguments[2],isDirectory:true).standardizedFileURL.resolvingSymlinksInPath()
            try check(root.path.hasPrefix("/private/tmp/") && !FileManager.default.fileExists(atPath:root.path),
                      "Fixture output must be a fresh directory under /private/tmp")
        } else {
            root=FileManager.default.temporaryDirectory.appendingPathComponent("incident-test-\(UUID().uuidString)")
        }
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false)
        defer {if !emit {try? FileManager.default.removeItem(at:root)}}
        if emit {try await live(root,emit:true)}
        else {
            let runID=UUID().uuidString.lowercased()
            try check(IncidentCameraRecording.launchRunID(arguments:["PhysicalGo","--incident-recording-run",runID])==runID,
                      "Opt-in launch lost the canonical UUID")
            try check(IncidentCameraRecording.launchRunID(arguments:["PhysicalGo"])==nil &&
                      IncidentCameraRecording.launchRunID(arguments:["PhysicalGo","--incident-recording-run",runID.uppercased()])==nil,
                      "Ordinary or malformed launch enabled incident recording")
            try check(IsolatedExperimentModel.make().incidentRecording==nil,"Ordinary model allocated an incident recorder")
            try await live(root.appendingPathComponent("live"),emit:false)
            try await directSafety(root.appendingPathComponent("direct"))
            try await fault(root.appendingPathComponent("fault"))
            try await rejected(root.appendingPathComponent("rejected"))
            try await expired(root.appendingPathComponent("expired"))
        }
        print("PASS \(checks) native incident capture ownership, readback and preservation checks")
    }
}
