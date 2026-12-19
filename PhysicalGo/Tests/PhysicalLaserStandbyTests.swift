// Real app controller, guidance and frame-broker regression; no devices or camera.
import Foundation
@main struct PhysicalLaserStandbyTests {
 @MainActor static func main() throws {
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("laser-standby-"+UUID().uuidString)
  defer {try? FileManager.default.removeItem(at:root)}
  var checks=0
  func check(_ value:Bool,_ why:String) {precondition(value,why);checks+=1}
  final class Clock {var now=100.0;var wall=1000.0}
  let clock=Clock()
  let limit=PhysicalGuidanceContract.driverStatusMaxAgeSeconds
  func fixture(_ name:String)->PhysicalLaserGuidance {
   PhysicalLaserGuidance(directory:root.appendingPathComponent(name),automatic:false,wallTime:{clock.wall},uptime:{clock.now})
  }
  func request(_ laser:PhysicalLaserGuidance)->PhysicalLaserGuidance.Request {
   try! JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:Data(contentsOf:laser.directory.appendingPathComponent("request.json")))
  }
  func frame(_ laser:PhysicalLaserGuidance,hand:Bool?=false,valid:Bool=true) {
   clock.now+=0.1;clock.wall+=0.1
   let f=PhysicalLaserFrameBroker.Frame(streamEpoch:laser.frames.streamEpoch,frameID:100,capturedAtUptime:clock.now,arrivedAtUptime:clock.now,capturedAtUnix:clock.wall,timestampSource:"cameraPresentation",presentationSeconds:clock.now)
   laser.noteFrame(f);laser.observeCamera(hand:hand,valid:valid,capturedAt:clock.now,now:clock.now,context:"camera/grid")
  }
  func status(_ laser:PhysicalLaserGuidance,state:String="off",capable:Bool=true,mutate:((inout PhysicalLaserGuidance.DriverStatus)->Void)?=nil) throws {
   let r=request(laser)
   let dark=state=="holding" || state=="cooling"
   let evidence=PhysicalLaserGuidance.EvidenceAfter(streamEpoch:laser.frames.streamEpoch,frameID:1,timestampSource:"cameraPresentation")
   var s=PhysicalLaserGuidance.DriverStatus(schemaVersion:r.schemaVersion,producer:laser.producer,sequence:r.sequence,updatedAtUnix:clock.wall,mode:"hardware",state:state,laserOn:false,offSinceUnix:state=="off" ? clock.wall-1:nil,detail:state,evidenceAfter:state=="off" ? evidence:nil,setupId:"setup-1",capabilities:capable ? ["darkMotorStandbyV1","capturedStoneIndication","stoneCenteringWiggle"]:[],playSession:r.playSession,cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,motorsHeld:state=="holding",motorBusPowered:dark,beamOffSinceUnix:dark ? clock.wall-1:nil,darkEvidenceAfter:dark ? evidence:nil,thermal:.init(policy:state=="cooling" ? "cooling":"warm_hold",sampleSequence:1,receivedAtUnix:clock.wall,sampleAgeUpperMs:100,baseC:20,tiltC:21,maxBaseC:22,maxTiltC:23,baseTrendCPerMinute:0.2,tiltTrendCPerMinute:-0.1,unavailableReason:dark ? nil:"power_off"))
   mutate?(&s)
   try JSONEncoder().encode(s).write(to:laser.directory.appendingPathComponent("status.json"),options:.atomic);laser.tick()
  }
  func change(_ s:inout PhysicalLaserGuidance.DriverStatus,_ fields:[String:Any]) {
   var object=try! JSONSerialization.jsonObject(with:JSONEncoder().encode(s)) as! [String:Any]
   for (key,value) in fields {object[key]=value}
   s=try! JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:JSONSerialization.data(withJSONObject:object))
  }
  let session=PhysicalLaserGuidance.PlaySession(source:"ai",session:UUID(),size:9)
  func activate(_ laser:PhysicalLaserGuidance,play:PhysicalLaserGuidance.PlaySession?=nil) throws {
   laser.setPlaySession(play ?? session);laser.setStandbyEnabled(true);laser.setEnabled(true);frame(laser)
   check(request(laser).schemaVersion==1 && request(laser).action=="off","Initial legacy OFF discovers capability")
   try status(laser)
   check(request(laser).schemaVersion==2 && request(laser).action=="off","Capability requires new schema2 OFF handshake")
   try status(laser)
   check(request(laser).action=="standby" && request(laser).target==nil && request(laser).retainOnly==false,"Fresh schema2 true OFF permits clear standby")
   try status(laser,state:"holding")
  }
  // OFF remains an action, not a diagnosis. Expose the exact current gate
  // without changing the request reason or bypassing full-OFF negotiation.
  let diagnostic=fixture("admission-diagnostic")
  diagnostic.setPlaySession(session);diagnostic.setStandbyEnabled(true);diagnostic.setEnabled(true);frame(diagnostic)
  try status(diagnostic)
  check(diagnostic.admissionBlocker == .awaitingFullOFF && request(diagnostic).action=="off","Schema2 negotiation explicitly waits for its own full OFF")
  try status(diagnostic);try status(diagnostic,state:"holding")
  check(diagnostic.admissionBlocker==nil,"Current healthy full OFF and camera admit holding")
  let preGap=clock.now
  clock.now+=0.71;clock.wall+=0.71;try status(diagnostic,state:"holding")
  check(diagnostic.admissionBlocker == .cameraStale && request(diagnostic).action=="standby" &&
        request(diagnostic).retainOnly==true,"Stale optics block admission while authenticated stationary darkness can be retained")
  try status(diagnostic,state:"holding")
  check(!diagnostic.acceptsObservation(capturedAt:preGap,now:clock.now),"Retained standby cannot revive the stale clear frame")
  frame(diagnostic);try status(diagnostic,state:"holding")
  check(diagnostic.admissionBlocker==nil && request(diagnostic).action=="standby" &&
        request(diagnostic).retainOnly==false,"Fresh clear frame restores ordinary standby permission")
  diagnostic.setTarget(.init(source:"ai",session:UUID(),moveNumber:1,size:9,row:1,col:1,black:true,decisionReceivedAtUnix:clock.wall))
  check(diagnostic.admissionBlocker == .targetScope && request(diagnostic).action=="off","A foreign target reports the scope gate")
  diagnostic.setTarget(nil);try status(diagnostic);frame(diagnostic);try status(diagnostic,state:"holding")
  diagnostic.cameraStreamChanged();frame(diagnostic);try status(diagnostic)
  check(diagnostic.admissionBlocker == .standbyFault("camera_stream_changed") && request(diagnostic).action=="off","Fresh new-epoch frames and healthy OFF cannot erase the explicit stream latch")
  diagnostic.showAgain()
  check(request(diagnostic).action=="off","Retry revokes old admission and still requests OFF")
  try status(diagnostic);try status(diagnostic);try status(diagnostic);frame(diagnostic)
  check(diagnostic.admissionBlocker==nil && request(diagnostic).action=="standby","Explicit Retry plus newly matched OFF can re-admit the current scope")
  // Replay O15's ordering with expired thermal evidence: native sees the
  // camera timeout first, and recovery must obtain full OFF before rearming.
  let pendingTarget=PhysicalLaserGuidance.Target(source:"ai",session:session.session,moveNumber:14,size:9,row:5,col:4,black:false,decisionReceivedAtUnix:clock.wall)
  func safetyFrame(_ laser:PhysicalLaserGuidance,id:UInt64,after:Double,age:Double=0,
                   hand:Bool?,valid:Bool,context:String="camera/grid") {
   clock.now+=after;clock.wall+=after
   let capturedAt=clock.now-age
   let f=PhysicalLaserFrameBroker.Frame(streamEpoch:laser.frames.streamEpoch,frameID:id,capturedAtUptime:capturedAt,
     arrivedAtUptime:clock.now,capturedAtUnix:clock.wall-age,timestampSource:"cameraPresentation",presentationSeconds:capturedAt)
   laser.observeCameraFrame(f,hand:hand,valid:valid,now:clock.now,context:context)
  }
  // D6 reached dark powered hand standby, then frames 409 and 410 lost the
  // verdict for 173ms. Replay their capture ages and nearly simultaneous delivery.
  // Check both receipt orderings across the hand standby revision.
  for handAcknowledged in [true,false] {
   let x=fixture("D6-hand-gap-\(handAcknowledged)");try activate(x)
   x.setTarget(pendingTarget)
   safetyFrame(x,id:408,after:0.200,age:0.190338,hand:true,valid:true)
   let handStandby=request(x)
   check(handStandby.action=="standby" && handStandby.retainOnly==true,"D6 starts with retain-only hand standby")
   if handAcknowledged {try status(x,state:"holding")}
   for (id,interval,age) in [(UInt64(409),0.103779,0.201067),(410,0.000084,0.090263)] {
    safetyFrame(x,id:id,after:interval,age:age,hand:nil,valid:false)
    let r=request(x)
    check(x.admissionBlocker == .cameraStale && r.action=="standby" && r.retainOnly==true &&
          r.sequence==handStandby.sequence && r.streamEpoch==handStandby.streamEpoch &&
          r.cameraContext==handStandby.cameraContext && r.playSession==handStandby.playSession &&
          r.target==nil && r.cameraRecovery==nil && x.target==pendingTarget,
          "Unknown verdict keeps the same dark holding request and pending move")
    let stamp=clock.now-age
    x.verifyEmptyTarget(capturedAt:stamp,now:clock.now)
    check(!x.acceptsObservation(capturedAt:stamp,now:clock.now) && request(x).sequence==r.sequence,
          "Invalid evidence grants no recognition or point authority")
   }
   try status(x,state:"holding")
   safetyFrame(x,id:411,after:0.173181,age:0.170316,hand:false,valid:true)
   let clearStandby=request(x)
   check(clearStandby.action=="standby" && clearStandby.retainOnly==false && clearStandby.sequence>handStandby.sequence,
         "Fresh withdrawal permits normal standby under a new revision")
   x.verifyEmptyTarget(capturedAt:clock.now-0.170316,now:clock.now)
   check(request(x).action=="standby","First clear view cannot use a retained revision's dark receipt to start guidance")
  }
  // White's turn has no placement target. An invalid overall reading still
  // blocks all actions even when its fresh hand verdict is positive.
  for positive in [true,false] {
   let x=fixture("targetless-dark-hand-\(positive)");try activate(x)
   for index in 0..<18 {
    safetyFrame(x,id:UInt64(400+index),after:0.16,age:0.095,hand:positive ? true:nil,valid:false)
    if request(x).action=="standby" {try status(x,state:"holding")}
    check(!x.acceptsObservation(capturedAt:clock.now-0.095,now:clock.now),
          "A hand on an invalid view grants no recognition authority")
   }
   let r=request(x)
   check(r.target==nil && r.action==(positive ? "standby":"off"),
         "A fresh positive hand maintains targetless standby. Unknown camera evidence expires.")
  }
  do {
   let x=fixture("online-dark-gap")
   let online=PhysicalLaserGuidance.PlaySession(source:"online",session:UUID(),size:9)
   try activate(x,play:online)
   safetyFrame(x,id:408,after:0.10,hand:true,valid:true)
   check(request(x).action=="standby" && request(x).retainOnly==true,"Online play still supports ordinary hand standby")
   try status(x,state:"holding")
   safetyFrame(x,id:409,after:0.10,hand:nil,valid:false)
   check(request(x).action=="off" && x.admissionBlocker == .cameraStale,"Online standby still requests full OFF on unknown camera evidence")
  }
  for stop in ["cooling","arming","setup","thermal","context","epoch","session","pause","fault"] {
   let x=fixture("dark-gap-stop-\(stop)");try activate(x)
   if stop=="cooling" || stop=="arming" {try status(x,state:stop)}
   if stop=="setup" {try status(x,state:"holding",mutate:{$0.setupId="different-setup"})}
   if stop=="thermal" {try status(x,state:"holding",mutate:{$0.thermal?.sampleAgeUpperMs=limit*1000+1})}
   safetyFrame(x,id:409,after:0.087,hand:nil,valid:false)
   if stop=="context" {safetyFrame(x,id:410,after:0.087,hand:nil,valid:false,context:"different-camera/grid")}
   if stop=="epoch" {x.cameraStreamChanged()}
   if stop=="session" {x.setPlaySession(.init(source:"ai",session:UUID(),size:9))}
   if stop=="pause" {x.setPlaySession(nil)}
   if stop=="fault" {try status(x,state:"fault",mutate:{$0.reasonCode="controller_fault";$0.requiresNewRevision=true})}
   check(request(x).action=="off","Camera gap must not preserve standby after \(stop)")
  }
  let localDelay=fixture("native-camera-delay");try activate(localDelay)
  localDelay.setTarget(pendingTarget);frame(localDelay);try status(localDelay,state:"holding")
  localDelay.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(localDelay).action=="point","Camera-delay fixture starts an admitted point")
  try status(localDelay,state:"adequate",mutate:{$0.motorBusPowered=true;$0.thermal?.unavailableReason=nil})
  let failedRevision=localDelay.sequence
  clock.now+=0.71;clock.wall+=0.71
  try status(localDelay,state:"adequate",mutate:{
   $0.motorBusPowered=true;$0.thermal?.unavailableReason=nil;$0.thermal?.sampleAgeUpperMs=limit*1000+1
  })
  let coldRecovery=request(localDelay)
  check(localDelay.recoveringCamera && coldRecovery.action=="off" && coldRecovery.reason=="camera_frame_stale" &&
        coldRecovery.cameraRecovery==nil,"Native-first timeout without fresh thermal evidence enters cold recovery")
  let recoveryRevision=localDelay.sequence
  try status(localDelay,state:"fault",mutate:{change(&$0,["sequence":failedRevision]);$0.reasonCode="camera_frame_stale";$0.requiresNewRevision=true})
  check(localDelay.sequence==recoveryRevision && localDelay.recoveringCamera,"Late old-revision fault cannot restart recovery")
  frame(localDelay);localDelay.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(localDelay).action=="off" && localDelay.recoveringCamera,"Fresh pixels without a current full-OFF receipt cannot recover")
  try status(localDelay)
  let offData=try Data(contentsOf:localDelay.directory.appendingPathComponent("status.json"))
  let off=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:offData)
  for index in 0..<7 {
   // Stable OFF barrier/watermark, advancing fresh dark camera witnesses.
   var refreshed=try JSONSerialization.jsonObject(with:JSONEncoder().encode(off)) as! [String:Any]
   refreshed["updatedAtUnix"]=clock.wall+0.1
   try JSONSerialization.data(withJSONObject:refreshed).write(to:localDelay.directory.appendingPathComponent("status.json"),options:.atomic)
   frame(localDelay)
   if index<2 {localDelay.verifyMoveTarget(capturedAt:clock.now,now:clock.now)}
   check(request(localDelay).action=="off","Targetful camera recovery never inserts a standby preparation")
  }
  localDelay.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(localDelay).action=="point" && localDelay.target==pendingTarget && !localDelay.recoveringCamera,"Fresh target evidence resumes the preserved move directly")
  localDelay.setEnabled(false);try status(localDelay)

  do {
   let x=fixture("accepted-point")
   try activate(x)
   let old=PhysicalLaserGuidance.Target(source:"ai",session:session.session,moveNumber:7,size:9,row:6,col:5,black:true,decisionReceivedAtUnix:clock.wall)
   x.setTarget(old);frame(x);try status(x,state:"holding")
   let prior=request(x)
   check(prior.action=="standby" && prior.completedTarget==nil,"Holding before acceptance must retain the work deadline")
   x.confirmAcceptedPoint(old)
   let accepted=request(x)
   check(accepted.action=="standby" && accepted.sequence>prior.sequence && accepted.reason=="point_accepted" &&
         accepted.completedTarget==old.cameraRecoveryIdentity && accepted.target==nil,"Acceptance while already holding names the exact completed target on a new revision")
   try status(x,state:"holding")
   check(request(x).completedTarget==accepted.completedTarget,"Heartbeats preserve the completion marker")
   x.setTarget(.init(source:"ai",session:session.session,moveNumber:9,size:9,row:4,col:6,black:true,decisionReceivedAtUnix:clock.wall))
   check(request(x).completedTarget==nil && request(x).sequence>accepted.sequence,"A successor removes the marker on its own revision")
  }
  let l=fixture("normal")
  check(!l.standbyEnabled,"Persistent holding is opt-in and initially off")
  try activate(l)
  check(l.mayHaveMotorSession,"Dark holding tracks live motor session independently of beam")
  check(l.motorMessage=="Holding · laser off" && l.temperatureMessage.contains("20°C") && l.temperatureMessage.contains("max 22°C"),"Fresh physical holding and current/max/trend displayed")
  check(l.acceptsObservation(capturedAt:clock.now,now:clock.now),"Matching fresh powered darkness permits recognition")
  let seq=l.sequence;frame(l,hand:true)
  check(request(l).action=="standby" && request(l).retainOnly==true && l.sequence>seq,"Hand creates distinct immutable retain-only revision")
  try status(l,state:"holding")
  frame(l,hand:false)
  check(request(l).retainOnly==false,"Clear observation creates new normal standby permission")
  try status(l,state:"cooling")
  check(l.motorMessage=="Cooling · motors released" && l.acceptsObservation(capturedAt:clock.now,now:clock.now),"Cooling is released yet powered dark evidence, not OFF")
  l.setEnabled(false)
  check(request(l).schemaVersion==2 && request(l).action=="off" && l.mayHaveMotorSession,"Disable keeps schema2 OFF renewal until actual power-off")
  try status(l,state:"holding")
  check(l.mayHaveMotorSession && request(l).action=="off","Darkness cannot acknowledge disable")
  try status(l)
  check(!l.mayHaveMotorSession && request(l).schemaVersion==1,"Full OFF completes shutdown before legacy fallback")
  check(l.temperatureMessage=="Temperature unavailable","Powered-off cached readings are not current temperatures")

  for shutdown in ["pause","disable","holding-toggle"] {
   let x=fixture("transition-"+shutdown);try activate(x)
   if shutdown=="pause" {x.setPlaySession(nil)}
   else if shutdown=="disable" {x.setEnabled(false)}
   else {x.setStandbyEnabled(false)}
   for _ in 0..<18 {
    try status(x,state:"transitioning",mutate:{change(&$0,["laserOn":true,"illuminationConfirmed":false,"motorsHeld":NSNull(),"motorBusPowered":NSNull()])})
    frame(x)
    check(request(x).action=="off" && x.mayHaveMotorSession && !x.holdingInterrupted,"Closing handoff renews OFF without falsely latching scope: \(shutdown)")
    check(!x.acceptsObservation(capturedAt:clock.now,now:clock.now),"Closing transition never supplies dark evidence")
   }
   try status(x)
   check(!x.mayHaveMotorSession && request(x).schemaVersion==1 && !x.holdingInterrupted,"Only full OFF completes \(shutdown) handoff without fault")
  }

  // Each unsafe receipt is tested against a newly admitted real controller so a
  // fault latch cannot accidentally make subsequent rejection cases vacuous.
  let cases:[(String,(inout PhysicalLaserGuidance.DriverStatus)->Void)]=[
   ("missing capability",{$0.capabilities=[]}),
   ("simulation holding",{change(&$0,["mode":"simulation"])}),
   ("insufficient optical flush",{$0.beamOffSinceUnix=clock.wall-0.1}),
   ("wrong session",{$0.playSession = .init(source:"ai",session:UUID(),size:9)}),
   ("wrong context",{$0.cameraContext="other"}),
   ("wrong epoch",{$0.streamEpoch=UUID()}),
   ("wrong setup",{$0.setupId="other"}),
   ("old watermark",{$0.darkEvidenceAfter = .init(streamEpoch:UUID(),frameID:1,timestampSource:"cameraPresentation")}),
   ("same frame",{$0.darkEvidenceAfter = .init(streamEpoch:$0.streamEpoch!,frameID:100,timestampSource:"cameraPresentation")}),
   ("callback without bound",{$0.darkEvidenceAfter = .init(streamEpoch:$0.streamEpoch!,frameID:1,timestampSource:"callback")}),
   ("missing thermal age",{$0.thermal?.sampleAgeUpperMs=nil}),
   ("stale thermal",{$0.thermal?.sampleAgeUpperMs=limit*1000+1}),
   ("missing thermal",{$0.thermal=nil}),
   ("future thermal receipt",{$0.thermal?.receivedAtUnix=clock.wall+1}),
   ("inconsistent thermal age",{$0.thermal?.receivedAtUnix=clock.wall-0.4;$0.thermal?.sampleAgeUpperMs=100}),
   ("stale receipt",{$0 = .init(schemaVersion:$0.schemaVersion,producer:$0.producer,sequence:$0.sequence,updatedAtUnix:clock.wall-limit-0.01,mode:$0.mode,state:$0.state,laserOn:false,offSinceUnix:nil,detail:"stale")}),
   ("temperature unavailable",{$0.thermal?.unavailableReason="stale"}),
   ("50C trip",{$0.thermal?.tiltC=50}),
   ("missing held confirmation",{$0.motorsHeld=nil}),
   ("bus off in holding",{$0.motorBusPowered=false}),
   ("old revision",{$0 = .init(schemaVersion:$0.schemaVersion,producer:$0.producer,sequence:$0.sequence-1,updatedAtUnix:clock.wall,mode:$0.mode,state:"holding",laserOn:false,offSinceUnix:nil,detail:"old")})
  ]
  for (name,mutation) in cases {
   let x=fixture(name);try activate(x)
   check(x.acceptsObservation(capturedAt:clock.now,now:clock.now),"Case starts with accepted dark evidence: \(name)")
   try status(x,state:"holding",mutate:mutation)
   check(!x.acceptsObservation(capturedAt:clock.now,now:clock.now),"Reject unsafe powered darkness: \(name)")
   if name.contains("thermal") || name=="temperature unavailable" || name=="50C trip" {
    check(request(x).action=="off" && x.holdingInterrupted,"Bad thermal receipt also stops motor permission: \(name)")
   }
  }
  let trip=fixture("trip-ui");try activate(trip)
  try status(trip,state:"holding",mutate:{$0.thermal?.baseC=50;$0.thermal?.maxBaseC=50})
  check(request(trip).action=="off" && trip.holdingInterrupted,"Valid 50C trip remains an immediate OFF latch")
  check(trip.temperatureMessage.contains("50°C") && trip.motorMessage.contains("stopped"),"Fresh trip reading stays visible with stopped message")
  try status(trip)
  check(trip.temperatureMessage=="Temperature unavailable","Full OFF cannot present retained trip temperature as live")
  let sim=fixture("sim-discovery");sim.setPlaySession(session);sim.setStandbyEnabled(true);sim.setEnabled(true);frame(sim)
  try status(sim,mutate:{change(&$0,["mode":"simulation"])})
  check(request(sim).schemaVersion==1 && !sim.standbyAvailable,"Simulation cannot advertise a commissioned hardware holding capability")
  let falseOff=fixture("sim-off");try activate(falseOff);falseOff.setEnabled(false)
  try status(falseOff,mutate:{change(&$0,["mode":"simulation"])})
  check(falseOff.mayHaveMotorSession && request(falseOff).schemaVersion==2,"Simulation OFF cannot complete hardware motor shutdown")
  try status(falseOff);check(!falseOff.mayHaveMotorSession,"Hardware OFF completes the retained shutdown")
  let initialFault=fixture("initial-fault");initialFault.setPlaySession(session);initialFault.setStandbyEnabled(true);initialFault.setEnabled(true);frame(initialFault)
  try status(initialFault,mutate:{$0.requiresNewRevision=true;$0.reasonCode="driver_fault"})
  check(request(initialFault).schemaVersion==1 && request(initialFault).action=="off" && initialFault.holdingInterrupted,"Initial true OFF fault cannot be bypassed by schema negotiation")
  try status(initialFault);check(request(initialFault).schemaVersion==1,"Healthy heartbeat alone cannot clear initial fault latch")
  initialFault.showAgain();try status(initialFault)
  check(request(initialFault).schemaVersion==2 && request(initialFault).action=="off","Explicit retry still requires full schema2 OFF handshake")

  let stateFault=fixture("initial-state-fault");stateFault.setPlaySession(session);stateFault.setStandbyEnabled(true);stateFault.setEnabled(true);frame(stateFault)
  try status(stateFault,state:"fault")
  check(stateFault.holdingInterrupted && request(stateFault).action=="off","Initial fault state does not depend on optional requiresNewRevision flag")
  try status(stateFault)
  check(request(stateFault).schemaVersion==1 && stateFault.holdingInterrupted,"Later healthy OFF cannot erase initial explicit fault state")

  func elapsed(_ x:PhysicalLaserGuidance,state:String,ticks:Int) throws {
   for _ in 0..<ticks {
    clock.now+=0.4;clock.wall+=0.4;frame(x)
    try status(x,state:state,mutate:{if state=="arming" {$0.thermal?.unavailableReason="bootstrap"}})
   }
  }
  func hostRearmReceipt(_ name:String,_ x:PhysicalLaserGuidance)throws {
   let folder=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/GuidanceHandRearming")
   var d=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:Data(contentsOf:folder.appendingPathComponent(name+".json")))
   let r=request(x),shift=clock.wall-d.updatedAtUnix
   change(&d,["producer":x.producer.uuidString,"sequence":r.sequence,"updatedAtUnix":clock.wall])
   d.playSession=r.playSession;d.cameraContext=r.cameraContext;d.streamEpoch=r.streamEpoch;d.setupId="setup-1"
   if let off=d.beamOffSinceUnix {d.beamOffSinceUnix=off+shift}
   if let received=d.thermal?.receivedAtUnix {d.thermal?.receivedAtUnix=received+shift}
   if let e=d.darkEvidenceAfter {d.darkEvidenceAfter = .init(streamEpoch:x.frames.streamEpoch,frameID:e.frameID,timestampSource:e.timestampSource,callbackFlushSeconds:e.callbackFlushSeconds)}
   try JSONEncoder().encode(d).write(to:x.directory.appendingPathComponent("status.json"),options:.atomic);x.tick()
  }
  let rearm=fixture("mature-hand-rearm");try activate(rearm)
  try elapsed(rearm,state:"holding",ticks:32)
  rearm.setTarget(.init(source:"ai",session:session.session,moveNumber:4,size:9,row:7,col:3,black:false,decisionReceivedAtUnix:clock.wall))
  frame(rearm);try status(rearm,state:"holding");rearm.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(rearm).action=="point","Mature healthy session accepts the new authoritative point")
  try status(rearm,state:"approaching",mutate:{$0.motorBusPowered=true;$0.thermal?.unavailableReason=nil})
  frame(rearm,hand:true)
  check(request(rearm).retainOnly==true,"Hand revokes the point into retain-only standby")
  try hostRearmReceipt("transitioning",rearm)
  frame(rearm,hand:false)
  try hostRearmReceipt("rearming",rearm)
  check(!rearm.holdingInterrupted && !rearm.gameFaultNeedsRecheck && request(rearm).action=="standby","New matched cold admission after hand OFF does not inherit the mature hold's age")
  check(!rearm.acceptsObservation(capturedAt:clock.now,now:clock.now),"New cold admission still supplies no optical darkness evidence")
  try elapsed(rearm,state:"arming",ticks:20)
  check(!rearm.holdingInterrupted,"The new admission retains its own bounded budget after ten seconds")
  try hostRearmReceipt("holding",rearm)
  try elapsed(rearm,state:"holding",ticks:32)
  check(!rearm.holdingInterrupted,"Healthy admissible holding completes the later admission episode")

  let late=fixture("warm-prolonged-arming");try activate(late);try elapsed(late,state:"holding",ticks:32)
  try hostRearmReceipt("rearming",late)
  for i in 0..<25 {
   try elapsed(late,state:"arming",ticks:1)
   if i==10 {late.setTarget(.init(source:"ai",session:session.session,moveNumber:5,size:9,row:1,col:1,black:true,decisionReceivedAtUnix:clock.wall))}
  }
  check(late.holdingInterrupted && late.gameFaultRecheckReason=="arming_timeout" && request(late).action=="off","A later cold admission still expires at twelve seconds despite target revision churn")

  for invalid in ["old-revision","stale","foreign"] {
   let x=fixture("mature-"+invalid);try activate(x);try elapsed(x,state:"holding",ticks:32)
   try status(x,state:"arming",mutate:{d in
    d.thermal?.unavailableReason="bootstrap"
    if invalid=="old-revision" {change(&d,["sequence":d.sequence-1])}
    if invalid=="stale" {change(&d,["updatedAtUnix":clock.wall-limit-0.01])}
    if invalid=="foreign" {change(&d,["producer":UUID().uuidString])}
   })
   check(x.gameFaultRecheckReason != "arming_timeout","Unowned or stale arming cannot diagnose an old admission timeout: \(invalid)")
   if invalid=="old-revision" {check(!x.holdingInterrupted,"Old-revision arming cannot retrospectively latch a healthy mature hold")}
   else {check(x.holdingInterrupted && request(x).action=="off","Lost current status retains the independent fail-closed link guard: \(invalid)")}
  }

  let reset=fixture("rearm-full-off-reset");try activate(reset);try elapsed(reset,state:"holding",ticks:32)
  try hostRearmReceipt("rearming",reset);try elapsed(reset,state:"arming",ticks:16)
  reset.setEnabled(false);try status(reset)
  check(!reset.mayHaveMotorSession && request(reset).schemaVersion==1,"Genuine full OFF closes an unfinished arming episode")
  reset.setEnabled(true);frame(reset);try status(reset);try status(reset)
  try status(reset,state:"arming",mutate:{$0.thermal?.unavailableReason="bootstrap"})
  try elapsed(reset,state:"arming",ticks:20)
  check(!reset.holdingInterrupted,"A new powered request after full OFF receives a fresh bounded admission budget")
  try elapsed(reset,state:"arming",ticks:5)
  check(reset.gameFaultRecheckReason=="arming_timeout" && request(reset).action=="off","Full OFF reset never removes the next twelve-second admission limit")

  func beginArming(_ name:String) throws -> PhysicalLaserGuidance {
   let x=fixture(name);x.setPlaySession(session);x.setStandbyEnabled(true);x.setEnabled(true);frame(x);try status(x);try status(x)
   try status(x,state:"arming",mutate:{$0.thermal?.unavailableReason="bootstrap"})
   return x
  }
  for terminal in ["holding","off"] {
   let x=try beginArming("deadline-terminal-"+terminal)
   clock.now+=12;clock.wall+=12
   try status(x,state:terminal)
   check(x.gameFaultRecheckReason != "arming_timeout","Authenticated \(terminal) at the cold deadline is consumed before timeout")
  }
  let invalidTerminal=try beginArming("deadline-invalid-terminal")
  clock.now+=12;clock.wall+=12
  try status(invalidTerminal,state:"holding",mutate:{$0.thermal?.unavailableReason="stale"})
  check(invalidTerminal.holdingInterrupted && request(invalidTerminal).action=="off","Invalid terminal thermal evidence cannot end admission or bypass fail-closed shutdown")
  func monitoredArming(_ x:PhysicalLaserGuidance,_ sample:Int,mutate:((inout PhysicalLaserGuidance.DriverStatus)->Void)?=nil) throws {
   try status(x,state:"arming",mutate:{d in
    d.motorBusPowered=true;d.illuminationConfirmed=false;d.thermal?.unavailableReason=nil
    d.thermal?.sampleSequence=sample;d.thermal?.controllerSession="ABCDEF01"
    d.thermal?.controllerGeneration=1;d.thermal?.controllerEpoch=1
    mutate?(&d)
   })
  }
  let liveAdmission=try beginArming("live-monitored-admission")
  for sample in 2...29 {
   clock.now+=0.4;clock.wall+=0.4;frame(liveAdmission);try monitoredArming(liveAdmission,sample,mutate:{d in
    d.thermal?.controllerEpoch=sample==2 ? 2:sample==3 ? 3:4
   })
  }
  check(!liveAdmission.holdingInterrupted && request(liveAdmission).action=="standby","Fresh same-controller monitoring permits dark admission beyond12s")
  check(!liveAdmission.acceptsObservation(capturedAt:clock.now,now:clock.now),"Admission grace is never board observation or illumination authority")
  for sample in 30...34 {
   clock.now+=0.4;clock.wall+=0.4;frame(liveAdmission);try monitoredArming(liveAdmission,sample,mutate:{$0.thermal?.controllerEpoch=4})
  }
  check(liveAdmission.holdingInterrupted && request(liveAdmission).action=="off","Monitoring cannot extend the original16s admission ceiling")
  for invalid in ["old-sequence","controller-session","controller-generation","controller-epoch","stale-thermal","unconfirmed-dark"] {
   let x=try beginArming("grace-denied-"+invalid)
   for sample in 2...24 {
    clock.now+=0.4;clock.wall+=0.4;frame(x);try monitoredArming(x,sample)
   }
   clock.now+=0.4;clock.wall+=0.4;frame(x)
   try monitoredArming(x,25,mutate:{d in
    switch invalid {
    case "old-sequence":change(&d,["sequence":d.sequence-1])
    case "controller-session":d.thermal?.controllerSession="ABCDEF02"
    case "controller-generation":d.thermal?.controllerGeneration=2
    case "controller-epoch":d.thermal?.controllerEpoch=2
    case "stale-thermal":d.thermal?.sampleAgeUpperMs=limit*1000+1
    default:d.illuminationConfirmed=nil
    }
   })
   check(x.holdingInterrupted && request(x).action=="off","Invalid current evidence cannot earn deadline grace: \(invalid)")
  }
  for example in ["authenticated","replayed","unexplained","unmatched-state","expired-proof"] {
   let x=try beginArming("cold-ga-to-sb-"+example)
   for sample in 46...69 {
    clock.now+=0.4;clock.wall+=0.4;frame(x);try monitoredArming(x,sample,mutate:{
     $0.thermal?.controllerEpoch=4
     // Keep the predecessor close to expiry across the successor transition.
     if example=="replayed" { $0.thermal?.sampleAgeUpperMs=(limit-0.65)*1000 }
    })
   }
   clock.now+=0.396;clock.wall+=0.396;frame(x)
   let requestBefore=request(x)
   try monitoredArming(x,70,mutate:{d in
    d.thermal?.controllerGeneration=2;d.thermal?.controllerEpoch=7;d.thermal?.sampleAgeUpperMs=137
    if example != "unexplained" {
     d.admissionSuccessor = .init(version:1,controllerSession:"ABCDEF01",fromGeneration:1,fromThermalEpoch:4,
      fromSampleSequence:69,gaReceiptEpoch:5,successorGeneration:2,successorThermalEpoch:7,successorSampleSequence:70,
      sbReceiptEpoch:7,sbReceiptState:example=="unmatched-state" ? "RN10":"HN10",
      stateVerifiedAtUnix:clock.wall-(example=="expired-proof" ? limit+0.001:0.035))
    }
   })
   if example=="authenticated" || example=="replayed" {
    check(!x.holdingInterrupted && request(x).action=="standby" && request(x).sequence==requestBefore.sequence,
     "Authenticated same-operation successor preserves dark arming across observed 12.496s boundary")
    check(!x.acceptsObservation(capturedAt:clock.now,now:clock.now),"Successor proof does not establish darkness for board recognition")
    if example=="replayed" {
     clock.now+=0.17;clock.wall+=0.17;x.tick()
     check(x.holdingInterrupted && request(x).action=="off","Exact successor status replay cannot recharge preceding monitor freshness")
    } else {
     frame(x)
     try status(x,state:"holding",mutate:{d in
      d.thermal?.controllerGeneration=2;d.thermal?.controllerEpoch=7;d.thermal?.sampleSequence=71
     })
     check(!x.holdingInterrupted && request(x).action=="standby","Only authenticated holding ends the arming deadline")
    }
   } else {
    check(x.gameFaultRecheckReason=="arming_timeout" && request(x).action=="off",
     "Unexplained or invalid successor retains timeout at 12.496s: \(example)")
   }
  }
  let boot=try beginArming("bootstrap")
  check(!boot.holdingInterrupted && request(boot).action=="standby","Bounded dark cold arming may await first causal sample")
  check(!boot.acceptsObservation(capturedAt:clock.now,now:clock.now),"Arming never supplies dark recognition evidence")
  for i in 0..<25 {
   clock.now+=0.4;clock.wall+=0.4;frame(boot);try status(boot,state:"arming",mutate:{$0.thermal?.unavailableReason="bootstrap"})
   if i==10 {boot.setTarget(.init(source:"ai",session:session.session,moveNumber:2,size:9,row:2,col:2,black:true,decisionReceivedAtUnix:clock.wall))}
  }
  check(boot.holdingInterrupted && request(boot).action=="off","Fresh arming heartbeat and target revisions cannot extend original 12s deadline")
  let badBoot=try beginArming("bootstrap-beam")
  try status(badBoot,state:"arming",mutate:{change(&$0,["laserOn":true]);$0.thermal?.unavailableReason="bootstrap"})
  check(badBoot.holdingInterrupted && request(badBoot).action=="off","Bootstrap can never claim a powered beam")
  let unexpected=try beginArming("unexpected-light-flush")
  try status(unexpected,state:"arming",mutate:{change(&$0,["laserOn":true]);$0.thermal?.unavailableReason="bootstrap"})
  unexpected.setEnabled(false);try status(unexpected)
  try status(unexpected,mutate:{change(&$0,["offSinceUnix":clock.wall])})
  frame(unexpected)
  check(!unexpected.acceptsObservation(capturedAt:clock.now,now:clock.now),"Unexpected light during dark-only operation still requires optical flush after genuine OFF")
  clock.now+=0.25;clock.wall+=0.25;frame(unexpected)
  check(unexpected.acceptsObservation(capturedAt:clock.now,now:clock.now),"Fresh post-watermark frame after optical flush releases disabled recognition")
  let falseDark=try beginArming("bootstrap-receipt")
  try status(falseDark,state:"arming",mutate:{$0.beamOffSinceUnix=clock.wall-1;$0.thermal?.unavailableReason="bootstrap"})
  check(falseDark.holdingInterrupted,"Bootstrap cannot claim an optical dark receipt")
  let moved=try beginArming("bootstrap-motion")
  try status(moved,state:"approaching",mutate:{$0.thermal?.unavailableReason="bootstrap"})
  check(moved.holdingInterrupted && request(moved).action=="off","Approaching must have valid telemetry; no bootstrap exemption during movement")

  let toggle=fixture("toggle-off");try activate(toggle);toggle.setStandbyEnabled(false)
  check(request(toggle).schemaVersion==2 && request(toggle).action=="off","Opt-out retains schema2 shutdown contract")
  try status(toggle,state:"holding");check(toggle.mayHaveMotorSession,"Opt-out still waits despite darkness")
  try status(toggle);check(request(toggle).schemaVersion==1 && !toggle.mayHaveMotorSession,"Opt-out returns to legacy only after actual full OFF")
  let changeGame=fixture("change-game");try activate(changeGame);changeGame.setPlaySession(.init(source:"ai",session:UUID(),size:9))
  check(request(changeGame).action=="off","New game identity cannot reuse old game motor hold")
  let cameraChange=fixture("context-transition");try activate(cameraChange)
  cameraChange.setTarget(.init(source:"ai",session:session.session,moveNumber:1,size:9,row:1,col:1,black:true,decisionReceivedAtUnix:clock.wall));try status(cameraChange,state:"holding")
  var emitted=[PhysicalLaserGuidance.Request]();cameraChange.onRequestPublished={emitted.append($0)}
  cameraChange.observeCamera(hand:false,valid:true,capturedAt:clock.now,now:clock.now,context:"new-camera/grid")
  check(!emitted.isEmpty && emitted.allSatisfy {$0.action=="off"},"Changed camera scope never emits an intermediate active old-context request")
  for state in ["arming","approaching","adequate","refining","spot_not_found","unknown"] {
   let scope=fixture("active-scope-"+state);try activate(scope)
   try status(scope,state:state,mutate:{$0.cameraContext="other";$0.motorBusPowered=true})
   check(request(scope).action=="off" && scope.holdingInterrupted,"Every active or unknown status is scoped before permission: \(state)")
  }
  let hard=fixture("hard-controller-fault");try activate(hard)
  try status(hard,state:"fault",mutate:{$0.reasonCode="controller_fault";$0.requiresNewRevision=true})
  check(hard.controllerResetRequired && hard.motorMessage.contains("reset required"),"Hard controller latch explains physical reset requirement")
  hard.showAgain();check(hard.controllerResetRequired && request(hard).action=="off","Native Retry cannot clear controller hard latch")
  try status(hard,mutate:{$0.reasonCode="controller_fault";$0.requiresNewRevision=true})
  hard.showAgain();check(hard.controllerResetRequired,"Even full OFF cannot bypass a retained controller fault")
  try status(hard)
  hard.showAgain();check(!hard.controllerResetRequired && request(hard).action=="off","Recheck after independently healthy full OFF starts a fresh handshake; it never resets firmware")
  let age=fixture("causal-age");try activate(age)
  try status(age,state:"holding",mutate:{$0.thermal?.sampleAgeUpperMs=limit*1000-100})
  clock.now+=0.15;clock.wall+=0.15
  check(!age.acceptsObservation(capturedAt:clock.now-0.15,now:clock.now),"Status transport age adds to causal motor sample bound")

  // A first rejection survives later healthy/OFF reports independently of the
  // rolling latency trace. No safety predicate or deadline changes here.
  age.tick()
  var firstFaultData:Data?
  for _ in 0..<2000 {
   if let data=try? Data(contentsOf:age.firstHealthSnapshotURL) {firstFaultData=data;break}
   Thread.sleep(forTimeInterval:0.001)
  }
  check(firstFaultData != nil,"First native hard-health rejection is durably written off the UI thread")
  let firstFault=try JSONDecoder().decode(PhysicalLaserGuidance.FirstHealthSnapshot.self,from:firstFaultData!)
  check(firstFault.reason=="thermal_telemetry_unavailable" && firstFault.thermalRejection=="expiredCausalAge","Thermal failure identifies the exact failed predicate")
  let rejected=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:firstFault.statusBytes!)
  check(rejected.state=="holding" && rejected.thermal?.sampleAgeUpperMs==limit*1000-100,"Snapshot retains the consumed status bytes")
  try status(age);try status(age,state:"holding")
  check(try Data(contentsOf:age.firstHealthSnapshotURL)==firstFaultData!,"Later healthy/OFF status cannot overwrite the initiating evidence")

  // Exact recorded values from Nov28 sample173 and174. This deterministically
  // demonstrates a possible cached-status failure; it does not claim the lost
  // live native snapshot was either sample.
  let old=PhysicalLaserGuidance.ThermalStatus(policy:"warm_hold",sampleSequence:173,
    receivedAtUnix:1795933348.4342554,sampleAgeUpperMs:223.78370817750692,baseC:13,tiltC:13)
  let fresh=PhysicalLaserGuidance.ThermalStatus(policy:"warm_hold",sampleSequence:174,
    receivedAtUnix:1795933348.5641737,sampleAgeUpperMs:145.22454096004367,baseC:13,tiltC:13)
  let recordedAt=1795933349.1,oldPublished=1795933348.540098,newPublished=1795933348.596739
  check(old.admissible(statusAge:recordedAt-oldPublished,updatedAtUnix:oldPublished),"Original sample fits the current native consumption window")
  let consumedAt=oldPublished+limit-0.15
  check(old.rejection(statusAge:consumedAt-oldPublished,updatedAtUnix:oldPublished) == .expiredCausalAge,
    "Older native cached thermal expires while status itself still counts connected")
  check(fresh.admissible(statusAge:consumedAt-newPublished,updatedAtUnix:newPublished),
    "Newer on-disk thermal can remain admissible at that same instant")
  let readStarted=DispatchSemaphore(value:0),releaseRead=DispatchSemaphore(value:0)
  let readLock=NSLock();var reads=0
  let exchange=LatestFileExchange<Int>(read:{
   readLock.lock();reads+=1;let n=reads;readLock.unlock()
   if n==1 {return try! JSONEncoder().encode(old)}
   readStarted.signal();releaseRead.wait();return try! JSONEncoder().encode(fresh)
  },write:{_ in},completed:{_,_ in})
  _=exchange.latest()
  var cached:(data:Data?,provenance:FileReadProvenance)?
  for _ in 0..<2000 {
   let result=exchange.latestWithProvenance()
   if result.data != nil {cached=result;break}
   Thread.sleep(forTimeInterval:0.001)
  }
  check(readStarted.wait(timeout:.now()+2) == .success,"Replacement read is deliberately stalled")
  let blocked=exchange.latestWithProvenance()
  check(blocked.data==cached?.data && blocked.provenance.inFlightScheduledAtUptime != nil,
    "Provenance distinguishes old cached bytes from the blocked refresh")
  check(blocked.provenance.finishedAtUptime != nil && blocked.provenance.startedAtUptime != nil,
    "Cached bytes retain their actual background read timestamps")
  releaseRead.signal()

  let coldHand=fixture("cold-hand");coldHand.setPlaySession(session);coldHand.setStandbyEnabled(true);coldHand.setEnabled(true);frame(coldHand,hand:true)
  try status(coldHand);try status(coldHand)
  check(request(coldHand).retainOnly==true,"Hand at admission cannot request cold arming or cooling reengagement")
  frame(coldHand,hand:nil)
  check(request(coldHand).action=="off","Unknown hand evidence cannot retain motors")
  let noGame=fixture("no-game");noGame.setStandbyEnabled(true);noGame.setEnabled(true);frame(noGame);try status(noGame)
  check(request(noGame).schemaVersion==1 && request(noGame).action=="off","Opt-in without active game cannot establish motor session")
  noGame.setPlaySession(.init(source:"ai",session:UUID(),size:12));try status(noGame)
  check(noGame.playSession==nil && request(noGame).action=="off","Invalid play identity cannot authorize holding")
  let legacy=fixture("legacy");legacy.setPlaySession(session);legacy.setStandbyEnabled(true);legacy.setEnabled(true);frame(legacy);try status(legacy,capable:false)
  check(request(legacy).schemaVersion==1 && request(legacy).playSession==nil && request(legacy).retainOnly==nil,"Old driver sees unchanged schema1 contract")
  legacy.setTarget(.init(source:"ai",session:session.session,moveNumber:1,size:9,row:0,col:0,black:true,decisionReceivedAtUnix:clock.wall));try status(legacy,capable:false);frame(legacy);legacy.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(legacy).action=="point" && request(legacy).schemaVersion==1,"Legacy per-indication pointing remains available")

  let fault=fixture("session-fault");try activate(fault)
  try status(fault,state:"holding",mutate:{$0.requiresNewRevision=true;$0.reasonCode="thermal_fault"})
  check(fault.holdingInterrupted && request(fault).action=="off","Fault latches even without a pending target")
  fault.setTarget(.init(source:"ai",session:session.session,moveNumber:2,size:9,row:1,col:1,black:true,decisionReceivedAtUnix:clock.wall));frame(fault);try status(fault);fault.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(fault).action=="off","Next target cannot erase active-session thermal fault")
  fault.setTarget(nil);frame(fault);try status(fault)
  check(request(fault).action=="off","Target clearing cannot erase active-session thermal fault")

  fault.setStandbyEnabled(false);try status(fault)
  check(request(fault).schemaVersion==1 && request(fault).action=="off","Faulted opt-out can complete actual motor shutdown")
  fault.setTarget(.init(source:"ai",session:session.session,moveNumber:3,size:9,row:3,col:3,black:true,decisionReceivedAtUnix:clock.wall));frame(fault);try status(fault);fault.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(fault).action=="off" && fault.holdingInterrupted,"Legacy fallback cannot bypass monitored session fault on a later move")
  let another=PhysicalLaserGuidance.PlaySession(source:"ai",session:UUID(),size:9)
  fault.setPlaySession(another);fault.setTarget(.init(source:"ai",session:another.session,moveNumber:1,size:9,row:4,col:4,black:true,decisionReceivedAtUnix:clock.wall));frame(fault);try status(fault);fault.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(fault).action=="off" && fault.holdingInterrupted,"Changing game identity is not an explicit hardware fault retry")
  fault.showAgain();frame(fault);try status(fault);fault.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(request(fault).action=="point","Explicit retry plus fresh dark evidence can restore legacy indication")

  // Exercise actual AI lifecycle; status receipts cannot mutate game records or
  // clocks, even when placement is pending. Only board consumption owns those.
  let folder=root.appendingPathComponent("ai");try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
  var settings=PhysicalAISettings();settings.size=9;settings.humanBlack=false
  let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:[.init(point:40,decisionReceivedAtUnix:999)],pendingPlacement:true,timing:PhysicalAITiming(blackToPlay:false))
  try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
  let aiLaser=fixture("ai-bridge")
  let ai=PhysicalAI(directory:folder,generate:{_,_ in "pass"},laser:aiLaser,uptime:{clock.now},wallTime:{clock.wall})
  check(aiLaser.playSession==nil,"Loaded paused game has no motor permission")
  ai.resume();check(aiLaser.playSession?.session==saved.id,"Resume publishes explicit active AI identity")
  aiLaser.setStandbyEnabled(true);aiLaser.setEnabled(true);frame(aiLaser);try status(aiLaser);try status(aiLaser)
  let prior=try JSONEncoder().encode(ai.snapshot),timing=ai.timing
  try status(aiLaser,state:"holding");try status(aiLaser,state:"cooling")
  check(ai.snapshot!.moves.count==1 && ai.snapshot!.pendingPlacement,"Holding/cooling acknowledgement never confirms AI placement")
  check(try JSONSerialization.jsonObject(with:prior) as! NSDictionary == JSONSerialization.jsonObject(with:JSONEncoder().encode(ai.snapshot)) as! NSDictionary,"Thermal acknowledgement cannot change saved game")
  check(ai.timing.anchor==timing.anchor && ai.timing.blackToPlay==timing.blackToPlay,"Thermal acknowledgement cannot change clock ownership or anchor")
  ai.pause();check(request(aiLaser).target==nil && request(aiLaser).alignmentPreparation==nil,"Schema2 OFF has no stale pending operation or alignment preparation")
  check(aiLaser.playSession==nil && request(aiLaser).action=="off" && request(aiLaser).schemaVersion==2,"Pause revokes session and requests actual full OFF")
  try status(aiLaser,state:"holding");check(aiLaser.mayHaveMotorSession,"Pause remains awaiting full motor shutdown despite dark receipt")
  try status(aiLaser);check(!aiLaser.mayHaveMotorSession,"Pause completes only at actual full OFF")

  // Optional exported fixtures are encoded by the production Swift types for
  // the host's independent parser. No runtime bridge directory is touched.
  if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_STANDBY_FIXTURES"] {
   let out=URL(fileURLWithPath:path);try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
   let x=fixture("exports");try activate(x)
   try Data(contentsOf:x.directory.appendingPathComponent("request.json")).write(to:out.appendingPathComponent("swift-standby-clear.json"))
   x.setTarget(.init(source:"ai",session:session.session,moveNumber:1,size:9,row:4,col:4,black:true,decisionReceivedAtUnix:clock.wall))
   try status(x,state:"holding");x.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
   check(request(x).action=="point","Export contains an actual admitted schema2 point")
   try Data(contentsOf:x.directory.appendingPathComponent("request.json")).write(to:out.appendingPathComponent("swift-point.json"))
   frame(x,hand:true)
   try Data(contentsOf:x.directory.appendingPathComponent("request.json")).write(to:out.appendingPathComponent("swift-standby-hand.json"))
   x.setEnabled(false)
   try Data(contentsOf:x.directory.appendingPathComponent("request.json")).write(to:out.appendingPathComponent("swift-off.json"))
  }
  if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_HOST_STATUS_FIXTURES"] {
   let files=try FileManager.default.contentsOfDirectory(at:URL(fileURLWithPath:path),includingPropertiesForKeys:nil).filter {$0.pathExtension=="json"}
   check(!files.isEmpty,"Host exported actual status fixtures")
   for file in files {
    let s=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:Data(contentsOf:file))
    check(s.schemaVersion==2 && s.mode=="hardware","Host schema2 decodes in actual Swift type: \(file.lastPathComponent)")
    if s.state=="off" {
     check(!s.laserOn && s.motorsHeld==false && s.motorBusPowered==false && s.offSinceUnix != nil,"Host OFF means complete hardware shutdown")
     check(s.thermal?.unavailableReason=="power_off","OFF thermal values are explicitly unavailable")
    } else if ["holding","cooling"].contains(s.state) {
     check(s.playSession?.valid==true && s.cameraContext != nil && s.streamEpoch != nil && s.setupId != nil,"Host powered darkness carries complete identity")
     check(!s.laserOn && s.motorBusPowered==true && s.motorsHeld==(s.state=="holding"),"Host hold/cooling motor truth matches native contract")
     check(s.beamOffSinceUnix != nil && s.darkEvidenceAfter != nil && s.offSinceUnix==nil && s.evidenceAfter==nil,"Host powered darkness is distinct from full OFF")
     check(s.thermal?.admissible(statusAge:0,updatedAtUnix:s.updatedAtUnix)==true,"Host causal thermal fields admit at publication time")
    } else if s.state=="transitioning" {
     check(s.laserOn && s.illuminationConfirmed==false && s.offSinceUnix==nil && s.evidenceAfter==nil && s.beamOffSinceUnix==nil && s.darkEvidenceAfter==nil,"Host transition conservatively retains unknown light and no darkness evidence")
    } else {check(s.state=="arming" && !s.laserOn && s.darkEvidenceAfter==nil,"Host cold bootstrap is dark without recognition receipt")}
    if let successor=s.admissionSuccessor {
     check(s.state=="arming" && s.motorBusPowered==true && s.illuminationConfirmed==false &&
      s.playSession?.valid==true && s.cameraContext != nil && s.streamEpoch != nil && s.setupId != nil,
      "Host successor fixture is authenticated current dark arming scope")
     check(s.thermal?.admissible(statusAge:0,updatedAtUnix:s.updatedAtUnix)==true &&
      s.thermal?.controllerSession==successor.controllerSession && s.thermal?.controllerGeneration==successor.successorGeneration &&
      s.thermal?.controllerEpoch==successor.successorThermalEpoch && s.thermal?.sampleSequence==successor.successorSampleSequence &&
      successor.successorThermalEpoch==successor.sbReceiptEpoch && ["HN10","CN10","CP10"].contains(successor.sbReceiptState) &&
      successor.current(statusAt:s.updatedAtUnix,wall:s.updatedAtUnix,episodeAge:12.496),
      "Host successor fixture joins acknowledged SB and exact causal thermal receipt")
     let priorFilename=file.lastPathComponent=="host-admission-successor-after-ga.json" ?
      "host-admission-arming-after-ga-predecessor.json":"host-admission-arming.json"
     let priorURL=file.deletingLastPathComponent().appendingPathComponent(priorFilename)
     let prior=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:Data(contentsOf:priorURL))
     func monitor(_ receipt:PhysicalLaserGuidance.DriverStatus)->PhysicalMotorAdmission.Monitor? {
      guard let t=receipt.thermal,let session=t.controllerSession,let generation=t.controllerGeneration,
            let epoch=t.controllerEpoch,let sequence=t.sampleSequence,let age=t.sampleAgeUpperMs else {return nil}
      return .init(session:session,generation:generation,epoch:epoch,sequence:sequence,
       acquiredAfter:receipt.updatedAtUnix-age/1000)
     }
     check(prior.producer==s.producer && prior.sequence==s.sequence && prior.playSession==s.playSession &&
      prior.cameraContext==s.cameraContext && prior.streamEpoch==s.streamEpoch && prior.setupId==s.setupId &&
      monitor(prior).flatMap { previous in monitor(s).map { successor.matches(previous:previous,sample:$0) } }==true,
      "Production host fixture binds the exact previous monitor and current successor status")
    }
   }
  }
  print("PASS \(checks) monitored standby checks (real app types; no hardware)")
 }
}
