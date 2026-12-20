import CoreGraphics
import Darwin
import Foundation

@main struct PausedImageDemandTests {
    @MainActor static func main() async throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        defer {try? FileManager.default.removeItem(at:root)}
        let guide=PhysicalLaserGuidance(directory:root)
        let broker=guide.frames
        let grid=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
            .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let image=CGContext(data:nil,width:32,height:32,bitsPerComponent:8,bytesPerRow:32,
            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!.makeImage()!
        let evidence=CameraAnalysisPipeline.CameraSafety(aligned:grid,handObstructed:false,
            exposureFailure:false,lightingBlocked:false)
        let context="synthetic-paused-camera"
        typealias Request=PhysicalGuidanceContract.Request
        typealias Status=PhysicalGuidanceContract.DriverStatus
        func read<T:Decodable>(_ type:T.Type,_ file:URL)->T? {
            guard let data=try? Data(contentsOf:file) else {return nil}
            return try? JSONDecoder().decode(type,from:data)
        }
        func request()->Request? {read(Request.self,root.appendingPathComponent("request.json"))}
        func latest()->PhysicalLaserFrameBroker.Manifest? {
            read(PhysicalLaserFrameBroker.Manifest.self,broker.directory.appendingPathComponent("latest.json"))
        }
        func safety()->PhysicalLaserFrameBroker.SafetyManifest? {
            read(PhysicalLaserFrameBroker.SafetyManifest.self,broker.directory.appendingPathComponent("safety.json"))
        }
        func offer()->PhysicalLaserFrameBroker.Frame {
            let now=ProcessInfo.processInfo.systemUptime
            let frame=broker.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,
                source:"cameraPresentation",presentationSeconds:nil),now:now,wall:Date().timeIntervalSince1970)
            if let ticket=guide.workerPublicationTicket(frame:frame,cameraID:"fixture",context:context,
                                                        reference:grid,alignmentNeedsRecovery:false) {
                guide.receiveSafety(frame:frame,evidence:evidence,context:context,alignmentNeedsRecovery:false)
                broker.offerWorker(image,ticket:ticket,evidence:evidence,inputCalibration:grid)
            }
            return frame
        }
        func eventually(_ why:String,_ predicate:()->Bool) async throws {
            for _ in 0..<120 {
                if predicate() {return}
                try await Task.sleep(nanoseconds:20_000_000)
            }
            preconditionFailure(why)
        }
        func status(for request:Request,state:String)throws {
            let now=Date().timeIntervalSince1970
            let off=state=="off"
            let status=Status(schemaVersion:request.schemaVersion,producer:request.producer,sequence:request.sequence,
                updatedAtUnix:now,mode:"hardware",state:state,laserOn:!off,offSinceUnix:off ? now-0.1:nil,
                detail:"Synthetic fixture",illuminationConfirmed:off ? false:true,cameraContext:request.cameraContext,
                streamEpoch:request.streamEpoch,motorsHeld:!off,motorBusPowered:!off)
            try JSONEncoder().encode(status).write(to:root.appendingPathComponent("status.json"),options:.atomic)
        }

        guide.setEnabled(true)
        guide.setPausedImageIdleAllowed(true)
        let first=offer()
        try await eventually("Unknown OFF must keep publishing both optical and safety observations") {
            latest()?.frame.frameID==first.frameID && safety()?.frame.frameID==first.frameID &&
                request()?.cameraContext==context
        }
        let off=request()!
        precondition(off.action=="off" && off.target==nil)
        try status(for:off,state:"off")
        let lockURL=broker.directory.appendingPathComponent(PausedImageDemand.filename)
        try await eventually("Matched hardware OFF did not start paused demand monitoring") {
            FileManager.default.fileExists(atPath:lockURL.path)
        }
        try await Task.sleep(nanoseconds:180_000_000)
        let suspended=offer()
        try await eventually("The independent safety and OFF channels stalled during bulk suspension") {
            safety()?.frame.frameID==suspended.frameID && (request()?.sentAtUnix ?? 0)>off.sentAtUnix
        }
        broker.flushForTesting()
        precondition(latest()?.frame.frameID==first.frameID && broker.streamEpoch==first.streamEpoch,
                     "Paused bulk work issued an optical publication or reset the safety epoch")

        let fd=open(lockURL.path,O_RDWR | O_CLOEXEC | O_NOFOLLOW)
        precondition(fd>=0,"Could not open the synthetic demand")
        defer {close(fd)}
        try await eventually("Could not claim the synthetic demand") {flock(fd,LOCK_SH | LOCK_NB)==0}
        let after=ProcessInfo.processInfo.systemUptime
        try await eventually("Demand did not publish a fresh original exposure") {
            _=offer()
            guard let current=latest()?.frame else {return false}
            return current.streamEpoch==first.streamEpoch && current.capturedAtUptime>after
        }
        precondition(flock(fd,LOCK_UN)==0)
        try await Task.sleep(nanoseconds:180_000_000)
        let stoppedAt=latest()?.frame.frameID
        let noDemand=offer()
        try await eventually("Post-demand independent safety stalled") {safety()?.frame.frameID==noDemand.frameID}
        broker.flushForTesting()
        precondition(latest()?.frame.frameID==stoppedAt,"Releasing demand left the bulk stream running")

        try status(for:request()!,state:"transitioning")
        try await eventually("An uncertain hardware state did not restore bulk publication") {
            _=offer()
            return (latest()?.frame.frameID ?? 0)>noDemand.frameID
        }
        precondition(request()?.action=="off","Demand or uncertain hardware changed output authority")
        testTerminalOFF()
        print("PASS: paused OFF confirmation, continued safety and OFF renewal, shared demand and fresh wake, release, uncertain hardware and terminal schema handoff")
    }

    /// The shutdown reader can stop after schema 2 OFF. Camera publication is
    /// still driven by the resulting targetless schema 1 OFF on the same stream.
    static func testTerminalOFF() {
        typealias C=PhysicalGuidanceCoordinator
        let producer=UUID(), epoch=UUID(), context="fixture"
        let coordinator=C(producer:producer,streamEpoch:epoch,automatic:false)
        var now=100.0, wall=1_000.0
        var request:PhysicalGuidanceContract.Request?
        func event(_ event:C.Event,_ status:PhysicalGuidanceContract.DriverStatus?=nil,after:Double=0.1) {
            now+=after;wall+=after
            let result=coordinator.reduce(event,input:.init(now:now,wall:wall,driver:status,streamEpoch:epoch,
                frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            for effect in result.effects {
                if case let .publish(next)=effect {request=next}
            }
        }
        func camera() {
            event(.camera(hand:false,valid:true,capturedAt:now,now:now,context:context))
        }
        func status(_ state:String,requiresNewRevision:Bool=false,foreign:Bool=false,earlier:Bool=false)
            ->PhysicalGuidanceContract.DriverStatus {
            let r=request!,off=state=="off"
            return .init(schemaVersion:r.schemaVersion,producer:foreign ? UUID():producer,
                sequence:r.sequence-(earlier ? 1:0),updatedAtUnix:wall,mode:"hardware",state:state,laserOn:!off,
                offSinceUnix:off ? wall-0.1:nil,detail:"Fixture",setupId:"fixture-setup",
                reasonCode:requiresNewRevision ? "operator_stop":nil,requiresNewRevision:requiresNewRevision,
                illuminationConfirmed:!off,capabilities:["darkMotorStandbyV1"],playSession:r.playSession,
                cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,motorsHeld:!off,motorBusPowered:!off)
        }
        event(.playSession(.init(source:"ai",session:UUID(),size:9)))
        event(.standby(true))
        event(.enabled(true))
        camera()
        event(.tick,status("off"))
        precondition(request?.schemaVersion==2 && request?.action=="off","No schema 2 fixture handshake")
        event(.tick,status("off"))
        event(.playSession(nil))
        camera()
        let closing=request!
        precondition(closing.schemaVersion==2 && closing.action=="off" && closing.playSession==nil)
        precondition(!coordinator.mayIdleBulkImagePublication,"Retired before pending motor shutdown")
        event(.tick,status("off",requiresNewRevision:true))
        let paused=request!
        precondition(paused.schemaVersion==1 && paused.sequence==closing.sequence+1 && paused.streamEpoch==closing.streamEpoch &&
                     coordinator.mayIdleBulkImagePublication,"Full OFF did not permit optional suppression across the schema handoff")
        event(.tick,after:10)
        precondition(coordinator.mayIdleBulkImagePublication,"Historical OFF was lost during a purely targetless pause")
        event(.tick,status("holding",foreign:true,earlier:true))
        precondition(!coordinator.mayIdleBulkImagePublication,"New foreign controller observation did not revoke the idle latch")
        event(.tick,status("off"))
        precondition(coordinator.mayIdleBulkImagePublication,"Current full OFF did not restore the idle latch")
        event(.tick,status("holding",earlier:true))
        precondition(!coordinator.mayIdleBulkImagePublication,"Earlier revision's new powered observation did not revoke the idle latch")
    }
}
