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

        init(root: URL,externalCaptureRoot: URL?=nil,volumeRequirement: CaptureFolders.VolumeRequirement?=nil) throws {
            id=UUID().uuidString.lowercased();session="offline-\(id)"
            bridge=root.appendingPathComponent("LaserBridge",isDirectory:true)
            captures=externalCaptureRoot ?? root.appendingPathComponent("Captures",isDirectory:true)
            endpoint=bridge.appendingPathComponent("incident-recording",isDirectory:true)
                .appendingPathComponent(id,isDirectory:true)
            try FileManager.default.createDirectory(at:endpoint,withIntermediateDirectories:true)
            if externalCaptureRoot != nil {
                guard let volumeRequirement,volumeRequirement.applies(to:captures),
                      captures.deletingLastPathComponent().path==volumeRequirement.root.path,
                      !FileManager.default.fileExists(atPath:captures.path) else {
                    throw TestError(description:"Volume fixture requires a fresh direct child of the existing signed capture root")
                }
                try CaptureFolders.prepareDirectory(captures,volumeRequirement:volumeRequirement)
            } else {try FileManager.default.createDirectory(at:captures,withIntermediateDirectories:true)}
        }

        func request(duration: Int=30, pid requestedPID: Int32?=nil, now: Double=Date().timeIntervalSince1970,
                     byteLimit: Int64=1_000_000,profile: String?=nil,expiresAfter: Double?=nil)
        -> IncidentCameraRecording.Request {
            .init(schemaVersion:1,runId:id,sessionKey:session,appPID:requestedPID ?? pid,action:"start",
                issuedAtUnix:now,expiresAtUnix:now+(expiresAfter ?? Double(duration)),durationSeconds:duration,
                byteLimit:byteLimit,recordingProfile:profile)
        }

        func visibilityRequest(now: Double=Date().timeIntervalSince1970) -> IncidentCameraRecording.Request {
            request(duration:420,now:now,byteLimit:10_000_000_000,profile:stationaryProfile)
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

    nonisolated static let stationaryProfile="stationary_visibility_full_rate_v2"
    nonisolated static let historicalStationaryProfile="stationary_visibility_full_rate_v1"
    nonisolated static let longStationaryProfile="stationary_visibility_full_rate_v3"

    static var checks=0
    static func check(_ okay: Bool,_ reason: String) throws {
        guard okay else {throw TestError(description:reason)}
        checks+=1
    }

    static func wait<Value>(_ description: String,interval: UInt64=20_000_000,timeout: Double=5,_ read: ()->Value?) async throws -> Value {
        let until=ProcessInfo.processInfo.systemUptime+timeout
        while ProcessInfo.processInfo.systemUptime<until {
            if let value=read() {return value}
            try await Task.sleep(nanoseconds:interval)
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

    static func live(_ root: URL,emit: Bool,fullRate: Bool=false,externalCaptureRoot: URL?=nil,
                     volumeRequirement: CaptureFolders.VolumeRequirement?=nil) async throws {
        let run=try Run(root:root,externalCaptureRoot:externalCaptureRoot,volumeRequirement:volumeRequirement)
        let incident=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,
            volumeRequirement:volumeRequirement,makeRecorder:{folder in
                if fullRate && externalCaptureRoot==nil {return DiagnosticRecorder(root:folder,capacityProbe:{_,_ in ampleCapacity()})}
                return DiagnosticRecorder(root:folder,volumeRequirement:volumeRequirement)
            })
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
        let request=fullRate ? run.visibilityRequest(now:startedAt) : run.request(now:startedAt)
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
        let writerFiles=["session.json","progress.json","events.jsonl"]
        let liveWriterBytes=try emit ? writerFiles.map {try Data(contentsOf:folder.appendingPathComponent($0))}:[]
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
        if fullRate {try checkProfile(folder:folder,status:stopped)}
        else {try check(stopped.recordingProfile==nil && liveStatus.grantedByteLimit==nil &&
                        manifest["recordingProfile"]==nil,"Legacy recording unexpectedly acquired the new storage profile")}
        try check(model.recorder.sgf()==sgf && model.recorder.clock.engine==clock && model.calibration==calibration,
                  "Recording changed the game, clocks or calibration")

        if emit {
            let stoppedStatus=try Data(contentsOf:run.statusPath)
            try stoppedStatus.write(to:root.appendingPathComponent("stopped-status.json"),options:.withoutOverwriting)
            try liveStatusBytes.write(to:root.appendingPathComponent("live-status.json"),options:.withoutOverwriting)
            for (leaf,liveBytes) in zip(writerFiles,liveWriterBytes) {
                let path=folder.appendingPathComponent(leaf)
                try Data(contentsOf:path).write(to:root.appendingPathComponent("stopped-"+leaf),options:.withoutOverwriting)
                try liveBytes.write(to:root.appendingPathComponent("live-"+leaf),options:.withoutOverwriting)
                if externalCaptureRoot==nil {try liveBytes.write(to:path,options:.atomic)}
            }
            // Restore the actual live checkpoint only on the disposable Python
            // fixture. The real-volume qualification keeps terminal files in place.
            if externalCaptureRoot==nil {try liveStatusBytes.write(to:run.statusPath,options:.atomic)}
            let requestObject=try document(run.endpoint.appendingPathComponent("request.json"))
            let firstRow=firstRows[0]
            var session:[String:Any]=["key":run.session,"app_pid":run.pid,"started_at_unix":startedAt,
                "capture_root":run.captures.path,"incident_recording":requestObject]
            if fullRate {
                session["incident_mode"]="visible_on_off"
                session["incident_recording_profile"]=stationaryProfile
            }
            let metadata: [String:Any]=["syntheticFixture":true,"bridge":run.bridge.path,
                "session":session,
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

    static func qualifiedCapacityRequest(_ run: Run) throws {
        let issued=1_000.0
        let profiles: [(String,Int64,Int)] = [(historicalStationaryProfile,40_000_000_000,420),
                                             (stationaryProfile,10_000_000_000,420),
                                             (longStationaryProfile,10_000_000_000,720)]
        for (profile,byteLimit,duration) in profiles {
            let request=run.request(duration:duration,now:issued,byteLimit:byteLimit,profile:profile)
            let decoded=try JSONDecoder().decode(IncidentCameraRecording.Request.self,
                from:JSONEncoder().encode(request))
            try check(decoded.remaining(runId:run.id,appPID:run.pid,now:issued)==Double(duration),
                      "Native admission refused the exact full-rate request for \(profile)")
        }
        for (profile,duration,byteLimit,expiryDelta) in [
            (nil,720,4_000_000_000 as Int64,720.0),
            (stationaryProfile,720,10_000_000_000,720.0),
            (longStationaryProfile,420,10_000_000_000,420.0),
            (longStationaryProfile,720,40_000_000_000,720.0),
            (longStationaryProfile,720,10_000_000_000,719.9),
        ] {
            let request=run.request(duration:duration,now:issued,byteLimit:byteLimit,profile:profile,expiresAfter:expiryDelta)
            try check(request.remaining(runId:run.id,appPID:run.pid,now:issued)==nil,
                      "The long profile exceeded or changed its original exact request bounds")
        }
        try check(run.request(duration:600,now:issued,byteLimit:4_000_000_000)
            .remaining(runId:run.id,appPID:run.pid,now:issued)==600,
            "The previous default duration and byte ceilings changed")
        try check(run.request(duration:420,now:issued,byteLimit:4_000_000_001)
            .remaining(runId:run.id,appPID:run.pid,now:issued)==nil,
            "An unprofiled request exceeded the previous 4 GB ceiling")
    }

    nonisolated static func ampleCapacity(bytes: Int64?=12_000_000_000) -> DiagnosticStorageCapacity {
        .init(immediateBytes:bytes,importantBytes:80_000_000_000,checkedAt:Date().timeIntervalSince1970)
    }

    static func checkProfile(folder: URL,status: IncidentCameraRecording.Status,
                             profile: String=stationaryProfile,byteLimit: Int64=10_000_000_000,
                             duration: Int=420) throws {
        try check(status.recordingProfile==profile && status.durationSeconds==duration &&
                  status.requestedByteLimit==byteLimit && status.grantedByteLimit==byteLimit &&
                  status.reserveBytes==2_000_000_000,"Native status omitted the accepted profile or actual grant")
        for leaf in ["session.json","progress.json"] {
            let data=try Data(contentsOf:folder.appendingPathComponent(leaf))
            let value=try JSONSerialization.jsonObject(with:data) as! [String:Any]
            try check(data.count<=16*1024 && value["recordingProfile"] as? String==profile &&
                      value["durationSeconds"] as? Int==duration && value["requestedByteLimit"] as? Int64==byteLimit &&
                      value["grantedByteLimit"] as? Int64==byteLimit && value["reserveBytes"] as? Int64==2_000_000_000,
                      "\(leaf) exceeded its bound or omitted the accepted profile and actual grant")
        }
    }

    final class SimulatedClock {
        var elapsed=0.0
        var uptime: Double {100+elapsed}
        var wall: Double {1_000+elapsed}
        var source: IncidentCameraRecording.Clock {.init(uptime:{self.uptime},wallTime:{self.wall})}
    }

    final class VirtualImages {
        private let lock=NSLock()
        private var imageSizes=[Int]()
        private var remainingBytes:Int64?

        init(availableBytes: Int64=12_000_000_000) {remainingBytes=availableBytes}

        var sizes: [Int] {lock.withLock {imageSizes}}
        func capacity(_ folder: URL,_ important: Bool) -> DiagnosticStorageCapacity {
            lock.withLock {ampleCapacity(bytes:remainingBytes)}
        }
        func setRemaining(_ bytes: Int64?) {lock.withLock {remainingBytes=bytes}}
        func write(_ data: Data,_ path: URL) throws {
            guard path.pathExtension=="png" else {try data.write(to:path,options:.atomic);return}
            lock.withLock {
                imageSizes.append(data.count)
                remainingBytes=remainingBytes.map {$0-Int64(data.count)}
            }
        }
    }

    static func offer(_ owner: IncidentCameraRecording,image: CGImage,frameID: Int,epoch: UUID,
                      clock: SimulatedClock,context: String="stationary-scope",source: String="cameraPresentation") {
        let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:epoch,frameID:UInt64(frameID),
            capturedAtUptime:clock.uptime,arrivedAtUptime:clock.uptime,capturedAtUnix:clock.wall,
            timestampSource:source,presentationSeconds:clock.uptime-0.005)
        owner.mailbox.offer(.init(image:image,frame:frame,cameraID:"fixture-camera",cameraContext:context,
            evidence:.init(aligned:nil,handObstructed:false,exposureFailure:false,lightingBlocked:false),
            alignmentNeedsRecovery:false))
    }

    static func capacitySchedule(_ root: URL,profile: String?=stationaryProfile,
                                 overflow: Bool=false,exhaustAllowance: Bool=false) async throws {
        let legacy=profile==nil,historical=profile==historicalStationaryProfile
        let long=profile==longStationaryProfile
        let byteLimit:Int64=legacy ? 4_000_000_000:historical ? 40_000_000_000:10_000_000_000
        let run=try Run(root:root),clock=SimulatedClock()
        let storage=VirtualImages(availableBytes:historical ? 42_000_000_000:12_000_000_000)
        let encodedBytes=historical || legacy || exhaustAllowance ? 9_000_000 : long ? 1_000_000 : 2_000_000
        let syntheticPNG=Data(repeating:0,count:encodedBytes)
        var recorder:DiagnosticRecorder?
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
            makeRecorder:{folder in
                let value=DiagnosticRecorder(root:folder,capacityProbe:storage.capacity,writeFile:storage.write,
                    synchronizeJournal:{_ in},encodeOriginal:{_ in syntheticPNG})
                recorder=value
                return value
            })
        let phaseDurations=long ? [60,32,240,300,20,3,14,51] : [60,32,240,20,20,3,14,31]
        let duration=phaseDurations.reduce(0,+)
        let request=run.request(duration:legacy ? 30:duration,now:clock.wall,byteLimit:byteLimit,profile:profile)
        try run.save(request,as:"request.json");owner.start()
        let started=try await wait("capacity schedule writer ready") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        let folder=URL(fileURLWithPath:started.recordingFolder!,isDirectory:true)
        if let profile {try checkProfile(folder:folder,status:started,profile:profile,byteLimit:byteLimit,duration:duration)}

        let count=legacy ? 51 : exhaustAllowance ? 1_110 : long ? 7_201 : 4_201
        let context=exhaustAllowance ? String(repeating:"x",count:2_000):"stationary-scope"
        let epoch=UUID(),original=image(0)
        var cadence=CameraProcessingCadence()
        for index in 0..<count {
            clock.elapsed=min(Double(index)*(overflow ? 0.09995:0.1),Double(duration)-0.00000005)
            if !overflow {
                let interval=CameraProcessingCadence.interval(clock:nil,at:clock.uptime,laserGuidance:true)
                guard interval==0.1,cadence.accept(at:clock.uptime,interval:interval) else {
                    throw TestError(description:"The production camera cadence missed scheduled 10 Hz frame \(index+1)")
                }
            }
            offer(owner,image:original,frameID:index+1,epoch:epoch,clock:clock,context:context)
            _=try await wait("scheduled original \(index+1)",interval:200_000) {
                recorder?.savedFrames==index+1 ? true:nil
            }
        }
        if overflow || exhaustAllowance {
            clock.elapsed += overflow ? 0.09995:0.1
            offer(owner,image:original,frameID:count+1,epoch:epoch,clock:clock,context:context)
        } else if legacy {
            try run.stop()
        } else {
            clock.elapsed=Double(duration)
            offer(owner,image:original,frameID:count+1,epoch:epoch,clock:clock)
        }
        let terminal=try await wait("capacity schedule terminal status") {run.status.flatMap {$0.state.terminal ? $0:nil}}
        try check(terminal.state==((overflow || exhaustAllowance) ? .failed:.stopped) &&
                  terminal.savedFrames==count && terminal.omittedImages==0,
                  "The run did not retain every allowed original or did not respect the configured limit")
        if overflow {try check(terminal.reason?.contains("original frame count limit")==true,"Frame count overflow was not explicit")}
        else if exhaustAllowance {try check(terminal.reason?.contains("granted allowance")==true,"Storage limit exhaustion was not explicit")}
        else if !legacy {try check(terminal.reason?.contains("deadline")==true,"The immutable \(duration)-second window did not close")}
        if let profile {try checkProfile(folder:folder,status:terminal,profile:profile,byteLimit:byteLimit,duration:duration)}

        let events=try Data(contentsOf:folder.appendingPathComponent("events.jsonl"))
        let rows=try frameRows(folder)
        let sizes=storage.sizes,totalImageBytes=sizes.reduce(Int64(0)) {$0+Int64($1)}
        try check(rows.count==count && sizes.count==count &&
                  events.split(separator:10).allSatisfy {$0.count<16*1024},"The native journal exceeded its event or frame bounds")
        let manifest=try document(folder.appendingPathComponent("session.json"))
        let progress=try document(folder.appendingPathComponent("progress.json"))
        let payloadBytes=totalImageBytes+Int64(events.count)
        try check(manifest["bytesWritten"] as? Int64==payloadBytes && progress["bytesWritten"] as? Int64==payloadBytes,
                  "Native writer payload accounting diverged from saved image and journal bytes")
        try check(payloadBytes<byteLimit,"Retained originals and metadata exceeded the allocation")
        if !legacy {
            try check(sizes.allSatisfy {$0==encodedBytes} && totalImageBytes==Int64(encodedBytes)*Int64(count),
                      "Native accounting changed the synthetic full-rate originals")
        }
        if exhaustAllowance {
            try check(payloadBytes+Int64(encodedBytes)>byteLimit && manifest["status"] as? String=="failed" &&
                      progress["status"] as? String=="failed" &&
                      String(decoding:events,as:UTF8.self).contains("\"event\":\"capture failed\""),
                      "Over-budget recording did not retain the terminal failure and all committed originals")
        }
        try check(rows.enumerated().allSatisfy {index,row in
            let offset=min(Double(index)*(overflow ? 0.09995:0.1),Double(duration)-0.00000005)
            guard let source=row["sourceFrame"] as? [String:Any] else {return false}
            return (source["frameID"] as? Int)==index+1 && source["streamEpoch"] as? String==epoch.uuidString &&
                source["capturedAtUptime"] as? Double==100+offset && source["arrivedAtUptime"] as? Double==100+offset &&
                source["capturedAtUnix"] as? Double==1_000+offset && source["presentationSeconds"] as? Double==(100+offset)-0.005 &&
                source["timestampSource"] as? String=="cameraPresentation" && row["cameraID"] as? String=="fixture-camera" &&
                row["cameraContext"] as? String==context
        },"Native full-rate output changed the original source identity or clocks")
        print("Native capacity schedule: \(count) originals, \(payloadBytes) accounted payload bytes, \(terminal.state.rawValue)")
    }

    static func refusedCapacity(_ root: URL) async throws {
        for reason in ["unknown-profile","wrong-window","wrong-expiry","wrong-allowance","historical-with-new-limit",
                       "current-with-historical-limit","historical-insufficient-free","insufficient-free","unknown-free"] {
            let run=try Run(root:root.appendingPathComponent(reason))
            let now=Date().timeIntervalSince1970
            let request:IncidentCameraRecording.Request
            switch reason {
            case "unknown-profile":request=run.request(duration:420,now:now,byteLimit:10_000_000_000,profile:"other-profile")
            case "wrong-window":request=run.request(duration:419,now:now,byteLimit:10_000_000_000,profile:stationaryProfile)
            case "wrong-expiry":request=run.request(duration:420,now:now,byteLimit:10_000_000_000,profile:stationaryProfile,expiresAfter:419.9)
            case "wrong-allowance":request=run.request(duration:420,now:now,byteLimit:9_999_999_999,profile:stationaryProfile)
            case "historical-with-new-limit":request=run.request(duration:420,now:now,byteLimit:10_000_000_000,profile:historicalStationaryProfile)
            case "historical-insufficient-free":request=run.request(duration:420,now:now,byteLimit:40_000_000_000,profile:historicalStationaryProfile)
            case "current-with-historical-limit":request=run.request(duration:420,now:now,byteLimit:40_000_000_000,profile:stationaryProfile)
            default:request=run.visibilityRequest(now:now)
            }
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,
                makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:{_,_ in
                    ampleCapacity(bytes:reason=="unknown-free" ? nil:reason=="historical-insufficient-free" ? 41_999_999_999:11_999_999_999)
                })})
            try run.save(request,as:"request.json");owner.start()
            let failed=try await wait("explicit refusal of \(reason)") {run.status.flatMap {$0.state.terminal ? $0:nil}}
            let expected = reason=="historical-insufficient-free" ? "full 40 GB grant" :
                reason.hasSuffix("-free") ? "full 10 GB grant" : reason=="unknown-profile" ? "Unsupported" : "bounds"
            try check(failed.state == .failed && failed.recordingProfile==nil && failed.grantedByteLimit==nil &&
                      failed.savedFrames==0 && failed.reason?.contains(expected)==true,
                      "\(reason) was not refused before healthy recording")
        }
    }

    static func noisyImage(_ side: Int) -> CGImage {
        var bytes=Data(count:side*side*4)
        bytes.withUnsafeMutableBytes {raw in
            let pixels=raw.bindMemory(to:UInt8.self)
            var random:UInt32=0x1c23fb07
            for index in stride(from:0,to:pixels.count,by:4) {
                random ^= random << 13
                random ^= random >> 17
                random ^= random << 5
                pixels[index]=UInt8(truncatingIfNeeded:random)
                pixels[index+1]=UInt8(truncatingIfNeeded:random >> 8)
                pixels[index+2]=UInt8(truncatingIfNeeded:random >> 16)
                pixels[index+3]=255
            }
        }
        return CGImage(width:side,height:side,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:side*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
            provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
    }

    static func pngBoundary(_ root: URL) async throws {
        let run=try Run(root:root),clock=SimulatedClock(),epoch=UUID()
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
            makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:{_,_ in ampleCapacity()})})
        try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
        let starting=try await wait("PNG boundary writer") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
        let original=noisyImage(1720),over=noisyImage(1760)
        offer(owner,image:original,frameID:1,epoch:epoch,clock:clock)
        _=try await wait("real PNG below 9 MB") {run.status.flatMap {$0.state == .recording && $0.savedFrames==1 ? $0:nil}}
        let row=try frameRows(folder).first!
        let accepted=try readPNG(row,in:folder)
        try check((8_700_000...9_000_000).contains(accepted.count),"The real PNG fixture did not approach the encoded byte ceiling")
        clock.elapsed=0.1
        offer(owner,image:over,frameID:2,epoch:epoch,clock:clock)
        let failed=try await wait("real PNG exceeds 9 MB") {run.status.flatMap {$0.state.terminal ? $0:nil}}
        try check(failed.state == .failed && failed.savedFrames==1 && failed.reason?.contains("encoded byte limit")==true &&
                  !FileManager.default.fileExists(atPath:folder.appendingPathComponent("frames/000002.png").path),
                  "Oversized real PNG was written or silently omitted")
        try check(try readPNG(row,in:folder)==accepted,"The encoded byte refusal changed the retained original")
        print("Native ImageIO accepted and decoded a \(accepted.count)-byte original before refusing the adjacent larger fixture")
    }

    static func writerRefusals(_ root: URL) async throws {
        for scenario in ["oversized-metadata","unknown-source","storage-exhausted","capacity-disappeared"] {
            let run=try Run(root:root.appendingPathComponent(scenario)),clock=SimulatedClock(),storage=VirtualImages()
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
                makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:storage.capacity,writeFile:storage.write)})
            try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
            let starting=try await wait("writer open for \(scenario)") {run.status.flatMap {$0.state == .starting ? $0:nil}}
            let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true),epoch=UUID()
            offer(owner,image:image(0),frameID:1,epoch:epoch,clock:clock)
            _=try await wait("prior saved frame for \(scenario)") {
                run.status.flatMap {$0.state == .recording && $0.savedFrames==1 ? $0:nil}
            }
            clock.elapsed=0.1
            switch scenario {
            case "storage-exhausted":storage.setRemaining(2_000_000_000)
            case "capacity-disappeared":storage.setRemaining(nil)
            default:break
            }
            offer(owner,image:image(0),frameID:2,epoch:epoch,clock:clock,
                context:scenario=="oversized-metadata" ? String(repeating:"x",count:16*1024):"stationary-scope",
                source:scenario=="unknown-source" ? "unsupported-clock":"cameraPresentation")
            let failed=try await wait("terminal \(scenario) refusal") {run.status.flatMap {$0.state.terminal ? $0:nil}}
            let expected = scenario=="oversized-metadata" ? "event exceeds" : scenario=="unknown-source" ? "Unsupported source" : "reserve"
            try check(failed.state == .failed && failed.savedFrames==1 && failed.reason?.contains(expected)==true &&
                      storage.sizes.count==1 && (try frameRows(folder)).count==1,
                      "\(scenario) consumed a second original or lost the committed journal")
        }
        let contextRoot=root.appendingPathComponent("oversized-session",isDirectory:true)
        let recorder=DiagnosticRecorder(root:contextRoot,capacityProbe:{_,_ in ampleCapacity()})
        try recorder.start(context:["oversized":String(repeating:"x",count:16*1024)],recordStartEvent:true,
            byteLimit:10_000_000_000,profile:.stationaryVisibilityFullRate10GB)
        let refusal=try await wait("bounded session sidecar refusal") {recorder.state == .failed ? recorder.status:nil}
        try check(refusal.contains("sidecar exceeds") && recorder.grantedRecordingBytes==nil &&
                  !FileManager.default.fileExists(atPath:recorder.folder!.appendingPathComponent("session.json").path),
                  "An oversized initial session sidecar granted healthy recording")
    }

    static func mailboxDelivery(_ root: URL) async throws {
        for scenario in ["delayed","retire-pending","overflow","contended"] {
            let run=try Run(root:root.appendingPathComponent(scenario)),clock=SimulatedClock(),epoch=UUID()
            let lock=NSLock()
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,
                clock:clock.source,mailbox:.init(lock:lock),
                makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:{_,_ in ampleCapacity()})})
            try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
            let started=try await wait("mailbox writer open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
            let folder=URL(fileURLWithPath:started.recordingFolder!,isDirectory:true),original=image(0)
            if scenario=="contended" {
                lock.withLock {offer(owner,image:original,frameID:1,epoch:epoch,clock:clock)}
            } else {
                let count=scenario=="overflow" ? 13:3
                for id in 1...count {
                    clock.elapsed=Double(id-1)*0.1
                    offer(owner,image:original,frameID:id,epoch:epoch,clock:clock)
                    if id==2 {offer(owner,image:original,frameID:id,epoch:epoch,clock:clock)}
                }
            }
            if scenario=="retire-pending" {owner.stop(reason:"Fixture stops before main drain.")}
            if scenario=="delayed" {
                _=try await wait("delayed mailbox batch") {run.status.flatMap {$0.state == .recording && $0.savedFrames>0 ? $0:nil}}
                try run.stop()
            }
            let terminal=try await wait("mailbox \(scenario) terminal") {run.status.flatMap {$0.state.terminal ? $0:nil}}
            let rows=try frameRows(folder)
            let ids=rows.compactMap {($0["sourceFrame"] as? [String:Any])?["frameID"] as? Int}
            if scenario=="contended" || scenario=="overflow" {
                let expectedIDs=scenario=="overflow" ? Array(1...12):[]
                try check(terminal.state == .failed && terminal.reason?.contains("mailbox")==true && ids==expectedIDs,
                          "Mailbox \(scenario) did not retain its admitted batch and report a terminal loss")
            } else {
                try check(terminal.state == .stopped && ids==[1,2,3] && terminal.omittedImages==0,
                          "Mailbox \(scenario) lost or duplicated an original from its pending batch")
            }
        }
    }

    static func partialImageCommit(_ root: URL) async throws {
        for scenario in ["reserve-after-png","journal-write-failure"] {
            let run=try Run(root:root.appendingPathComponent(scenario)),clock=SimulatedClock(),epoch=UUID()
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
                makeRecorder:{folder in DiagnosticRecorder(root:folder,capacityProbe:{url,_ in
                    let published=FileManager.default.fileExists(atPath:url.appendingPathComponent("frames/000001.png").path)
                    return ampleCapacity(bytes:scenario=="reserve-after-png" && published ? 2_000_000_000:42_000_000_000)
                },writeJournal:{handle,data in
                    if scenario=="journal-write-failure",String(decoding:data,as:UTF8.self).contains("\"event\":\"frame\"") {
                        throw TestError(description:"Injected journal failure after published PNG")
                    }
                    try handle.write(contentsOf:data)
                })})
            try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
            let starting=try await wait("partial image writer open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
            let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
            offer(owner,image:image(0),frameID:7,epoch:epoch,clock:clock)
            let failed=try await wait("partial image failure for \(scenario)") {run.status.flatMap {$0.state.terminal ? $0:nil}}
            let journal=try frameRows(folder)
            let intent=try document(folder.appendingPathComponent("original-intent.json"))
            let intendedFrame=intent["frame"] as! [String:Any],source=intendedFrame["sourceFrame"] as! [String:Any]
            let png=try readPNG(journal.first ?? intendedFrame,in:folder)
            let saved=scenario=="reserve-after-png" ? 1:0
            let manifest=try document(folder.appendingPathComponent("session.json"))
            let progress=try document(folder.appendingPathComponent("progress.json"))
            try check(failed.state == .failed && failed.savedFrames==saved && journal.count==saved &&
                      manifest["status"] as? String=="failed" && progress["status"] as? String=="failed" &&
                      intent["recordingID"] as? String==manifest["recordingID"] as? String &&
                      intent["encodedBytes"] as? Int==png.count && source["streamEpoch"] as? String==epoch.uuidString &&
                      source["frameID"] as? Int==7 && source["capturedAtUptime"] as? Double==clock.uptime,
                      "\(scenario) lost source provenance or advertised a healthy sidecar")
        }
    }

    final class EncoderProbe: @unchecked Sendable {
        private let lock=NSLock()
        private var begun=[Int](),ended=[Int]()
        private let firstRead=DispatchSemaphore(value:0)
        let first:CGImage
        let firstGateSeconds:Double
        let failLater:Bool

        init(first:CGImage,firstGateSeconds:Double=2,failLater:Bool=false) {
            self.first=first;self.firstGateSeconds=firstGateSeconds;self.failLater=failLater
        }
        var started:[Int] {lock.withLock {begun}}
        var completed:[Int] {lock.withLock {ended}}
        func releaseFirst() {firstRead.signal()}

        func encode(_ picture:CGImage)throws->Data {
            let index=picture === first ? 1:2
            lock.withLock {begun.append(index)}
            if index==1,firstRead.wait(timeout:.now()+firstGateSeconds) != .success {
                throw TestError(description:"Held encoder test gate timed out")
            }
            lock.withLock {ended.append(index)}
            if index==2,failLater {
                throw NSError(domain:"OfflineEncoderProbe",code:1,userInfo:[NSLocalizedDescriptionKey:"Injected later original encoding failure"])
            }
            return Data([UInt8(index)])
        }
    }

    static func encoderOverlap(_ root:URL) async throws {
        let run=try Run(root:root),clock=SimulatedClock(),epoch=UUID()
        let first=image(0),second=image(0.02),probe=EncoderProbe(first:first)
        defer {probe.releaseFirst()}
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
            makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:{_,_ in ampleCapacity()},encodeOriginal:probe.encode)})
        try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
        let starting=try await wait("encoder overlap writer open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
        offer(owner,image:first,frameID:11,epoch:epoch,clock:clock)
        _=try await wait("first production encode started") {probe.started.contains(1) ? true:nil}
        clock.elapsed=0.1
        offer(owner,image:second,frameID:12,epoch:epoch,clock:clock)
        let until=ProcessInfo.processInfo.systemUptime+1
        while probe.completed.isEmpty && ProcessInfo.processInfo.systemUptime<until {
            try await Task.sleep(nanoseconds:5_000_000)
        }
        try check(probe.completed==[2],"Full-rate production writer could not encode its second original while the first encoder was held")
        try check(try frameRows(folder).isEmpty &&
                  FileManager.default.contentsOfDirectory(atPath:folder.appendingPathComponent("frames").path).isEmpty &&
                  !FileManager.default.fileExists(atPath:folder.appendingPathComponent("original-intent.json").path),
                  "Later encoded original or intent published ahead of its predecessor")
        probe.releaseFirst()
        _=try await wait("ordered production commits") {run.status.flatMap {$0.savedFrames==2 ? $0:nil}}
        owner.stop(reason:"Fixture complete")
        let stopped=try await wait("overlap fixture closed") {run.status.flatMap {$0.state.terminal ? $0:nil}}
        let ids=try frameRows(folder).compactMap {($0["sourceFrame"] as? [String:Any])?["frameID"] as? Int}
        try check(stopped.state == .stopped && ids==[11,12] && probe.completed==[2,1],
                  "Out-of-order encoding changed committed source order or close state")
    }

    static func encoderFailureBoundaries(_ root:URL) async throws {
        for scenario in ["shared-cap","later-encode-failure","stalled-encode"] {
            let run=try Run(root:root.appendingPathComponent(scenario)),clock=SimulatedClock(),epoch=UUID()
            let first=image(0),later=image(0.02)
            let probe=EncoderProbe(first:first,firstGateSeconds:10,failLater:scenario=="later-encode-failure")
            defer {probe.releaseFirst()}
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures,clock:clock.source,
                makeRecorder:{DiagnosticRecorder(root:$0,maximumPendingFrames:64,capacityProbe:{_,_ in ampleCapacity()},encodeOriginal:probe.encode)})
            try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
            let starting=try await wait("\(scenario) writer open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
            let folder=URL(fileURLWithPath:starting.recordingFolder!,isDirectory:true)
            offer(owner,image:first,frameID:1,epoch:epoch,clock:clock)
            _=try await wait("\(scenario) first encoding started") {probe.started.contains(1) ? true:nil}
            for id in 2...(scenario=="shared-cap" ? 13:3) {
                clock.elapsed=Double(id-1)*0.1
                offer(owner,image:later,frameID:id,epoch:epoch,clock:clock)
            }
            _=try await wait("\(scenario) later encoding finished") {probe.completed.contains(2) ? true:nil}
            if scenario=="shared-cap" {
                let overflow=try await wait("shared slot limit") {run.status.flatMap {$0.state == .finishing ? $0:nil}}
                try check(overflow.omittedImages==1 && overflow.savedFrames==0,"Encoder and writer queues held more than twelve originals in total")
            } else {owner.stop(reason:"Fixture closed before first encode finished")}
            if scenario != "stalled-encode" {probe.releaseFirst()}
            let terminal=try await wait("\(scenario) terminal",timeout:7) {run.status.flatMap {$0.state.terminal ? $0:nil}}
            let ids=try frameRows(folder).compactMap {($0["sourceFrame"] as? [String:Any])?["frameID"] as? Int}
            try check(terminal.state == .failed,"\(scenario) published a clean terminal result")
            switch scenario {
            case "shared-cap":
                try check(ids==Array(1...12) && terminal.omittedImages==1,"Shared reservation did not drain its twelve admitted originals")
            case "later-encode-failure":
                try check(ids==[1] && terminal.reason?.contains("later original encoding failure")==true,
                          "Later encoding failure retained \(ids) with terminal reason \(terminal.reason ?? "missing")")
            default:
                try check(ids.isEmpty && terminal.reason?.contains("within five seconds")==true,
                          "Stalled encoding did not fail within its bounded cleanup path")
                let final=try Data(contentsOf:run.statusPath)
                probe.releaseFirst()
                _=try await wait("late data-only encode completes") {probe.completed.contains(1) ? true:nil}
                try await Task.sleep(nanoseconds:150_000_000)
                try check(try Data(contentsOf:run.statusPath)==final &&
                          FileManager.default.contentsOfDirectory(atPath:folder.appendingPathComponent("frames").path).isEmpty,
                          "A late encoded result wrote an original or changed terminal state")
            }
        }
    }

    static func redirectedImageDestination(_ root: URL) async throws {
        let run=try Run(root:root),clock=SimulatedClock(),external=root.appendingPathComponent("outside",isDirectory:true)
        try FileManager.default.createDirectory(at:external,withIntermediateDirectories:false)
        let expected="77F3A7FC-474F-355F-AEBB-B6517A0681D2"
        let requirement=CaptureFolders.VolumeRequirement(root:run.captures.resolvingSymlinksInPath(),expectedUUID:expected,
            observedUUID:{_ in expected})
        let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:run.captures.resolvingSymlinksInPath(),
            clock:clock.source,volumeRequirement:requirement,makeRecorder:{
                DiagnosticRecorder(root:$0,capacityProbe:{_,_ in ampleCapacity()},volumeRequirement:requirement)
            })
        try run.save(run.visibilityRequest(now:clock.wall),as:"request.json");owner.start()
        let starting=try await wait("image destination writer open") {run.status.flatMap {$0.state == .starting ? $0:nil}}
        let frames=URL(fileURLWithPath:starting.recordingFolder!).appendingPathComponent("frames",isDirectory:true)
        try FileManager.default.removeItem(at:frames)
        try FileManager.default.createSymbolicLink(at:frames,withDestinationURL:external)
        offer(owner,image:image(0),frameID:1,epoch:UUID(),clock:clock)
        let failed=try await wait("replaced destination refused") {run.status.flatMap {$0.state.terminal ? $0:nil}}
        try check(failed.state == .failed && failed.savedFrames==0 &&
                  !FileManager.default.fileExists(atPath:external.appendingPathComponent("000001.png").path),
                  "Writer used a redirected image folder after allocation")
    }

    static func captureVolume(_ root: URL) async throws {
        let expected="77F3A7FC-474F-355F-AEBB-B6517A0681D2"
        let unrelated="C600B945-80DD-4437-BF68-46CDC81DAC0E"
        for scenario in ["missing-directory","wrong-uuid","missing-uuid","matching"] {
            let run=try Run(root:root.appendingPathComponent(scenario))
            let captures=run.captures.resolvingSymlinksInPath()
            if scenario=="missing-directory" {try FileManager.default.removeItem(at:captures)}
            let observed:String? = scenario=="missing-uuid" ? nil : scenario=="wrong-uuid" ? unrelated : expected
            let requirement=CaptureFolders.VolumeRequirement(root:captures,expectedUUID:expected,observedUUID:{_ in observed})
            let owner=IncidentCameraRecording(runId:run.id,bridge:run.bridge,captures:captures,volumeRequirement:requirement,
                makeRecorder:{DiagnosticRecorder(root:$0,capacityProbe:{_,_ in ampleCapacity()},volumeRequirement:requirement)})
            try run.save(run.visibilityRequest(),as:"request.json");owner.start()
            let diagnosticRoot=captures.appendingPathComponent("Diagnostics",isDirectory:true)
            let recorder=DiagnosticRecorder(root:diagnosticRoot,capacityProbe:{_,_ in ampleCapacity()},volumeRequirement:requirement)
            try recorder.start(context:["scenario":scenario])
            if scenario=="matching" {
                let started=try await wait("matching-volume incident allocation") {run.status.flatMap {$0.state == .starting ? $0:nil}}
                _=try await wait("matching-volume diagnostic allocation") {recorder.grantedRecordingBytes}
                try check(started.recordingFolder?.hasPrefix(captures.path+"/Incidents/")==true &&
                          recorder.folder?.path.hasPrefix(diagnosticRoot.path+"/")==true,
                          "Matching UUID did not keep both native destinations under the configured capture root")
                let now=ProcessInfo.processInfo.systemUptime
                let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:UUID(),frameID:1,
                    capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:Date().timeIntervalSince1970,
                    timestampSource:"callback",presentationSeconds:nil)
                owner.mailbox.offer(.init(image:image(0),frame:frame,cameraID:"camera",cameraContext:"scope",
                    evidence:.init(aligned:nil,handObstructed:false,exposureFailure:false,lightingBlocked:false),
                    alignmentNeedsRecovery:false))
                _=try await wait("matching-volume original persisted") {run.status.flatMap {$0.state == .recording ? $0:nil}}
                try run.stop();recorder.stop()
                _=try await wait("matching-volume incident flushed") {run.status.flatMap {$0.state == .stopped ? $0:nil}}
                _=try await wait("matching-volume diagnostic flushed") {recorder.state == .stopped ? true:nil}
            } else {
                let failed=try await wait("incident volume refused") {run.status.flatMap {$0.state == .failed ? $0:nil}}
                let diagnostic=try await wait("diagnostic volume refused") {recorder.state == .failed ? recorder.status:nil}
                let phrase=scenario=="missing-directory" ? "capture directory is missing":"different or unavailable volume"
                try check(failed.reason?.contains(phrase)==true && diagnostic.contains(phrase) &&
                          !FileManager.default.fileExists(atPath:captures.appendingPathComponent("Incidents").path) &&
                          !FileManager.default.fileExists(atPath:diagnosticRoot.path),
                          "Missing or wrong capture volume created a writer or fallback directory")
                if scenario=="missing-directory" {
                    try check(!FileManager.default.fileExists(atPath:captures.path),"The missing configured root was recreated")
                }
            }
        }
    }

    static func guardedCaptureActions(_ root: URL) async throws {
        let expected="77F3A7FC-474F-355F-AEBB-B6517A0681D2",other="C600B945-80DD-4437-BF68-46CDC81DAC0E"
        let fm=FileManager.default,base=root.resolvingSymlinksInPath()
        try fm.createDirectory(at:base,withIntermediateDirectories:true)
        let model=IsolatedExperimentModel.make();model.image=image(0)
        for missing in [true,false] {
            let captures=base.appendingPathComponent(missing ? "absent":"mismatched",isDirectory:true)
            let local=base.appendingPathComponent(missing ? "local-absent":"local-mismatched",isDirectory:true)
            let samples=captures.appendingPathComponent("Samples",isDirectory:true)
            let diagnostics=captures.appendingPathComponent("Diagnostics",isDirectory:true)
            let archive=diagnostics.appendingPathComponent("Diagnostic fixture",isDirectory:true)
            let marker=archive.appendingPathComponent("KEEP")
            if !missing {
                try fm.createDirectory(at:archive,withIntermediateDirectories:true)
                let manifest=try JSONSerialization.data(withJSONObject:["schemaVersion":1,"startedAt":1,"status":"complete"])
                try manifest.write(to:archive.appendingPathComponent("session.json"))
                try Data("pinned".utf8).write(to:marker)
            }
            let requirement=CaptureFolders.VolumeRequirement(root:captures,expectedUUID:expected,observedUUID:{_ in other})
            let selection=samples.appendingPathComponent("Sample fixture",isDirectory:true)
            for action in [
                {try CaptureFolders.prepareDirectory(samples,volumeRequirement:requirement)},
                {try CaptureFolders.prepareDirectory(captures,volumeRequirement:requirement)},
                {try model.saveSample(to:selection,volumeRequirement:requirement)},
                {try DiagnosticArchiveStorage.setKept(false,folder:archive,volumeRequirement:requirement)},
                {_ = try DiagnosticArchiveStorage.clearInactive(roots:[local,diagnostics],volumeRequirement:requirement)}
            ] {
                do {try action();throw TestError(description:"An unavailable capture operation succeeded")}
                catch is CaptureFolders.VolumeError {try check(true,"External operation is guarded")}
            }
            try check(!fm.fileExists(atPath:samples.path) && !fm.fileExists(atPath:local.path) &&
                      (!missing || !fm.fileExists(atPath:captures.path)),"Unverified capture action recreated a root or changed internal storage")
            let storage=DiagnosticArchiveStorage(roots:[local,diagnostics],volumeRequirement:requirement)
            let recorder=DiagnosticRecorder(root:local,archiveStorage:storage,capacityProbe:{_,_ in ampleCapacity()},
                volumeRequirement:requirement)
            try recorder.start(context:[:],byteLimit:64_000_000)
            _=try await wait("internal Move Evidence allocation while external capture is unavailable") {recorder.grantedRecordingBytes}
            recorder.stop()
            _=try await wait("internal Move Evidence closes independently") {recorder.state == .stopped ? true:nil}
            try check(!fm.fileExists(atPath:archive.appendingPathComponent(".writer.lock").path) &&
                      (missing || (try Data(contentsOf:marker))==Data("pinned".utf8)),
                      "Internal allocation locked or mutated the unverified secondary archive")
            let outside=base.appendingPathComponent(missing ? "export-absent":"export-mismatched",isDirectory:true)
            try model.saveSample(to:outside,volumeRequirement:requirement)
            try check(fm.fileExists(atPath:outside.appendingPathComponent("frame.png").path),
                      "An explicit export outside the capture root was blocked")
        }
    }

    static func main() async throws {
        defer {IsolatedExperimentModel.cleanup()}
        let arguments=CommandLine.arguments
        let emitVolume=arguments.count==6 && arguments[1]=="--emit-full-rate-volume"
        let emit=emitVolume || (arguments.count==3 && ["--emit","--emit-full-rate"].contains(arguments[1]))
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
        if arguments.count==2,arguments[1]=="--encoder-overlap-probe" {
            try await encoderOverlap(root.appendingPathComponent("encoder-overlap"))
        } else if emitVolume {
            let captureRoot=URL(fileURLWithPath:arguments[3],isDirectory:true)
            let qualification=URL(fileURLWithPath:arguments[4],isDirectory:true)
            let requirement=CaptureFolders.VolumeRequirement(root:captureRoot,expectedUUID:arguments[5])
            try await live(root,emit:true,fullRate:true,externalCaptureRoot:qualification,volumeRequirement:requirement)
        } else if emit {try await live(root,emit:true,fullRate:arguments[1]=="--emit-full-rate")}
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
            try qualifiedCapacityRequest(Run(root:root.appendingPathComponent("capacity-request")))
            try await refusedCapacity(root.appendingPathComponent("capacity-refusals"))
            try await capacitySchedule(root.appendingPathComponent("capacity-schedule"))
            try await capacitySchedule(root.appendingPathComponent("capacity-overflow"),overflow:true)
            try await capacitySchedule(root.appendingPathComponent("actual-exhaustion"),exhaustAllowance:true)
            try await capacitySchedule(root.appendingPathComponent("historical-schedule"),profile:historicalStationaryProfile)
            try await capacitySchedule(root.appendingPathComponent("legacy-schedule"),profile:nil)
            try await capacitySchedule(root.appendingPathComponent("long-schedule"),profile:longStationaryProfile)
            try await capacitySchedule(root.appendingPathComponent("long-overflow"),profile:longStationaryProfile,overflow:true)
            try await capacitySchedule(root.appendingPathComponent("long-exhaustion"),profile:longStationaryProfile,exhaustAllowance:true)
            try await pngBoundary(root.appendingPathComponent("png-boundary"))
            try await writerRefusals(root.appendingPathComponent("writer-refusals"))
            try await mailboxDelivery(root.appendingPathComponent("mailbox-delivery"))
            try await partialImageCommit(root.appendingPathComponent("partial-image-commit"))
            try await encoderOverlap(root.appendingPathComponent("encoder-overlap"))
            try await encoderFailureBoundaries(root.appendingPathComponent("encoder-failure-boundaries"))
            try await redirectedImageDestination(root.appendingPathComponent("redirected-image-destination"))
            try await captureVolume(root.appendingPathComponent("capture-volume"))
            try await guardedCaptureActions(root.appendingPathComponent("capture-actions"))
        }
        print("PASS \(checks) native incident capture ownership, readback and preservation checks")
    }
}
