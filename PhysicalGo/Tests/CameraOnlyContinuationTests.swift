import Foundation
import ImageIO
import CoreGraphics

/// Real frame-broker authority and the production model callback order, with
/// private IPC/defaults/state and fixture pixels only. No controller or camera.
@main struct CameraOnlyContinuationTests {
 @MainActor static func main() throws {
  setbuf(stdout,nil)
  defer {IsolatedExperimentModel.cleanup()}
  var checks=0,failures=0
  func check(_ value:Bool,_ message:String) {checks+=1;if !value {failures+=1;print("FAIL \(message)")}}
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("camera-only-"+UUID().uuidString)
  try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
  defer {try? FileManager.default.removeItem(at:root)}
  var now=100.0,wall=1000.0
  var settings=PhysicalAISettings();settings.size=9;settings.humanBlack=false
  let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:[.init(point:40,decisionReceivedAtUnix:999)],pendingPlacement:true,guidanceInterruption:"laser_setup_fault")
  try JSONEncoder().encode(saved).write(to:root.appendingPathComponent("current.json"))
  let l=PhysicalLaserGuidance(directory:root.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
  let ai=PhysicalAI(directory:root,generate:{_,_ in preconditionFailure("Offline test must not start an engine")},laser:l,uptime:{now},wallTime:{wall})
  func frame(hand:Bool?=false,valid:Bool=true,source:String="cameraPresentation",step:Double=0.25)->PhysicalLaserFrameBroker.Frame {
   now+=step;wall+=step
   let f=l.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:source,presentationSeconds:source=="cameraPresentation" ? now:nil),now:now,wall:wall)
   l.noteFrame(f);l.observeCamera(hand:hand,valid:valid,capturedAt:now,now:now,context:"grid");return f
  }
  _=frame();ai.confirmLaserPhysicallyOff()
  let confirmation=now
  _=frame();check(!l.readyToResumeFaultPausedGame(session:saved.id),"Manual confirmation accepted pre-flush frame")
  _=frame();check(l.readyToResumeFaultPausedGame(session:saved.id),"Manual confirmation never acquired fresh clear frame")
  let oldEpoch=l.frames.streamEpoch,oldFrame=frame()
  ai.resume()
  check(ai.phase == .placing && l.frames.streamEpoch != oldEpoch,"Resume did not exercise actual broker epoch revocation")
  _=frame();check(!l.acceptsObservation(capturedAt:now,now:now),"New scope reused pre-flush manual proof")
  for _ in 0..<4 {_=frame();check(l.acceptsObservation(capturedAt:now,now:now),"Fresh manual-dark frame rejected after Resume")}
  check(ai.snapshot!.id==saved.id && ai.snapshot!.moves.map(\.point)==saved.moves.map(\.point) && ai.snapshot!.pendingPlacement,"Resume changed game or assumed placement")
  for (hand,valid,source) in [(true as Bool?,true,"cameraPresentation"),(nil,true,"cameraPresentation"),(false,false,"cameraPresentation"),(false,true,"callback")] {
   _=frame(hand:hand,valid:valid,source:source)
   check(!l.acceptsObservation(capturedAt:now,now:now),"Manual mode accepted obstruction, unknown, invalid alignment or callback timestamps")
  }
  _=frame();check(l.acceptsObservation(capturedAt:now,now:now),"Clear presentation frame failed after rejected verdicts")
  l.noteFrame(oldFrame);check(!l.acceptsObservation(capturedAt:oldFrame.capturedAtUptime,now:now),"Old-epoch frame revived manual authority")
  // A high old counter must not become the new epoch's unreachable floor.
  for _ in 0..<30 {_=frame()}
  l.invalidateCamera()
  _=frame();check(!l.acceptsObservation(capturedAt:now,now:now),"Camera invalidation skipped fresh barrier")
  let restarted=frame()
  check(restarted.frameID==2 && l.acceptsObservation(capturedAt:now,now:now),"Old frame counter starved new camera epoch")
  func observedPlacement(uncertain:Bool) {
   _=frame()
   let readings=ai.cells.enumerated().map {index,value in
    IntersectionReading(row:index/9,col:index%9,occupancy:uncertain && index==40 ? .uncertain:Occupancy(rawValue:value)!,confidence:uncertain && index==40 ? 0:1,delta:0)
   }
   var observed=BoardObservation(readings:readings,size:9);observed.capturedAt=now;observed.handObstructed=false
   ai.consume(observed,now:now)
  }
  observedPlacement(uncertain:true)
  check(ai.snapshot!.pendingPlacement,"Manual darkness incorrectly accepted uncertain stone placement")
  for _ in 0..<3 {observedPlacement(uncertain:false)}
  check(ai.phase == .human && !ai.snapshot!.pendingPlacement && ai.snapshot!.moves.count==1,"Fresh confident placement failed normal acceptance after manual-dark Resume")
  let currentTime=now;now+=1.6;wall+=1.6
  check(!l.acceptsObservation(capturedAt:currentTime,now:now),"Manual confirmation allowed stale camera evidence")
  l.setEnabled(true)
  _=frame();check(!l.acceptsObservation(capturedAt:now,now:now,requireDarkEvidence:true),"Re-enabling retained manual dark override")
  check(confirmation<now,"Synthetic clocks did not advance")

  // Retry -> disable keeps only camera evidence publication alive until the
  // host supplies a real OFF watermark from the new epoch. Missing proof fails.
  let disabled=PhysicalLaserGuidance(directory:root.appendingPathComponent("disabled"),automatic:false)
  disabled.restoreGameFaultRequirement("laser_setup_fault");disabled.setEnabled(true)
  let cal=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
  let pixels=CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:32,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
  let image=pixels.makeImage()!
  func liveFrame()->PhysicalLaserFrameBroker.Frame {
   let n=ProcessInfo.processInfo.systemUptime,w=Date().timeIntervalSince1970
   let f=disabled.frames.frame(capturedAt:n,timestamp:.init(capturedAt:n,arrivedAt:n,source:"cameraPresentation",presentationSeconds:n),now:n,wall:w)
   disabled.noteFrame(f);disabled.observeCamera(hand:false,valid:true,capturedAt:n,now:n,context:"grid");return f
  }
  let first=liveFrame(),off=Date().timeIntervalSince1970
  func offReceipt(_ evidence:PhysicalLaserGuidance.EvidenceAfter?)throws {
   let s=PhysicalLaserGuidance.DriverStatus(schemaVersion:1,producer:disabled.producer,sequence:disabled.sequence,
      updatedAtUnix:Date().timeIntervalSince1970,mode:"hardware",state:"off",laserOn:false,offSinceUnix:off,
      detail:"isolated actual-OFF-shaped fixture",evidenceAfter:evidence,requiresNewRevision:false)
   try JSONEncoder().encode(s).write(to:disabled.directory.appendingPathComponent("status.json"),options:.atomic);disabled.tick()
  }
  try offReceipt(.init(streamEpoch:first.streamEpoch,frameID:first.frameID,timestampSource:"cameraPresentation"))
  disabled.showAgain();check(!disabled.gameFaultNeedsRecheck,"Explicit recheck failed")
  disabled.setEnabled(false)
  let new=liveFrame()
  let ticket=disabled.workerPublicationTicket(frame:new,cameraID:"fixture",context:"grid",reference:cal,alignmentNeedsRecovery:false)
  check(ticket != nil,"Disabling after Retry stopped required camera proof publication")
  if let ticket {disabled.frames.offerWorker(image,ticket:ticket,evidence:.init(aligned:cal,handObstructed:false,exposureFailure:false,lightingBlocked:false))}
  disabled.frames.flushSafetyForTesting()
  let safety=(try? Data(contentsOf:disabled.frames.directory.appendingPathComponent("safety.json"))).flatMap {try? JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:$0)}
  check(safety?.frame==new,"Host cannot receive a genuine current-epoch watermark after disable")
  try offReceipt(nil)
  check(!disabled.readyToResumeFaultPausedGame(session:saved.id),"Missing host watermark admitted disabled Resume")
  Thread.sleep(forTimeInterval:0.35)
  _=liveFrame()
  try offReceipt(.init(streamEpoch:new.streamEpoch,frameID:new.frameID,timestampSource:"cameraPresentation"))
  check(disabled.readyToResumeFaultPausedGame(session:saved.id),"Genuine OFF plus fresh post-watermark frame failed disabled Resume")
  let request=try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:Data(contentsOf:disabled.directory.appendingPathComponent("request.json")))
  check(request.action=="off" && !disabled.enabled,"Camera-only proof granted output permission")

  // Exercise ExperimentModel.receiveCameraFrame, including its real worker and
  // safety application. Tests that manually order noteFrame/observeCamera miss
  // the current-frame clearAt dependency at this boundary.
  let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/CoveredBorder")
  struct Metadata:Decodable {let calibration:BoardCalibration}
  let modelCal=try JSONDecoder().decode(Metadata.self,from:Data(contentsOf:fixture.appendingPathComponent("metadata.json"))).calibration
  func photo(_ name:String)->CGImage {CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(fixture.appendingPathComponent(name) as CFURL,nil)!,0,nil)!}
  let clear=photo("000001.png"),hand=photo("000011.png")
  // This is a lifecycle/authority test, not a Vision model qualification.
  // Deterministic poses keep it runnable where sandboxed Vision cannot allocate
  // its pixel buffer; the production detector and outline worker still run.
  let pipeline=CameraAnalysisPipeline(handPose:{image,_ in
   image === hand ? .init(hands:[(0..<8).map{.init(id:String($0),x:8,y:8,confidence:1)}],reliable:true)
                  : .init(hands:[],reliable:true)
  })
  let model=IsolatedExperimentModel.make(automaticGridDetection:false,restoreViewSettings:false,cameraAnalysis:pipeline)
  model.playMode = .ai;model.soundMode = .off;model.recoverySpeechEnabled=false;model.recorder.clock.audible=false
  model.diagnosticSettings.enabled=false;model.tracksCameraMotion=false
  model.calibration=modelCal;model.corners=modelCal.corners;model.running=true;model.cameraState = .live;model.frozen=false
  model.ai.laser.setEnabled(true)
  func feed(_ image:CGImage,count:Int) {
   for _ in 0..<count {
    let capture=ProcessInfo.processInfo.systemUptime
    model.receiveCameraFrame(image,capturedAt:capture,frameTimestamp:.init(capturedAt:capture,arrivedAt:capture,source:"cameraPresentation",presentationSeconds:capture))
    RunLoop.main.run(until:Date().addingTimeInterval(0.25))
   }
  }
  func waitFor(_ predicate:()->Bool,feeding image:CGImage,limit:Int=48)->Bool {
   for _ in 0..<limit {
    if predicate() {return true}
    feed(image,count:1)
   }
   return predicate()
  }
  let initialCameraReady=waitFor({
   model.ai.laser.cameraContext != nil && model.ai.laser.canConfirmPhysicalOffWithCamera() &&
    model.lastVerifiedLiveFrameAt.map{ProcessInfo.processInfo.systemUptime-$0<1}==true
  },feeding:clear)
  check(initialCameraReady,"Actual model did not reach healthy camera context from fresh clear presentation frames")
  let session=PhysicalLaserGuidance.PlaySession(source:"ai",session:UUID(),size:19)
  let preOffEpoch=model.ai.laser.frames.streamEpoch
  model.ai.laser.setEnabled(false)
  let offEpoch=model.ai.laser.frames.streamEpoch
  check(offEpoch != preOffEpoch,"Manual OFF did not revoke the previous camera stream epoch")
  let barrier=ProcessInfo.processInfo.systemUptime
  let beforeOffFrameCount=model.frameCount
  check(model.ai.laser.confirmPhysicalLaserOff(session:session),"Actual model lacks camera context for explicit physical-off confirmation")
  check(model.ai.laser.manualPlacementAuthority(session:session)==nil,"Manual OFF reused a pre-barrier frame")
  let postOffReady=waitFor({
   guard model.frameCount>beforeOffFrameCount,let captured=model.lastVerifiedLiveFrameAt,
         captured>barrier+0.3,let authority=model.ai.laser.manualPlacementAuthority(session:session) else {return false}
   return authority.epoch==model.ai.laser.frames.streamEpoch && authority.epoch==offEpoch &&
    authority.capturedAt>=barrier+0.3 && authority.frameID>0
  },feeding:clear)
  check(postOffReady,"Fresh current-epoch camera evidence did not grant scoped manual OFF authority")
  let handStartFrameCount=model.frameCount
  let beforeHand=model.ai.laser.manualPlacementAuthority(session:session)
  let handProcessed=waitFor({
   model.frameCount>handStartFrameCount && model.image === hand &&
    model.aiCameraNotice?.hasPrefix("Hand in view.") == true
  },feeding:hand)
  check(handProcessed,"Model did not report a hand obstruction on the supplied frame")
  check(beforeHand.map{(0..<1.5).contains(ProcessInfo.processInfo.systemUptime-$0.capturedAt)}==true,
        "The previous clear frame expired before revocation could be tested")
  check(model.lastVerifiedLiveFrameAt==nil && model.observation==nil,
        "A processed obstruction retained the previous verified observation")
  check(model.ai.laser.manualPlacementAuthority(session:session)==nil,
        "Manual mode retained camera authority through a processed hand obstruction")
  if let beforeHand {
   check(model.ai.laser.manualPlacementAuthority(session:session,capturedAt:beforeHand.capturedAt)==nil,
         "An obstruction left the previously cleared frame authorized")
  }
  check(model.ai.laser.hasManualPhysicalOff(session:session) && !model.ai.laser.enabled,
        "Obstruction changed the physical-OFF confirmation or enabled guidance")
  let handEndFrameCount=model.frameCount
  let recoveryBarrier=ProcessInfo.processInfo.systemUptime
  let recovered=waitFor({
   guard model.frameCount>handEndFrameCount,let captured=model.lastVerifiedLiveFrameAt,
         captured>recoveryBarrier+0.3,let authority=model.ai.laser.manualPlacementAuthority(session:session) else {return false}
   return authority.epoch==model.ai.laser.frames.streamEpoch && authority.epoch==offEpoch &&
    authority.capturedAt>recoveryBarrier && authority.capturedAt>=barrier+0.3
  },feeding:clear)
  check(recovered,"Fresh clear camera frames did not restore scoped manual OFF authority after hand revocation")
  check(model.lastVerifiedLiveFrameAt.map{ProcessInfo.processInfo.systemUptime-$0<1}==true,"Actual model did not recover clear camera-only observations")
  check(model.ai.snapshot==nil && model.recorder.moveCount==0,"Offline model replay created a game or accepted fixture stones")
  print("\(failures==0 ? "PASS":"FAIL") \(checks) camera-only broker/model continuation checks (\(failures) failures)")
  if failures>0 {exit(1)}
 }
}
