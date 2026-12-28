import Foundation
@main struct PhysicalAIGuidanceContinuityTests {
 @MainActor static func main() async throws {
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("guidance-continuity-"+UUID().uuidString)
  defer {try? FileManager.default.removeItem(at:root)}
  var now=100.0,wall=1000.0,checks=0
  var frameID:UInt64=0
  func check(_ value:Bool,_ message:String){precondition(value,message);checks+=1}
  // The host once emitted null detail on a real fault and its OFF receipt.
  // Status prose can be absent, while required wire fields stay strict.
  do {
   typealias Status = PhysicalLaserGuidance.DriverStatus
   let producer=UUID()
   func decode(_ fields:[String:Any]) throws -> Status {
    try JSONDecoder().decode(Status.self,from:JSONSerialization.data(withJSONObject:fields))
   }
   for state in ["fault","off","holding"] {
    let base:[String:Any]=["schemaVersion":2,"producer":producer.uuidString,"sequence":74,
      "updatedAtUnix":wall,"mode":"hardware","state":state,"laserOn":state=="fault",
      "requiresNewRevision":state != "holding"]
    for detail:Any? in [nil,NSNull(),"  ","explicit diagnostic"] {
     var fields=base
     fields["detail"]=detail
     let report=try decode(fields)
     check(report.displayDetail==((detail as? String)=="explicit diagnostic" ? "explicit diagnostic":state),
           "Missing diagnostic falls back to the reported state")
     check(report.state==state && report.producer==producer && report.sequence==74 &&
           report.laserOn==(state=="fault") && report.requiresNewRevision==(state != "holding"),
           "Diagnostic fallback preserves the actual flags and identity")
    }
    for key in ["schemaVersion","producer","sequence","updatedAtUnix","mode","state","laserOn"] {
     var fields=base
     fields[key]=nil
     check((try? decode(fields))==nil,"Missing required status field still rejected")
    }
    var malformed=base
    malformed["detail"]=42
    check((try? decode(malformed))==nil,"Invalid field type remains a decode failure")
   }
  }
  func fixture(_ name:String,pending:Bool=false,capture:Int=0,humanBlack:Bool=false,generate:PhysicalAI.Generate?=nil)throws->PhysicalAI {
   let folder=root.appendingPathComponent(name);try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=9;settings.humanBlack=humanBlack
   let moves=capture==2 ? [1,0,10,9,18]:capture==1 ? [9,0,80,2,1]:[40]
   let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves.map{.init(point:$0,decisionReceivedAtUnix:999)},pendingPlacement:pending,pendingCaptureCleanup:capture==2,
     captureIndication:capture>0 ? .init(moveNumber:5,acceptedAtUnix:999,removed:capture==2 ? [9]:[]):nil,timing:PhysicalAITiming(blackToPlay:false))
   try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
   let l=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   let ai=PhysicalAI(directory:folder,generate:generate ?? {_,_ in "pass"},laser:l,uptime:{now},wallTime:{wall});ai.resume();return ai
  }
  func request(_ l:PhysicalLaserGuidance)throws->PhysicalLaserGuidance.Request {
   try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:Data(contentsOf:l.directory.appendingPathComponent("request.json")))
  }
  func status(_ l:PhysicalLaserGuidance,reason:String?="controller_fault",state:String="fault",sequence:Int?=nil,producer:UUID?=nil,age:Double=0,mode:String="hardware",tick:Bool=true,omitDetail:Bool=false)throws {
   let s=PhysicalLaserGuidance.DriverStatus(schemaVersion:1,producer:producer ?? l.producer,sequence:sequence ?? l.sequence,clockOriginUS:PhysicalBridgeClock.origin,updatedAtUnix:wall-age,mode:mode,state:state,laserOn:false,offSinceUnix:state=="off" ? wall-1:nil,detail:omitDetail ? nil:state,evidenceAfter:state=="off" ? .init(streamEpoch:l.frames.streamEpoch,frameID:0,timestampSource:"cameraPresentation"):nil,reasonCode:reason,requiresNewRevision:state=="fault")
   try JSONEncoder().encode(s).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);if tick {l.tick()}
  }
  func camera(_ l:PhysicalLaserGuidance,after interval:Double=0.25,hand:Bool?=false,valid:Bool=true,paired:Bool=false,age:Double=0) {
   now+=interval;wall+=interval;frameID+=1
   let stamp=now-age
   let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:l.frames.streamEpoch,frameID:frameID,capturedAtUptime:stamp,
    arrivedAtUptime:now,capturedAtUnix:wall-age,timestampSource:"cameraPresentation",presentationSeconds:stamp)
   if paired {l.observeCameraFrame(frame,hand:hand,valid:valid,now:now,context:"grid")}
   else {l.noteFrame(frame);l.observeCamera(hand:hand,valid:valid,capturedAt:stamp,now:now,context:"grid")}
  }
  func consume(_ ai:PhysicalAI,_ cells:[String]) {
   let size=ai.size
   var observation=BoardObservation(readings:cells.enumerated().map{.init(row:$0.offset/size,col:$0.offset%size,occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)},size:size)
   observation.capturedAt=now;observation.handObstructed=false;ai.consume(observation,now:now)
  }
  func feed(_ ai:PhysicalAI,_ cells:[String],count:Int=3) {
   for _ in 0..<count {camera(ai.laser);consume(ai,cells)}
  }
  // Closing the app uses this same shutdown() path. Delayed cancellation must
  // never be charged as play time, and a nested pause cannot restart cleanup.
  for (operation,capture) in [("pause",0),("shutdown",0),("shutdown",2)] {
   let name="manual-"+operation+"-\(capture)",ai=try fixture(name,pending:true,capture:capture),l=ai.laser
   l.setEnabled(true);camera(l);now+=2;wall+=2
   let before=ai.snapshot!,frozen=ai.timing.saved(at:now)
   var callbacks=0
   l.onRequestPublished={_ in
    guard callbacks==0 else {return};callbacks+=1
    check(ai.phase == .paused && ai.timing==frozen,"\(operation) freezes phase and clocks before request/process cancellation")
    now+=5;wall+=5;ai.pause()
   }
   if operation=="shutdown" {ai.shutdown()} else {ai.pause()}
   l.onRequestPublished=nil
   check(callbacks==1 && ai.timing==frozen,"\(operation) excludes delayed cleanup and tolerates nested pause")
   check(try request(l).action=="off" && l.playSession==nil,"\(operation) revokes laser target/session")
   let reopened=PhysicalAI(directory:root.appendingPathComponent(name),generate:{_,_ in "pass"},
    laser:PhysicalLaserGuidance(directory:root.appendingPathComponent(name+"-reopened"),automatic:false,wallTime:{wall},uptime:{now}),uptime:{now},wallTime:{wall})
   check(reopened.phase == .paused && reopened.timing==frozen,"\(operation) persists exact frozen clock across reconstruction")
   check(reopened.snapshot!.id==before.id && reopened.snapshot!.moves.map(\.point)==before.moves.map(\.point) && reopened.snapshot!.pendingPlacement,
    "\(operation) preserves pending placement and accepted history across reconstruction")
   check(reopened.snapshot!.pendingCaptureCleanup==before.pendingCaptureCleanup && reopened.snapshot!.captureIndication?.removed==before.captureIndication?.removed,
    "\(operation) preserves partial prisoner cleanup and its clock hold")
   check(reopened.snapshot!.guidanceInterruption==nil,"Intentional \(operation) does not fabricate a hardware fault")
  }

  // An ended AI game stays available as history after reopen but must not
  // require its old stones when recovering the grid on a cleared board.
  do {
   let name="ended-grid",ai=try fixture(name,pending:true),folder=root.appendingPathComponent(name)
   let suite="PhysicalGo.EndedGridTests."+UUID().uuidString,settings=UserDefaults(suiteName:suite)!
   defer {settings.removePersistentDomain(forName:suite)}
   func model(_ ai:PhysicalAI,_ suffix:String)->ExperimentModel {
    let isolated=folder.appendingPathComponent(suffix)
    let m=ExperimentModel(discoverCameras:false,automaticGridDetection:false,restoreViewSettings:false,referenceArchive:nil,
     recordingStorage:isolated.appendingPathComponent("recordings"),settings:settings,diagnosticRoot:isolated.appendingPathComponent("diagnostics"),
     moveEvidenceRoot:isolated.appendingPathComponent("evidence"),stoneSetLibraryURL:isolated.appendingPathComponent("stones.json"),ai:ai,
     onlineBoard:PhysicalOnlineBoard(directory:isolated.appendingPathComponent("online"),announceOpponent:{},announceCorrection:{}))
    m.playMode = .ai;return m
   }
   let live=model(ai,"live")
   check(live.recoveryExpected.count==81 && live.recoveryExpected[40] == .black,"Unfinished AI position remains the recovery anchor")
   ai.pause()
   check(live.recoveryExpected.count==81 && live.recoveryExpected[40] == .black,"Manual pause preserves unfinished-board recovery")
   ai.finish()
   let saved=ai.snapshot!,savedData=try Data(contentsOf:folder.appendingPathComponent("current.json")),sgf=try Data(contentsOf:ai.savedURL!)
   check(live.recoveryExpected.isEmpty,"Ended AI history no longer anchors physical grid")
   let reopened=PhysicalAI(directory:folder,generate:{_,_ in "pass"},laser:PhysicalLaserGuidance(directory:folder.appendingPathComponent("reopened-bridge"),automatic:false),uptime:{now},wallTime:{wall})
   let restored=model(reopened,"restored")
   check(reopened.phase == .finished && restored.recoveryExpected.isEmpty,"Reopened ended game permits cleared-board grid recovery")
   check(reopened.snapshot!.id==saved.id && reopened.snapshot!.moves.map(\.point)==saved.moves.map(\.point) && reopened.timing==ai.timing,"Ended-game reopen preserves identity, moves and clocks")
   check(try Data(contentsOf:folder.appendingPathComponent("current.json"))==savedData && Data(contentsOf:ai.savedURL!)==sgf,"Grid recovery inspection does not rewrite saved game or SGF")
  }
  for (name,capture,pending) in [("human",0,false),("placing",0,true),("single",1,true),("multiple",2,true)] {
   let ai=try fixture(name,pending:pending,capture:capture)
   if !pending {feed(ai,ai.cells);check(ai.phase == .human,"Fixture reaches human turn")}
   let l=ai.laser;l.setEnabled(true);camera(l)
   if name=="human" {check(l.target==nil && l.alignmentPreparation==nil,"Legacy human-turn fault has no target/preparation")}
   now+=2;wall+=2
   let saved=ai.snapshot!,timing=ai.timing.saved(at:now),detected=now
   var first=true
   l.onRequestPublished={r in
    if first {first=false;check(r.action=="off","OFF is published before game suspension");now+=5;wall+=5}
   }
   try status(l)
   check(ai.phase == .paused && !ai.active,"Hard fault automatically pauses \(name)")
   check(ai.timing==timing,"Clock freezes at detection before callback/file/process work for \(name)")
   check(ai.snapshot!.id==saved.id && ai.snapshot!.moves.map(\.point)==saved.moves.map(\.point) && ai.snapshot!.moves.map(\.decisionReceivedAtUnix)==saved.moves.map(\.decisionReceivedAtUnix),"Hard fault preserves accepted identity/history/receipt boundaries")
   check(ai.snapshot!.pendingPlacement==saved.pendingPlacement && ai.snapshot!.pendingCaptureCleanup==saved.pendingCaptureCleanup,"Fault retains placement and capture clock policy")
   check(ai.snapshot!.captureIndication?.removed==saved.captureIndication?.removed,"Partial prisoner ledger survives interruption")
   check(ai.snapshot!.guidanceInterruption=="controller_fault","Interruption persists for restart recovery")
   check(try request(l).action=="off" && l.playSession==nil,"Paused game revokes motor session")
   l.onRequestPublished=nil;now=detected+60;wall+=60
   try status(l)
   check(ai.timing==timing,"Repeated fault cannot recharge a paused clock")
   ai.resume();check(ai.phase == .paused,"Resume cannot bypass retained hard fault")
   let restored=PhysicalAI(directory:root.appendingPathComponent(name),generate:{_,_ in "pass"},laser:PhysicalLaserGuidance(directory:root.appendingPathComponent(name+"-restore"),automatic:false,wallTime:{wall},uptime:{now}),uptime:{now},wallTime:{wall})
   check(restored.phase == .paused && restored.timing==timing && restored.snapshot!.guidanceInterruption=="controller_fault","Restart preserves charged clock and recovery requirement")
   check(restored.laser.gameFaultNeedsRecheck && restored.laser.controllerResetRequired,"Relaunch restores native recheck requirement without fabricating hardware state")
   restored.resume();check(restored.phase == .paused,"Default disabled bridge after relaunch is not an explicit opt-out")
   camera(restored.laser);restored.confirmLaserPhysicallyOff();restored.resume()
   check(restored.phase == .paused,"Physical-off confirmation alone cannot resume before new camera evidence")
   camera(restored.laser);restored.resume();check(restored.phase == .paused,"Manual dark flush excludes early frames")
   camera(restored.laser);restored.resume();check(restored.active,"Explicit physical-off confirmation plus fresh flushed camera view enables camera-only Resume")
   check(restored.snapshot!.guidanceInterruption==nil && restored.snapshot!.laserRecheckReason=="controller_fault","Camera-only continuation clears pause reason but retains durable laser recheck")
   check(capture==2 ? restored.timing.anchor==nil:restored.snapshot!.pendingPlacement ? restored.timing.anchor != nil:true,"Resume retains multiple-capture clock hold")
   if name=="placing" {
    let r=restored.laser;r.setEnabled(true);r.setTarget(.init(source:"ai",session:restored.snapshot!.id,moveNumber:2,size:9,row:1,col:1,black:true,decisionReceivedAtUnix:wall));camera(r);try status(r,reason:nil,state:"off");r.verifyMoveTarget(capturedAt:now,now:now)
    check(try r.gameFaultNeedsRecheck && request(r).action=="off","Relaunch/manual fallback cannot bypass fault on re-enable or new target")
    r.showAgain();camera(r);try status(r,reason:nil,state:"off");r.verifyMoveTarget(capturedAt:now,now:now)
    check(try request(r).action=="point","Current healthy OFF plus explicit native recheck restores indication after relaunch")
   }
   if name=="human" {
    let again=PhysicalAI(directory:root.appendingPathComponent(name),generate:{_,_ in "pass"},laser:PhysicalLaserGuidance(directory:root.appendingPathComponent("second-relaunch-bridge"),automatic:false,wallTime:{wall},uptime:{now}),uptime:{now},wallTime:{wall})
    check(again.snapshot!.guidanceInterruption==nil && again.snapshot!.laserRecheckReason=="controller_fault" && again.laser.gameFaultNeedsRecheck && again.laser.controllerResetRequired,"Second relaunch preserves outstanding recheck after camera-only play")
    again.finish();check(again.start() && again.snapshot!.laserRecheckReason=="controller_fault","New game cannot erase durable controller/native recheck requirement")
   }
   // A same-process opt-out retains hardware/native latches for re-enable.
   camera(l);ai.confirmLaserPhysicallyOff();camera(l);camera(l);ai.resume()
   check(ai.active && l.controllerResetRequired && l.gameFaultNeedsRecheck,"Opt-out preserves controller/native hard latch")
   if name=="placing" {
    l.cameraStreamChanged();camera(l)
    check(!l.acceptsObservation(capturedAt:now,now:now),"New stream cannot borrow manual dark evidence from old epoch")
    camera(l)
    check(l.acceptsObservation(capturedAt:now,now:now),"Still-disabled physical-off choice can regain fresh new-stream proof without driver")
   }
   l.setEnabled(true);camera(l);try status(l,reason:nil,state:"off")
   check(try request(l).action=="off","Re-enable cannot silently bypass prior fault")
  }

  // Ignore evidence that does not establish a current enabled hardware fault.
  for kind in ["old-revision","other-producer","stale","simulation","disabled","unclassified","camera_frame_stale","request_lease_expired","hand_obstructed","camera_evidence_unavailable","arming","holding"] {
   let ai=try fixture("ignore-"+kind,pending:true),l=ai.laser;l.setEnabled(true);camera(l)
   let before=ai.snapshot!.moves.count
   switch kind {
   case "old-revision":try status(l,sequence:l.sequence-1)
   case "other-producer":try status(l,producer:UUID())
   case "stale":try status(l,age:PhysicalGuidanceContract.driverStatusMaxAgeSeconds+0.1)
   case "simulation":try status(l,mode:"simulation")
   case "disabled":l.setEnabled(false);try status(l)
   case "unclassified":try status(l,reason:nil)
   case "camera_frame_stale","request_lease_expired","hand_obstructed","camera_evidence_unavailable":try status(l,reason:kind)
   default:try status(l,reason:nil,state:kind)
   }
   check(ai.active && ai.snapshot!.guidanceInterruption==nil && ai.snapshot!.moves.count==before,"Ignore non-hard/unowned receipt: \(kind)")
  }

  for code in ["laser_transport_fault","serial_authority_expired","laser_setup_fault","laser_optical_fault","laser_operation_fault"] {
   let ai=try fixture("hard-"+code,pending:true),l=ai.laser;l.setEnabled(true);camera(l);try status(l,reason:code)
   check(ai.phase == .paused && ai.snapshot!.guidanceInterruption==code && !l.controllerResetRequired,"Explicit reviewed non-controller hard reason pauses without claiming firmware reset: \(code)")
  }

  do {
   let ai=try fixture("fault-without-prose",pending:true),l=ai.laser
   l.setEnabled(true);camera(l);try status(l,omitDetail:true)
   check(ai.phase == .paused && ai.snapshot!.guidanceInterruption=="controller_fault",
         "A fault without display text keeps its original cause and pauses")
  }

  func v2status(_ l:PhysicalLaserGuidance,state:String="off",sequence:Int?=nil,laserOn:Bool=false,offSince:Double?=nil,updatedAt:Double?=nil,
                mutate:((inout PhysicalLaserGuidance.DriverStatus)->Void)?=nil)throws {
   let r=try request(l),dark=state=="holding"
   let evidence=PhysicalLaserGuidance.EvidenceAfter(streamEpoch:l.frames.streamEpoch,frameID:0,timestampSource:"cameraPresentation")
   var d=PhysicalLaserGuidance.DriverStatus(schemaVersion:r.schemaVersion,producer:l.producer,sequence:sequence ?? r.sequence,clockOriginUS:PhysicalBridgeClock.origin,updatedAtUnix:updatedAt ?? wall,mode:"hardware",state:state,laserOn:laserOn,offSinceUnix:state=="off" ? offSince ?? wall-1:nil,detail:state,evidenceAfter:state=="off" ? evidence:nil,setupId:"setup",reasonCode:state=="fault" ? "controller_fault":nil,requiresNewRevision:state=="fault",capabilities:["darkMotorStandbyV1"],playSession:r.playSession,cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,motorsHeld:dark,motorBusPowered:dark,beamOffSinceUnix:dark ? wall-1:nil,darkEvidenceAfter:dark ? evidence:nil,thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:wall,sampleAgeUpperMs:100,baseC:20,tiltC:20,unavailableReason:dark || laserOn ? nil:"power_off"))
   mutate?(&d);try JSONEncoder().encode(d).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
  }
  for bootstrap in ["fault","off"] {
   let ai=try fixture("deferred-cold-standby-"+bootstrap),l=ai.laser
   feed(ai,ai.cells)
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l,paired:true)
   try v2status(l);try v2status(l)
   camera(l,paired:true)
   let standby=try request(l)
   check(standby.action=="standby" && standby.retainOnly==false && l.target==nil && ai.phase == .human,
         "The cold standby is scoped to the human turn")
   try v2status(l,state:bootstrap) {$0.reasonCode="camera_evidence_unavailable";$0.requiresNewRevision=true}
   let recovery=try request(l)
   check(recovery.action=="off" && recovery.sequence>standby.sequence && l.recoveringCamera &&
         ai.phase == .human && !l.gameFaultNeedsRecheck,"A classified cold refusal first needs a new verified OFF")
   try v2status(l,sequence:standby.sequence) {$0.reasonCode="camera_evidence_unavailable";$0.requiresNewRevision=true}
   camera(l,paired:true)
   check(!l.acceptsObservation(capturedAt:now,now:now),"Old OFF cannot supply a camera witness")
   let confirmedOff=wall
   let boundary=frameID
   var white=ai.cells;white[41]="white"
   for count in 0..<3 {
    try v2status(l,offSince:confirmedOff) {
     $0.evidenceAfter = .init(streamEpoch:l.frames.streamEpoch,frameID:boundary,timestampSource:"cameraPresentation")
    }
    camera(l,after:count==0 ? 0.34:0.24,paired:true)
    check(try request(l).action=="off" && l.sequence==recovery.sequence &&
          l.acceptsObservation(capturedAt:now,now:now),"Fresh post-OFF exposure is admitted without a standby revision")
    if count<2 {consume(ai,white)}
   }
   check(!l.recoveringCamera && ai.phase == .human && ai.snapshot!.moves.count==1,
         "Settled targetless deferral keeps the human turn active")
   if bootstrap=="off" {
    consume(ai,white)
    check(ai.snapshot!.moves.count==2 && ai.snapshot!.moves.last?.point==41,
          "Third stable camera frame commits the human move without cold standby")
   } else {
    try v2status(l) {$0.reasonCode="laser_optical_fault";$0.requiresNewRevision=true}
    check(ai.phase == .paused && ai.snapshot!.guidanceInterruption=="laser_optical_fault" && l.gameFaultNeedsRecheck,
          "A subsequent same-scope hard fault is still reported and pauses the game")
   }
  }
  for humanBlack in [false,true] {
   let ai=try fixture("first-active-turn-\(humanBlack)",humanBlack:humanBlack),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l,paired:true)
   try v2status(l);try v2status(l)
   check(try request(l).action=="off" && ai.phase == .checking,"Targetless setup waits for game verification with motors off")
   for _ in 0..<3 where ai.phase == .checking {
    camera(l,paired:true);consume(ai,ai.cells)
   }
   check(ai.phase == (humanBlack ? .thinking:.human) && l.target==nil,"The verified saved board enters its first active turn without a placement target")
   // Starting the engine may revise its alignment preparation. A fresh
   // matching OFF and clear camera verdict precede either kind of admission.
   if try request(l).action=="off" {try v2status(l);camera(l,paired:true)}
   let ready=try request(l)
   check(ready.action=="standby" && ready.target==nil && ready.retainOnly==false && ready.completedTarget==nil,
         "The first human turn or engine wait starts with targetless dark standby")
   try v2status(l,state:"holding")
   check(try request(l).action=="standby" && l.mayHaveMotorSession && l.target==nil,"A matched dark hold requires no aiming request")
   ai.pause()
   check(try request(l).action=="off" && l.playSession==nil,"Pause revokes the first-turn motor authority")
  }

  do {
   let ai=try fixture("cold-human-admission-controls"),l=ai.laser
   feed(ai,ai.cells)
   check(ai.phase == .human,"A verified human turn supplies targetless eligibility")
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l,hand:true,paired:true)
   try v2status(l);try v2status(l)
   check(try request(l).action=="off","A hand on the board blocks a cold human-turn admission")
   camera(l,hand:nil,valid:false,paired:true)
   check(try request(l).action=="off","Unknown or invalid camera evidence keeps cold motors off")
   camera(l,paired:true,age:0.251)
   check(try request(l).action=="off","A clear camera verdict beyond 250 ms cannot start standby")
   try v2status(l) {$0.evidenceAfter=nil}
   camera(l,paired:true)
   check(try request(l).action=="off","Fresh clear pixels cannot replace the matching full-OFF watermark")
   try v2status(l) {$0.cameraContext="different-grid"}
   check(try request(l).action=="off","A different setup context cannot authorize cold standby")
   try v2status(l,state:"fault")
   check(try request(l).action=="off" && ai.phase == .paused && l.controllerResetRequired,
         "A controller fault blocks cold standby and pauses the game")
  }

  do {
   let ai=try fixture("cold-placed-pending-stone",pending:true),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l,paired:true)
   try v2status(l);try v2status(l)
   var actions=[String]()
   l.onRequestPublished={actions.append($0.action)}
   defer {l.onRequestPublished=nil}
   for _ in 0..<4 where ai.phase == .placing {
    camera(l,paired:true);consume(ai,ai.cells)
   }
   check(ai.phase == .human && ai.snapshot?.pendingPlacement==false && ai.snapshot?.moves.count==1,
         "A saved stone already on the board is accepted once in darkness")
   check(!actions.isEmpty && actions.allSatisfy {$0=="off"},"A placed pending stone does not start motors or show a cue during verification")
  }

  // Reproduce the recorded 91 B7 decision and host-before-hand timing with
  // synthetic camera verdicts. The rejected source image was not retained.
  for handFirst in [false,true] {
   for outcome in ["placed","vacant","hard-fault"] {
    let folder=root.appendingPathComponent("b7-\(handFirst)-\(outcome)")
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let points=[72,288,300,41,306,287,307,289,309,290,310,173,291,66,253,317,231,232,251,250,
     233,213,249,269,230,305,193,324,326,194,267,286,174,212,211,192,154,191,210,153,190,172,
     176,175,155,156,134,51,255,314,137,138,118,196,332,119,99,97,100,121,318,136,135,117,
     101,140,78,115,152,79,98,116,171,77,59,58,40,39,21,20,114,96,22,42,60,61,44,63,62,43,25]
    var settings=PhysicalAISettings();settings.size=19;settings.humanBlack=false
    let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,
     moves:points.map{.init(point:$0,decisionReceivedAtUnix:wall-1)},pendingPlacement:true,
     timing:PhysicalAITiming(blackToPlay:false))
    try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
    let l=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
    let ai=PhysicalAI(directory:folder,generate:{_,_ in "pass"},laser:l,uptime:{now},wallTime:{wall})
    func sample(after interval:Double=0.25,hand:Bool=false,valid:Bool=true) {
     camera(l,after:interval,hand:hand,valid:valid,paired:true)
    }
    ai.resume();l.setStandbyEnabled(true);l.setEnabled(true);sample()
    try v2status(l);try v2status(l)
    var empty=ai.cells;empty[25]="empty"
    sample();try v2status(l);consume(ai,empty)
    sample();try v2status(l,state:"holding");consume(ai,empty)
    let point=try request(l)
    guard let target=point.target else {throw NSError(domain:"B7 fixture never requested the point",code:1)}
    check(point.action=="point" && target.moveNumber==91 && target.row==1 && target.col==6 && target.black,
     "Recorded move is the pending Black B7 cue")
    try v2status(l,state:"adequate",laserOn:true) { d in
     d.illuminationConfirmed=true;d.motorBusPowered=true
     d.thermal?.controllerSession="ABCDEF01";d.thermal?.controllerGeneration=1
     d.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:l.producer,requestSequence:point.sequence,
      target:target,cameraContext:point.cameraContext!,streamEpoch:l.frames.streamEpoch,frameID:frameID,
      capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,publishedAtUnix:wall,
      expiresAtUptime:now+0.6,expiresAtUnix:wall+0.6,controllerSession:"ABCDEF01",controllerGeneration:1)
    }
    var requests=[PhysicalLaserGuidance.Request]()
    l.onRequestPublished={requests.append($0)}
    if handFirst {
     sample(after:0.01,hand:true)
     check(try request(l).action=="standby","Hand-first retires point before host stop")
     try v2status(l,state:"fault",sequence:point.sequence-1)
     try v2status(l,state:"fault",sequence:point.sequence) {$0.setupId="other-setup";$0.reasonCode="camera_evidence_unavailable"}
     check(try request(l).action=="standby" && ai.active && !l.recoveringCamera,
      "Only the interrupted revision and its own setup may report a late stop")
    }
    try v2status(l,state:handFirst ? "off":"fault",sequence:point.sequence,laserOn:!handFirst) {
     $0.reasonCode="camera_evidence_unavailable";$0.requiresNewRevision=true;$0.illuminationConfirmed=false
    }
    let recovery=try request(l)
    check(recovery.action=="off" && recovery.sequence>point.sequence && l.recoveringCamera && ai.active,
     "Both event orders start full OFF recovery with the same pending B7")
    let offTime=wall,watermark=frameID
    func healthyOFF(setup:String="setup")throws {
     try v2status(l,offSince:offTime) {
      $0.setupId=setup
      $0.evidenceAfter = .init(streamEpoch:l.frames.streamEpoch,frameID:watermark,timestampSource:"cameraPresentation")
     }
    }
    try healthyOFF()
    if !handFirst {
     for interval in [0.13,0.13,0.135] {
      sample(after:interval);try healthyOFF();consume(ai,outcome=="vacant" ? empty:ai.cells)
     }
     sample(after:0.21,hand:true)
    }
    check(ai.active && ai.snapshot!.pendingPlacement && l.target==target && l.recoveringCamera,
     "Late hand and buffered clear frames keep placement pending")
    if outcome=="hard-fault" {
     try v2status(l,state:"fault",sequence:point.sequence)
     check(try ai.phase == .paused && ai.snapshot!.pendingPlacement && ai.snapshot!.guidanceInterruption=="controller_fault" &&
      l.controllerResetRequired && !l.recoveringCamera && request(l).action=="off",
      "Late controller fault on the interrupted point cancels recovery and pauses the same decision")
    } else {
     sample(after:0.1,valid:false);try healthyOFF();consume(ai,outcome=="vacant" ? empty:ai.cells)
     check(try request(l).action=="off" && ai.snapshot!.pendingPlacement,"Invalid alignment cannot accept or rearm")
     for _ in 0..<3 {
      sample();try healthyOFF(setup:"other-setup");consume(ai,outcome=="vacant" ? empty:ai.cells)
     }
     check(try request(l).action=="off" && ai.snapshot!.pendingPlacement,"Another setup's OFF cannot admit B7 evidence")
     for index in 0..<3 {
      sample();try healthyOFF()
      l.verifyMoveTarget(capturedAt:now,now:now)
      check(try request(l).action=="off","An unqualified move reading cannot rearm")
      consume(ai,outcome=="vacant" ? empty:ai.cells)
      if index<2 {check(ai.snapshot!.pendingPlacement,"Partial post-dark evidence cannot accept the placement")}
     }
     if outcome=="placed" {
      for _ in 0..<3 {sample();try healthyOFF();consume(ai,ai.cells)}
      check(ai.phase == .human && !ai.snapshot!.pendingPlacement && l.target==nil && !requests.contains{$0.action=="point"},
       "Matching placed B7 is accepted in place without another point")
     } else {
      check(try request(l).action=="standby" && ai.phase == .placing && ai.snapshot!.pendingPlacement,
       "Fresh board-consistent vacancy restores motor admission and preserves pending B7")
      sample();try v2status(l,state:"holding");consume(ai,empty)
      check(try request(l).action=="point" && request(l).target==target && ai.snapshot!.pendingPlacement,
       "Empty withdrawal restores the original B7 on fresh held-dark evidence")
     }
    }
    l.onRequestPublished=nil
    check(ai.snapshot!.id==saved.id && ai.snapshot!.moves.map(\.point)==points.map(Optional.some),
     "Recovery preserves the game and B7 decision history exactly once")
   }
  }
  do {
   let folder=root.appendingPathComponent("ordinary-warm-turns")
   let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   let ai=PhysicalAI(directory:folder,generate:{game,_ in game.moves.count==1 ? "C3":"G7"},laser:laser,uptime:{now},wallTime:{wall})
   func feedHolding(_ cells:[String])throws {
    for _ in 0..<3 {camera(laser);try v2status(laser,state:"holding");consume(ai,cells)}
   }
   func finishThinking()async {
    for _ in 0..<10 {if ai.phase != .thinking {break};await Task.yield()}
   }
   ai.draft.size=9;ai.draft.humanBlack=true;check(ai.start(),"Start ordinary warm-turn fixture")
   laser.setStandbyEnabled(true);laser.setEnabled(true);camera(laser)
   try v2status(laser);try v2status(laser);try feedHolding(ai.cells)
   let parked=try request(laser)
   check(ai.phase == .human && parked.action=="standby","Initial dark confirmation enters the human turn with motors held")
   var turnRequests=[PhysicalLaserGuidance.Request]()
   laser.onRequestPublished={turnRequests.append($0)}
   var blackMove=ai.cells;blackMove[30]="black";try feedHolding(blackMove)
   try feedHolding(ai.cells)
   let firstPreparation=try request(laser)
   check(ai.phase == .thinking && firstPreparation.action=="standby" && firstPreparation.sequence>parked.sequence &&
    firstPreparation.alignmentPreparation?.moveNumber==2,"First AI preparation changes the standby request")
   await finishThinking()
   let waitingForFirstPoint=try request(laser)
   check(ai.phase == .placing && laser.target?.moveNumber==2 && waitingForFirstPoint.target==nil &&
    waitingForFirstPoint.sequence==firstPreparation.sequence,"An internal pending White target preserves the existing standby revision")
   camera(laser);try v2status(laser,state:"holding");laser.verifyMoveTarget(capturedAt:now,now:now)
   let firstPoint=try request(laser)
   check(firstPoint.action=="point" && firstPoint.target?.moveNumber==2 && firstPoint.sequence>waitingForFirstPoint.sequence,
    "Fresh dark evidence sends the first White target on a new point revision")
   laser.observeCamera(hand:true,valid:true,capturedAt:now,now:now,context:"grid")
   let handStandby=try request(laser)
   check(handStandby.action=="standby" && handStandby.retainOnly==true && handStandby.sequence>firstPoint.sequence,
    "A qualified hand observation changes the point request to retain-only standby")
   try v2status(laser,state:"holding");camera(laser)
   let clearStandby=try request(laser)
   check(clearStandby.action=="standby" && clearStandby.retainOnly==false && clearStandby.sequence>handStandby.sequence,
    "Hand clearance sends a distinct clear standby revision")
   try feedHolding(ai.cells)
   let placed=try request(laser)
   check(ai.phase == .human && ai.snapshot?.pendingPlacement==false && laser.target==nil && placed.action=="standby" &&
    placed.alignmentPreparation==nil && placed.sequence==clearStandby.sequence+1 &&
    placed.reason=="point_accepted" && placed.completedTarget==firstPoint.target?.cameraRecoveryIdentity &&
    placed.streamEpoch==firstPoint.streamEpoch,
    "White placement clears alignment preparation with one revision while retiring the internal target")
   var blackReply=ai.cells;blackReply[40]="black";try feedHolding(blackReply)
   try feedHolding(ai.cells)
   let secondPreparation=try request(laser)
   check(ai.phase == .thinking && secondPreparation.action=="standby" && secondPreparation.sequence>placed.sequence &&
    secondPreparation.completedTarget==nil && secondPreparation.alignmentPreparation?.moveNumber==4,"The next confirmed Black move prepares White without releasing standby")
   await finishThinking()
   check(try request(laser).sequence==secondPreparation.sequence && laser.target?.moveNumber==4,
    "The next pending White target also preserves the standby revision")
   camera(laser);try v2status(laser,state:"holding");laser.verifyMoveTarget(capturedAt:now,now:now)
   let nextPoint=try request(laser)
   check(nextPoint.action=="point" && nextPoint.target?.moveNumber==4 && nextPoint.target?.row==2 && nextPoint.target?.col==6 &&
    nextPoint.sequence>secondPreparation.sequence && nextPoint.playSession==firstPoint.playSession && nextPoint.streamEpoch==firstPoint.streamEpoch,
    "The second White point has fresh authority in the same game and camera stream")
   check(!turnRequests.isEmpty && turnRequests.allSatisfy {$0.action != "off" && $0.playSession==parked.playSession && $0.streamEpoch==parked.streamEpoch},
    "Every request across ordinary turns remains in the same active game and camera stream")
  }
  // Reproduce the B6 target handoffs with the production coordinator and a
  // scoped schema-2 thermal/holding receipt. These are synthetic camera verdicts.
  do {
   let ai = try fixture("warm-capture-handoffs", pending:true)
   let laser = ai.laser
   let session = ai.snapshot!.id
   func target(_ name:String, capture:Bool = false) -> PhysicalLaserGuidance.Target {
    let point = PhysicalAI.point(name,size:9)!
    return .init(source:"ai",session:session,moveNumber:101,size:9,row:point/9,col:point%9,
                 black:!capture,decisionReceivedAtUnix:wall,purpose:capture ? "capture":nil)
   }
   func receipt(_ state:String = "off") throws {
    try v2status(laser,state:state) {$0.capabilities = ["darkMotorStandbyV1","capturedStoneIndication"]}
   }
   func clearHoldingFrame() throws {
    camera(laser,paired:true)
    try receipt("holding")
   }
   func expectDark(_ message:String) throws {
    let current = try request(laser)
    check(current.action=="standby" && current.target==nil,message)
   }

   let placement = target("B6")
   let firstPrisoner = target("C4",capture:true)
   let secondPrisoner = target("C5",capture:true)
   laser.setTarget(placement)
   laser.setStandbyEnabled(true)
   laser.setEnabled(true)
   camera(laser,paired:true)
   try receipt()
   try receipt()
   camera(laser,paired:true)
   try receipt()
   laser.verifyMoveTarget(capturedAt:now,now:now)
   try expectDark("Fresh B6 vacancy permits cold standby")
   try clearHoldingFrame()
   laser.verifyMoveTarget(capturedAt:now,now:now)
   check(try request(laser).target==placement,"Fresh held B6 evidence permits pointing")

   camera(laser,hand:true,paired:true)
   let handoff = try request(laser)
   check(handoff.action=="standby" && handoff.retainOnly==true,"Hand blanks B6 into retain-only standby")
   try receipt("holding")
   try clearHoldingFrame()
   check(laser.acceptsObservation(capturedAt:now,now:now,requireDarkEvidence:true),"B6 handoff has current confirmed darkness")

   let epoch = laser.frames.streamEpoch
   let frame = laser.diagnosticFrame(capturedAt:now)!
   let ticket = laser.frames.workerTicket(frame:frame,cameraID:"synthetic",context:"grid",reference:nil,
                                           alignmentNeedsRecovery:false)!
   var requests = [PhysicalLaserGuidance.Request]()
   laser.onRequestPublished = {requests.append($0)}
   defer {laser.onRequestPublished=nil}
   let placementFrame = now
   laser.setTarget(firstPrisoner)
   try expectDark("B6 to C4 retains the verified motor hold")
   laser.verifyCaptureTarget(capturedAt:placementFrame,now:now)
   try expectDark("The B6 decision frame cannot authorize a C4 point")
   try clearHoldingFrame()
   laser.verifyMoveTarget(capturedAt:now,now:now)
   try expectDark("Fresh vacancy verification cannot authorize C4")
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   check(try request(laser).target==firstPrisoner,"A fresh positive C4 observation permits its capture point")

   camera(laser,hand:true,paired:true)
   check(try request(laser).retainOnly==true,"Hand blanks C4 into retain-only standby")
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   try expectDark("Hand-covered frames cannot authorize a capture point")
   try receipt("holding")
   try clearHoldingFrame()
   let priorPrisonerFrame = now
   laser.setTarget(secondPrisoner)
   laser.verifyCaptureTarget(capturedAt:priorPrisonerFrame,now:now)
   try expectDark("C4 to C5 holds dark and discards C4 evidence")
   try clearHoldingFrame()
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   check(try request(laser).target==secondPrisoner,"C5 requires its own positive evidence")

   camera(laser,hand:true,paired:true)
   try receipt("holding")
   try clearHoldingFrame()
   laser.setTarget(nil)
   try expectDark("Final cleanup retains targetless standby")
   check(laser.frames.workerTicketIsCurrent(ticket) && laser.frames.streamEpoch==epoch && !requests.isEmpty &&
         requests.allSatisfy {$0.action != "off" && $0.streamEpoch==epoch && $0.playSession==handoff.playSession},
         "Capture handoffs preserve one camera epoch and motor session without an intermediate OFF")
  }

  // Replay the December 17 B6 move history through the game's recognition and cleanup
  // paths, including the alignment-preparation revision at first selection.
  for removedOnReach in [0,3,7] {
   let folder = root.appendingPathComponent("recognized-b6-capture-\(removedOnReach)")
   try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
   var settings = PhysicalAISettings()
   settings.size=19
   settings.humanBlack=false
   let history = [72,288,300,41,306,287,307,289,309,290,310,173,291,66,253,317,231,232,251,250,
                  233,213,249,269,230,305,193,324,326,194,267,286,174,212,211,192,154,191,210,153,
                  190,172,176,175,155,156,134,51,255,314,137,138,118,196,332,119,99,97,100,121,
                  318,136,135,117,101,140,78,115,152,79,98,116,171,77,59,58,40,39,21,20,
                  114,96,22,42,60,61,44,63,62,43,25,81,64,80,23,102,82,83,62,271,
                  24]
   let moves = history.map {PhysicalAI.SavedMove(point:$0,decisionReceivedAtUnix:wall-1)}
   let saved = PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves,pendingPlacement:true,
                                   pendingCaptureCleanup:true,captureIndication:.init(moveNumber:moves.count,acceptedAtUnix:wall-1),
                                   timing:PhysicalAITiming(blackToPlay:false))
   try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
   let laser = PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   let ai = PhysicalAI(directory:folder,generate:{_,_ in fatalError("Unexpected AI turn during B6 cleanup")},
                       laser:laser,uptime:{now},wallTime:{wall})
   ai.resume()
   let b6 = moves.last!.point!
   // The physical labels are rotated relative to the stored board indices.
   let prisoners = [41,42,43,61,79,80,81] // C4 C5 C6 D5 E4 E5 E6
   var board = ai.referenceCells
   check(board[b6]=="empty" && prisoners.allSatisfy {board[$0]=="white" && ai.cells[$0]=="empty"},
         "B6 takes the seven White prisoners")
   func receipt(_ state:String) throws {
    try v2status(laser,state:state) {$0.capabilities = ["darkMotorStandbyV1","capturedStoneIndication"]}
   }
   func observeBoard() throws {
    camera(laser,paired:true)
    let current = try request(laser)
    if current.action=="standby" {try receipt("holding")}
    if current.action=="off" {try receipt("off")}
    consume(ai,board)
   }
   func observeUntilPoint(_ point:Int) throws {
    for _ in 0..<10 {
     if try request(laser).action=="point" {break}
     try observeBoard()
    }
    let aimed = try request(laser)
    check(aimed.action=="point" && aimed.target.map {$0.row*19+$0.col}==point,
          "Recognized prisoner at index \(point) receives a point request")
   }
   func blankForRemoval() throws {
    camera(laser,hand:true,paired:true)
    let current = try request(laser)
    check(current.action=="standby" && current.retainOnly==true,"A hand blanks the current cue without releasing torque")
    try receipt("holding")
    ai.interruptObservation(reason:"camera_hand_obstruction")
   }

   laser.prepareAlignment(session:saved.id,moveNumber:moves.count,size:19)
   laser.setStandbyEnabled(true)
   laser.setEnabled(true)
   camera(laser,paired:true)
   try receipt("off")
   try receipt("off")
   try observeUntilPoint(b6)
   let epoch = laser.frames.streamEpoch
   let frame = laser.diagnosticFrame(capturedAt:now)!
   let ticket = laser.frames.workerTicket(frame:frame,cameraID:"synthetic",context:"grid",reference:nil,
                                           alignmentNeedsRecovery:false)!
   var requests = [PhysicalLaserGuidance.Request]()
   laser.onRequestPublished = {requests.append($0)}
   defer {laser.onRequestPublished=nil}
   try blankForRemoval()
   board[b6]="black"
   for point in prisoners.prefix(removedOnReach) {board[point]="empty"}
   for (index,prisoner) in prisoners.enumerated().dropFirst(removedOnReach) {
    for _ in 0..<10 {
     if ai.captureGuidancePoint==prisoner {break}
     try observeBoard()
    }
    let cleanup = try request(laser)
    check(ai.captureGuidancePoint==prisoner && cleanup.action=="standby" &&
          cleanup.target==nil && laser.target==nil,
          "Recognized prisoner at index \(prisoner) has a screen marker in dark standby")
    check(ai.captureCleanupPending && ai.timing.anchor==nil &&
          ai.snapshot?.captureIndication?.removed==Array(prisoners.prefix(index)),
          "Each verified prisoner selection preserves the paused cleanup and removal ledger")
    try receipt("holding")
    try blankForRemoval()
    board[prisoner]="empty"
   }
   for _ in 0..<10 {try observeBoard()}
   check(ai.phase == .human && ai.cells==board && ai.snapshot?.pendingPlacement==false &&
         ai.snapshot?.moves.map(\.point)==moves.map(\.point) && ai.snapshot?.captureIndication==nil &&
         ai.snapshot?.moves.last?.decisionReceivedAtUnix==moves.last?.decisionReceivedAtUnix,
         "Final clear accepts the original B6 decision once and returns to White")
   let parked = try request(laser)
   check(requests.allSatisfy {$0.action=="standby" && $0.target==nil},
         "Placement handoff and every prisoner removal keep the same game in dark standby")
   check(parked.action=="standby" && parked.target==nil && laser.frames.workerTicketIsCurrent(ticket) &&
         requests.allSatisfy {$0.action != "off" && $0.streamEpoch==epoch && $0.playSession==parked.playSession},
         "Recognized B6 capture and cleanup preserve the verified motor and camera session")
  }

  do {
   let ai = try fixture("cold-unverified-prisoner",pending:true,capture:2)
   let laser = ai.laser
   laser.setTarget(.init(source:"ai",session:ai.snapshot!.id,moveNumber:5,size:9,row:2,col:0,black:true,
                         decisionReceivedAtUnix:wall))
   laser.setStandbyEnabled(true)
   laser.setEnabled(true)
   var requests = [PhysicalLaserGuidance.Request]()
   laser.onRequestPublished = {requests.append($0)}
   defer {laser.onRequestPublished=nil}
   for _ in 0..<4 {
    camera(laser,paired:true)
    try v2status(laser) {$0.capabilities = ["darkMotorStandbyV1","capturedStoneIndication"]}
   }
   let epoch = laser.frames.streamEpoch
   laser.setTarget(.init(source:"ai",session:ai.snapshot!.id,moveNumber:5,size:9,row:0,col:0,black:false,
                         decisionReceivedAtUnix:wall,purpose:"capture"))
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   check(try request(laser).action=="off" && laser.frames.streamEpoch==epoch,
         "Cold capture keeps the verified camera identity and rejects the placement frame")
   for _ in 0..<3 {
    camera(laser,paired:true)
    try v2status(laser) {$0.capabilities = ["darkMotorStandbyV1","capturedStoneIndication"]}
   }
   check(try request(laser).action=="off" && requests.allSatisfy {$0.action=="off"},
         "Clear camera and healthy OFF alone cannot start motors for an unverified prisoner")
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   check(try request(laser).action=="standby","A verified prisoner permits a cold start while the point remains dark")
   camera(laser,paired:true)
   try v2status(laser,state:"holding") {$0.capabilities = ["darkMotorStandbyV1","capturedStoneIndication"]}
   check(try request(laser).action=="standby","Cold admission cannot reuse the pre-start prisoner frame to illuminate")
   laser.verifyCaptureTarget(capturedAt:now,now:now)
   check(try request(laser).action=="point","A fresh post-admission prisoner frame permits pointing")
  }

  for field in ["current","session","context","epoch","setup"] {
   let ai=try fixture("v2-"+field,pending:true),l=ai.laser;l.setStandbyEnabled(true);l.setEnabled(true);camera(l)
   try v2status(l);try v2status(l);try v2status(l,state:"holding")
   check(try request(l).action=="standby","Real schema2 handshake admits standby before fault test")
   try v2status(l,state:"fault",mutate:{d in
    switch field {
    case "session":d.playSession = .init(source:"ai",session:UUID(),size:9)
    case "context":d.cameraContext="other"
    case "epoch":d.streamEpoch=UUID()
    case "setup":d.setupId="other"
    default:break
    }
   })
   check(field=="current" ? ai.phase == .paused:ai.active,"Only fully scoped v2 fault pauses active AI: \(field)")
  }
  // Replay the recorded receipts with a gap beyond today's link deadline. Only
  // identity and clock origin are rebound to this isolated game.
  func recordedReceipt(_ name:String,_ l:PhysicalLaserGuidance)throws {
   let folder=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/GuidanceWarmHandoff")
   var raw=try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(name+".json"))) as! [String:Any]
   raw["clockOriginUS"]=PhysicalBridgeClock.origin
   let shift=wall-(raw["updatedAtUnix"] as! Double),r=try request(l)
   raw["producer"]=l.producer.uuidString;raw["sequence"]=r.sequence;raw["updatedAtUnix"]=wall
   raw["playSession"]=try JSONSerialization.jsonObject(with:JSONEncoder().encode(r.playSession),options:.fragmentsAllowed)
   raw["cameraContext"]=r.cameraContext;raw["streamEpoch"]=r.streamEpoch?.uuidString;raw["setupId"]="setup"
   for key in ["offSinceUnix","beamOffSinceUnix"] {if let old=raw[key] as? Double {raw[key]=old+shift}}
   for key in ["evidenceAfter","darkEvidenceAfter"] {if var e=raw[key] as? [String:Any] {e["streamEpoch"]=l.frames.streamEpoch.uuidString;e["frameID"]=0;raw[key]=e}}
   if var t=raw["thermal"] as? [String:Any],let old=t["receivedAtUnix"] as? Double {t["receivedAtUnix"]=old+shift;raw["thermal"]=t}
   try JSONSerialization.data(withJSONObject:raw).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
  }
  let lost=try fixture("recorded-status-gap",pending:true),ll=lost.laser
  ll.setStandbyEnabled(true);ll.setEnabled(true);camera(ll)
  try v2status(ll);try v2status(ll);try v2status(ll,state:"holding")
  ll.verifyMoveTarget(capturedAt:now,now:now)
  check(try request(ll).action=="point","Recorded replay starts with actual pending-move indication")
  var recordedClicks=0;ll.onTargetIndicated={_ in recordedClicks+=1}
  try recordedReceipt("adequate",ll)
  check(recordedClicks==0,"Historical adequate fixture lacks actual optical source proof and cannot announce a fresh cue")
  ll.observeCamera(hand:true,valid:true,capturedAt:now,now:now,context:"grid")
  check(try request(ll).action=="standby","Recorded hand interruption requests warm standby")
  let lostMoves=lost.snapshot!.moves.map(\.point)
  let linkGap=PhysicalGuidanceContract.driverStatusMaxAgeSeconds+0.1
  now+=linkGap;wall+=linkGap;ll.tick()
  check(try request(ll).action=="off" && ll.holdingInterrupted && lost.active,"Missing status stops hardware while allowing a returning classified recovery")
  now+=1.7876689434051514-0.829;wall+=1.7876689434051514-0.829
  let lostTiming=lost.timing.saved(at:now)
  try recordedReceipt("off",ll)
  check(lost.phase == .paused && lost.snapshot!.guidanceInterruption=="driver_link_lost","Returning unclassified full OFF pauses the silently latched game")
  check(lost.timing==lostTiming && lost.snapshot!.moves.map(\.point)==lostMoves && lost.snapshot!.pendingPlacement,"Lost-link pause freezes clock and preserves pending move")
  now+=60;wall+=60;ll.tick()
  check(lost.timing==lostTiming && recordedClicks==0,"Silent OFF cannot charge placement time or announce another click")

  for code in ["hand_obstructed","camera_evidence_unavailable","camera_frame_stale","request_lease_expired"] {
   let ai=try fixture("returning-transient-"+code,pending:true),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l)
   try v2status(l);try v2status(l);try v2status(l,state:"holding")
   now+=linkGap;wall+=linkGap;l.tick()
   try v2status(l,mutate:{$0.reasonCode=code})
   check(ai.active && l.recoveringCamera && !l.holdingInterrupted && !l.gameFaultNeedsRecheck,"Returning classified transient retains automatic recovery: \(code)")
   now+=3;wall+=3;l.tick()
   check(ai.active && !l.gameFaultNeedsRecheck,"Classified recovery cancels unresolved-link game pause: \(code)")
  }

  // A warm quiescence can take the recorded 1.788 seconds. Fresh scoped
  // transition heartbeats renew liveness without claiming darkness or a click.
  func transition(_ l:PhysicalLaserGuidance,mutate:((inout PhysicalLaserGuidance.DriverStatus)->Void)?=nil)throws {
   let r=try request(l)
   var d=PhysicalLaserGuidance.DriverStatus(schemaVersion:2,producer:l.producer,sequence:r.sequence,clockOriginUS:PhysicalBridgeClock.origin,updatedAtUnix:wall,
     mode:"hardware",state:"transitioning",laserOn:true,offSinceUnix:nil,detail:"Waiting for warm quiescence",
     setupId:"setup",illuminationConfirmed:false,capabilities:["darkMotorStandbyV1"],playSession:r.playSession,
     cameraContext:r.cameraContext,streamEpoch:r.streamEpoch)
   mutate?(&d);try JSONEncoder().encode(d).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
  }
  func darkHumanStandby(_ name:String)throws->PhysicalAI {
   let ai=try fixture(name),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l,paired:true)
   try v2status(l);try v2status(l)
   for _ in 0..<3 where ai.phase == .checking {
    camera(l,paired:true);consume(ai,ai.cells)
   }
   check(try ai.phase == .human && l.target==nil && request(l).action=="standby","Verified human turn enters dark standby: \(name)")
   try v2status(l,state:"holding")
   return ai
  }
  func advance(_ seconds:Double) {now+=seconds;wall+=seconds}
  func unreadable(_ l:PhysicalLaserGuidance,bytes:Data?)throws {
   let file=l.directory.appendingPathComponent("status.json")
   if let bytes {try bytes.write(to:file,options:.atomic)}
   else {try FileManager.default.removeItem(at:file)}
   l.tick()
  }
  // Reproduce the published OFF handshakes at the observed offsets. The raw
  // unavailable samples were lost, so exercise both possible input failures.
  for (name,transitionAfter,offAfter,bytes) in [
   ("q14",0.10791,0.12883,Data?.none),
   ("p14",0.06686,0.17118,Data([0x7b,0x22])),
  ] {
   let ai=try darkHumanStandby("brief-gap-"+name),l=ai.laser
   let held=try request(l)
   if name=="q14" {camera(l,after:0.04,hand:true,paired:true)}
   else {
    // Let the prior safety verdict expire, then refresh just the held
    // status. The safe retain-only successor may not have been echoed yet.
    advance(0.71);try v2status(l,state:"holding",sequence:held.sequence)
   }
   let retained=try request(l)
   check(retained.action=="standby" && retained.retainOnly==true && retained.sequence>held.sequence,
         "Incident starts from a retain-only successor of verified dark standby: \(name)")
   let before=ai.snapshot!, timing=ai.timing
   var actions=[String]()
   l.onRequestPublished={actions.append($0.action)}
   defer {l.onRequestPublished=nil}
   advance(name=="q14" ? 0.09605:0.0996)
   let offRequestedAfter=wall
   try unreadable(l,bytes:bytes)
   let off=try request(l)
   check(off.action=="off" && off.sequence>retained.sequence && ai.phase == .human &&
         off.sentAtUnix==offRequestedAfter,"Unavailable input publishes new full OFF in the same turn: \(name)")
   check(!l.acceptsObservation(capturedAt:now,now:now),"Pending OFF grants no observation authority: \(name)")
   advance(transitionAfter);try transition(l)
   check(try ai.phase == .human && request(l).sequence==off.sequence &&
         !l.acceptsObservation(capturedAt:now,now:now),"Scoped transition grants no darkness: \(name)")
   advance(offAfter-transitionAfter)
   let fullyOffAt=wall-0.01
   try v2status(l,offSince:fullyOffAt) {d in
    d.illuminationConfirmed=false
    if name=="p14" {d.evidenceAfter=nil}
   }
   check(try ai.phase == .human && !l.gameFaultNeedsRecheck && !l.holdingInterrupted &&
         request(l).action=="off","Matching fresh full OFF clears the brief standby interruption: \(name)")
   check(ai.timing==timing && ai.snapshot!.moves.map(\.point)==before.moves.map(\.point) &&
         ai.snapshot!.guidanceInterruption==nil && ai.snapshot!.laserRecheckReason==nil,
         "Recovery preserves the turn, clock anchor and saved history: \(name)")
   camera(l,after:0.1,paired:true)
   check(try request(l).action=="off","No cold motor admission before the normal dark flush: \(name)")
   if name=="p14" {
    camera(l,after:0.25,paired:true)
    check(try request(l).action=="off","Full OFF without a watermark cannot restart motors")
   }
   try v2status(l,offSince:fullyOffAt) {
    $0.illuminationConfirmed=false
    $0.evidenceAfter = .init(streamEpoch:l.frames.streamEpoch,frameID:frameID,timestampSource:"cameraPresentation")
   }
   camera(l,after:0.3,paired:true,age:0.251)
   check(try request(l).action=="off","Clearance over 250 ms cannot start motors after link recovery: \(name)")
   camera(l,after:0.05,paired:true)
   check(try request(l).action=="standby" && actions.allSatisfy {["off","standby"].contains($0)},
         "Fresh post-OFF clearance restores dark standby only: \(name)")
   for _ in 0..<100 where !FileManager.default.fileExists(atPath:l.firstHealthSnapshotURL.path) {
    try await Task.sleep(nanoseconds:2_000_000)
   }
   let captured=try JSONDecoder().decode(PhysicalLaserGuidance.FirstHealthSnapshot.self,
                                        from:Data(contentsOf:l.firstHealthSnapshotURL))
   check(captured.reason==(bytes==nil ? "driver_status_missing":"driver_status_undecodable") &&
         captured.statusBytes==bytes && captured.originalStatusByteCount==(bytes?.count ?? 0),
         "First unreadable input and its available bytes are preserved: \(name)")
  }

  for mode in ["deadline","late","never","second-gap","old-off-time","old-reading","owner","epoch","powered","contradictory-dark","controller","pause","changed-stream"] {
   let ai=try darkHumanStandby("brief-gap-control-"+mode),l=ai.laser
   advance(0.001);let lostWall=wall
   try unreadable(l,bytes:nil)
   advance(mode=="deadline" ? 0.2:mode=="late" ? 0.201:0.05)
   switch mode {
   case "never":advance(0.16);l.tick()
   case "second-gap":try transition(l);advance(0.01);try unreadable(l,bytes:nil)
   case "controller":try v2status(l,state:"fault")
   case "pause":ai.pause();try v2status(l,offSince:wall)
   case "changed-stream":l.cameraStreamChanged();try v2status(l,offSince:wall)
   default:
    let offSince=mode=="old-off-time" || mode=="old-reading" ? lostWall-0.01:wall
    try v2status(l,offSince:offSince,updatedAt:mode=="old-reading" ? lostWall-0.005:nil) {d in
     d.illuminationConfirmed=false
     if mode=="owner" {d.playSession = .init(source:"ai",session:UUID(),size:9)}
     if mode=="epoch" {d.streamEpoch=UUID()}
     if mode=="powered" {d.motorBusPowered=true}
     if mode=="contradictory-dark" {d.beamOffSinceUnix=wall}
    }
   }
   check(try ai.phase == .paused && request(l).action=="off","Unsafe or cancelled gap cannot recover standby: \(mode)")
   if mode=="controller" {
    check(l.controllerResetRequired && ai.snapshot!.guidanceInterruption=="controller_fault","Explicit controller fault outranks link recovery")
   } else if mode=="pause" {
    check(ai.snapshot!.guidanceInterruption==nil,"Explicit pause does not become a link fault")
   } else {
    check(ai.snapshot!.guidanceInterruption=="driver_link_lost" || ai.snapshot!.guidanceInterruption=="invalid_off_status",
          "Unproved full OFF requires native recheck: \(mode)")
   }
  }

  do {
   let ai=try fixture("brief-gap-while-lit",pending:true),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l)
   try v2status(l);try v2status(l);try v2status(l,state:"holding")
   l.verifyMoveTarget(capturedAt:now,now:now)
   check(try request(l).action=="point","Lit control starts an owned point")
   try v2status(l,state:"approaching",laserOn:true) {
    $0.illuminationConfirmed=true;$0.motorBusPowered=true
   }
   advance(0.001);let lostWall=wall
   try unreadable(l,bytes:Data([0x7b]))
   let off=try request(l)
   check(off.action=="off" && off.sentAtUnix==lostWall && l.holdingInterrupted,
         "Unreadable status while lit still requests full OFF immediately")
   advance(0.067);try transition(l)
   advance(0.04);try v2status(l,offSince:wall-0.01) {$0.illuminationConfirmed=false}
   check(try ai.phase == .paused && ai.snapshot!.guidanceInterruption=="driver_link_lost" &&
         ai.snapshot!.pendingPlacement && request(l).action=="off",
         "Fast full OFF while previously lit still pauses and preserves the pending placement")
  }
  do {
   let live=PhysicalGuidanceCoordinator.Input(now:now,wall:wall,driver:nil,streamEpoch:UUID(),
      frameAuthorityActive:false,statusBytes:nil,provenance:nil,liveStatusInvalidated:true)
   check(live.statusReadOutcome=="live_invalidated","Rejected live packet differs from missing file bytes")
  }

  let handoff=try fixture("warm-handoff",pending:true),hl=handoff.laser
  hl.setStandbyEnabled(true);hl.setEnabled(true);camera(hl)
  try v2status(hl);try v2status(hl);try v2status(hl,state:"holding")
  var clicks=0;hl.onTargetIndicated={_ in clicks+=1}
  for _ in 0..<8 {
   try transition(hl);camera(hl)
   check(try handoff.active && !hl.holdingInterrupted && request(hl).action=="standby","Fresh scoped handoff remains admitted across 1.788-second observed quiescence")
   check(!hl.acceptsObservation(capturedAt:now,now:now) && clicks==0,"Transition cannot authorize camera evidence or first-light audio")
  }
  try v2status(hl,state:"holding")
  check(handoff.active && !hl.holdingInterrupted,"Genuine dark holding completes bounded handoff")
  check(hl.acceptsObservation(capturedAt:now,now:now),"Only confirmed holding restores dark recognition")

  let prolonged=try fixture("transition-timeout",pending:true),pl=prolonged.laser
  pl.setStandbyEnabled(true);pl.setEnabled(true);camera(pl)
  try v2status(pl);try v2status(pl);try v2status(pl,state:"holding")
  let pendingBefore=prolonged.snapshot!.moves.map(\.point)
  let initialTransitionRevision=pl.sequence
  for i in 0..<13 {
   try transition(pl)
   if i==6 {pl.observeCamera(hand:true,valid:true,capturedAt:now,now:now,context:"grid")}
   camera(pl)
  }
  check(pl.sequence>initialTransitionRevision,"Handoff deadline spans hand-driven revision changes")
  check(prolonged.phase == .paused && prolonged.snapshot!.guidanceInterruption=="transition_timeout","Fresh transition heartbeats cannot renew beyond three seconds")
  check(try request(pl).action=="off" && prolonged.snapshot!.pendingPlacement && prolonged.snapshot!.moves.map(\.point)==pendingBefore,"Transition timeout preserves pending move and requests OFF")

  for invalid in ["illumination","watermark","beam-dark","session","context","epoch","setup"] {
   let ai=try fixture("bad-transition-"+invalid,pending:true),l=ai.laser
   l.setStandbyEnabled(true);l.setEnabled(true);camera(l)
   try v2status(l);try v2status(l);try v2status(l,state:"holding")
   try transition(l,mutate:{d in
    switch invalid {
    case "illumination":d.illuminationConfirmed=true
    case "watermark":d.evidenceAfter = .init(streamEpoch:l.frames.streamEpoch,frameID:0,timestampSource:"cameraPresentation")
    case "beam-dark":d.beamOffSinceUnix=wall-1
    case "session":d.playSession = .init(source:"ai",session:UUID(),size:9)
    case "context":d.cameraContext="other"
    case "epoch":d.streamEpoch=UUID()
    default:d.setupId="other"
    }
   })
   check(try request(l).action=="off" && l.holdingInterrupted,"Malformed/unrelated transition cannot maintain motor admission: \(invalid)")
   check(["illumination","watermark","beam-dark"].contains(invalid) ? ai.phase == .paused:ai.active,"Only owned malformed transition can pause this game: \(invalid)")
  }
  let absent=try fixture("link-never-returns",pending:true),al=absent.laser
  al.setStandbyEnabled(true);al.setEnabled(true);camera(al)
  try v2status(al);try v2status(al);try v2status(al,state:"holding")
  now+=linkGap;wall+=linkGap;al.tick()
  now+=3;wall+=3;al.tick()
  check(absent.phase == .paused && absent.snapshot!.guidanceInterruption=="driver_link_lost","Missing driver cannot leave own-session clock running after bounded recovery wait")

  let thermal=try fixture("native-thermal",pending:true),tl=thermal.laser;tl.setStandbyEnabled(true);tl.setEnabled(true);camera(tl)
  try v2status(tl);try v2status(tl);try v2status(tl,state:"holding")
  try v2status(tl,state:"holding",mutate:{$0.thermal?.baseC=50})
  check(thermal.phase == .paused && thermal.snapshot!.guidanceInterruption=="thermal_telemetry_unavailable","Fresh scoped native hard thermal failure pauses even before host fault classification")
  let online=try fixture("online");feed(online,online.cells);online.laser.setEnabled(true);camera(online.laser)
  online.laser.setPlaySession(.init(source:"online",session:UUID(),size:9));try status(online.laser)
  check(online.active && online.snapshot!.guidanceInterruption==nil,"Online-scoped fault cannot pause unrelated local AI")
  let oldGame=try fixture("old-game",pending:true),og=oldGame.laser;og.setEnabled(true);camera(og)
  let oldRevision=og.sequence;oldGame.finish();check(oldGame.start(),"Start a distinct game after old game ends")
  try status(og,sequence:oldRevision)
  check(oldGame.active && oldGame.snapshot!.guidanceInterruption==nil,"Old game fault cannot pause a new game")

  let during=try fixture("during-consume",pending:true),dl=during.laser;dl.setEnabled(true);camera(dl);try status(dl,reason:nil,state:"off")
  try status(dl,tick:false)
  var observed=during.cells;observed[40]="empty"
  var incoming=BoardObservation(readings:observed.enumerated().map{.init(row:$0.offset/9,col:$0.offset%9,occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)},size:9)
  incoming.capturedAt=now;incoming.handObstructed=false;during.consume(incoming,now:now)
  check(during.phase == .paused && during.snapshot!.pendingPlacement && during.snapshot!.moves.count==1,"Fault during target verification fences the remaining consume transaction")
  check(during.status.hasPrefix("AI game paused"),"Interrupted consume cannot overwrite the pause explanation")

  // Deliberate physical-off fallback after actual indication, with no driver
  // available to acknowledge OFF. No camera result predating the barrier works.
  let fallback=try fixture("illuminated-fallback",pending:true),fl=fallback.laser
  fl.setEnabled(true);camera(fl);try status(fl,reason:nil,state:"off");fl.verifyMoveTarget(capturedAt:now,now:now)
  check(try request(fl).action=="point","Fallback starts with a possibly illuminated operation")
  try status(fl);try FileManager.default.removeItem(at:fl.directory.appendingPathComponent("status.json"))
  let frozen=fallback.timing;camera(fl);fallback.confirmLaserPhysicallyOff();fallback.resume()
  check(fallback.phase == .paused && fallback.timing==frozen,"Explicit physical off does not restart clock before flushed evidence")
  camera(fl);fallback.resume();check(fallback.phase == .paused,"Early frame cannot bypass manual dark barrier")
  camera(fl);fallback.resume();check(fallback.phase == .placing,"New flushed timestamped camera evidence admits explicit camera-only Resume")
  feed(fallback,fallback.cells)
  check(fallback.phase == .human && !fallback.snapshot!.pendingPlacement,"Camera-only recognition remains usable without any driver OFF receipt")
  var reply=fallback.cells;reply[0]="white";feed(fallback,reply)
  check(fallback.snapshot!.moves.count==2,"Fresh camera-only play can accept the next legal human move")
  fl.setEnabled(true);fl.setTarget(.init(source:"ai",session:fallback.snapshot!.id,moveNumber:3,size:9,row:2,col:2,black:true,decisionReceivedAtUnix:wall));camera(fl);try status(fl,reason:nil,state:"off");fl.verifyMoveTarget(capturedAt:now,now:now)
  check(try fl.gameFaultNeedsRecheck && fl.controllerResetRequired && request(fl).action=="off","New move/re-enable cannot reuse physical-off override or bypass hard latch")

  // A real driver OFF plus explicit recheck permits disabled camera-only
  // recovery without claiming the user physically switched off the power.
  for schema2 in [false,true] {
   let ai=try fixture("disabled-driver-off-\(schema2)",pending:true),l=ai.laser
   func healthy()throws {
    if schema2 {try v2status(l)} else {try status(l,reason:nil,state:"off")}
   }
   l.setStandbyEnabled(schema2);l.setEnabled(true);camera(l)
   try healthy();try healthy()
   if schema2 {try v2status(l,state:"fault")} else {try status(l)}
   let saved=ai.snapshot!,frozen=ai.timing
   check(ai.phase == .paused && saved.pendingPlacement,"Driver fault pauses pending placement")
   l.setEnabled(false);camera(l);try healthy();ai.resume()
   check(ai.phase == .paused && ai.timing==frozen,"Fresh genuine OFF cannot bypass explicit recheck while disabled")
   l.setEnabled(true);camera(l);try healthy();try healthy();l.showAgain()
   check(!l.gameFaultNeedsRecheck && !l.controllerResetRequired && ai.phase == .paused,"Explicit recheck clears hardware requirement without resuming play")
   var actions:[String]=[]
   l.onRequestPublished={actions.append($0.action)}
   l.setEnabled(false)
   check(!l.readyToResumeFaultPausedGame(session:saved.id),"Disable requires a new matching OFF revision")
   camera(l);try healthy();try healthy()
   let statusURL=l.directory.appendingPathComponent("status.json")
   let good=try JSONSerialization.jsonObject(with:Data(contentsOf:statusURL)) as! [String:Any]
   for invalid in ["producer","revision","schema","stale","simulation","lit","not-off","revision-required","controller-fault","missing-watermark","watermark-epoch","watermark-frame","watermark-source","too-early"] {
    var bad=good
    switch invalid {
    case "producer":bad["producer"]=UUID().uuidString
    case "revision":bad["sequence"]=l.sequence-1
    case "schema":bad["schemaVersion"]=2
    case "stale":bad["updatedAtUnix"]=wall-PhysicalGuidanceContract.driverStatusMaxAgeSeconds-0.1
    case "simulation":bad["mode"]="simulation"
    case "lit":bad["laserOn"]=true
    case "not-off":bad["state"]="holding"
    case "revision-required":bad["requiresNewRevision"]=true
    case "controller-fault":bad["reasonCode"]="controller_fault"
    case "missing-watermark":bad.removeValue(forKey:"evidenceAfter")
    case "too-early":bad["offSinceUnix"]=wall
    default:
     var watermark=bad["evidenceAfter"] as! [String:Any]
     if invalid=="watermark-epoch" {watermark["streamEpoch"]=UUID().uuidString}
     if invalid=="watermark-frame" {watermark["frameID"]=frameID}
     if invalid=="watermark-source" {watermark["timestampSource"]="callback"}
     bad["evidenceAfter"]=watermark
    }
    try JSONSerialization.data(withJSONObject:bad).write(to:statusURL,options:.atomic);l.tick()
    check(!l.readyToResumeFaultPausedGame(session:saved.id),"Disabled recovery rejects \(invalid), schema2=\(schema2)")
   }
   try healthy()
   check(l.readyToResumeFaultPausedGame(session:saved.id),"Explicit recheck and genuine post-OFF frame admit disabled recovery without manual confirmation")
   now+=1.6;wall+=1.6;try healthy()
   check(!l.readyToResumeFaultPausedGame(session:saved.id),"Fresh OFF cannot make an old clear camera frame current")
   camera(l);try healthy()
   l.noteFrame(.init(streamEpoch:l.frames.streamEpoch,frameID:frameID+1,capturedAtUptime:now+0.01,arrivedAtUptime:now+0.01,capturedAtUnix:wall+0.01,timestampSource:"cameraPresentation",presentationSeconds:now+0.01))
   check(!l.readyToResumeFaultPausedGame(session:saved.id),"Current frame cannot borrow another frame's clear verdict")
   camera(l);try healthy();ai.resume()
   check(ai.phase == .placing && !l.enabled && ai.snapshot!.pendingPlacement,"Disabled recovery resumes verification, not assumed placement")
   check(ai.snapshot!.id==saved.id && ai.snapshot!.moves.map(\.point)==saved.moves.map(\.point),"Dark recovery preserves accepted game history")
   var uncertain=ai.cells;uncertain[40]="uncertain"
   try healthy();feed(ai,uncertain,count:1)
   check(ai.snapshot!.pendingPlacement && ai.phase == .placing,"Uncertain occupied target cannot advance the game during dark verification")
   for _ in 0..<3 {try healthy();feed(ai,ai.cells,count:1)}
   check(ai.phase == .human && !ai.snapshot!.pendingPlacement,"Normal whole-board evidence confirms the already placed stone")
   check(!actions.isEmpty && actions.allSatisfy{$0=="off"},"Disabled recheck, Resume and placement verification never request point or standby")
   l.onRequestPublished=nil
  }

  // Recorded 0.275 O15 failure: explicit Retry has completed, but Resume
  // has not. No target/session exists while paused. Expiry must renew only OFF
  // and re-earn dark camera proof, never resume the game or restart its clocks.
  do {
   let ai=try fixture("paused-retry-lease",pending:true),l=ai.laser
   l.setEnabled(true);camera(l);try status(l,reason:"laser_optical_fault")
   let saved=ai.snapshot!,frozen=ai.timing
   camera(l);try status(l,reason:nil,state:"off");l.showAgain()
   check(ai.phase == .paused && l.target==nil && l.playSession==nil && !l.gameFaultNeedsRecheck,
    "Recorded Retry clears recheck while leaving the game paused and targetless")
   let rejected=l.sequence
   var recoveryActions=[String](),recoveryClicks=0
   l.onRequestPublished={recoveryActions.append($0.action)}
   l.onTargetIndicated={_ in recoveryClicks+=1}
   let file=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/PausedRetryLease/expired-off.json")
   var raw=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as! [String:Any]
   raw["clockOriginUS"]=PhysicalBridgeClock.origin
   let shift=wall-(raw["updatedAtUnix"] as! Double)
   raw["offSinceUnix"]=(raw["offSinceUnix"] as! Double)+shift
   raw["producer"]=l.producer.uuidString;raw["sequence"]=rejected;raw["updatedAtUnix"]=wall
   // The actual first fault receipt had no evidenceAfter; keep that absence.
   for invalid in ["producer","revision","stale","schema","unclassified"] {
    var other=raw
    switch invalid {
    case "producer":other["producer"]=UUID().uuidString
    case "revision":other["sequence"]=rejected-1
    case "stale":other["updatedAtUnix"]=wall-PhysicalGuidanceContract.driverStatusMaxAgeSeconds-0.1
    case "schema":other["schemaVersion"]=2
    default:other["reasonCode"]="laser_optical_fault"
    }
    try JSONSerialization.data(withJSONObject:other).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
    check(l.sequence==rejected && !l.recoveringCamera,"Unowned/stale/nontransient paused receipt cannot start recovery: \(invalid)")
    ai.resume();check(ai.phase == .paused && ai.timing==frozen,"Invalid receipt cannot resume or charge paused clocks: \(invalid)")
   }
   let bytes=try JSONSerialization.data(withJSONObject:raw)
   try bytes.write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
   check(try l.sequence>rejected && l.recoveringCamera && request(l).action=="off",
    "Lease expiry after Retry advances the rejected targetless OFF revision into recovery")
   let recoverySequence=l.sequence
   l.tick();l.tick()
   check(l.sequence==recoverySequence,"Repeated old rejected receipt cannot churn recovery revisions")
   ai.resume();check(ai.phase == .paused && ai.timing==frozen,"Rejected OFF cannot resume or charge clocks")
   // A single actual OFF receipt has a stable physical timestamp/watermark;
   // only its publication timestamp changes with subsequent heartbeats.
   func healthyOFF()throws {
    var healthy=raw;healthy["sequence"]=l.sequence;healthy["updatedAtUnix"]=wall
    healthy.removeValue(forKey:"reasonCode");healthy["requiresNewRevision"]=false
    try JSONSerialization.data(withJSONObject:healthy).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
   }
   // Even repeated fresh camera frames cannot substitute for a matching
   // new-revision OFF receipt and its optical watermark.
   for _ in 0..<4 {camera(l)}
   check(l.recoveringCamera && !l.readyToResumeFaultPausedGame(session:saved.id),"Old-revision receipt cannot complete paused recovery")
   var missingWatermark=raw
   missingWatermark["sequence"]=l.sequence;missingWatermark["requiresNewRevision"]=false
   missingWatermark.removeValue(forKey:"reasonCode");missingWatermark.removeValue(forKey:"evidenceAfter")
   for _ in 0..<4 {
    missingWatermark["updatedAtUnix"]=wall
    try JSONSerialization.data(withJSONObject:missingWatermark).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic)
    camera(l)
   }
   check(l.recoveringCamera && !l.readyToResumeFaultPausedGame(session:saved.id),"Full OFF without a watermark cannot complete paused recovery")
   // Rebase a genuine new OFF barrier after the invalid evidence tests.
   raw["offSinceUnix"]=wall;raw["evidenceAfter"]=["streamEpoch":l.frames.streamEpoch.uuidString,"frameID":frameID,"timestampSource":"cameraPresentation"]
   try healthyOFF()
   ai.resume();check(ai.phase == .paused,"Healthy OFF alone cannot bypass recovery camera witnesses")
   // First frame is still inside the unchanged 300ms post-OFF flush.
   for i in 0..<4 {
    camera(l);try healthyOFF()
    if i<3 {ai.resume();check(ai.phase == .paused,"Partial clear-frame streak cannot resume")}
   }
   check(!l.recoveringCamera && l.readyToResumeFaultPausedGame(session:saved.id),"Three fresh dark witnesses restore explicit Resume eligibility")
   check(ai.phase == .paused && ai.timing==frozen && ai.snapshot!.moves.map(\.point)==saved.moves.map(\.point),
    "Recovery itself preserves the paused game and clocks")
   // A second expiry before Resume must recover too; the first successful
   // witness streak is not reusable across a new physical OFF barrier.
   raw["sequence"]=l.sequence;raw["updatedAtUnix"]=wall;raw["offSinceUnix"]=wall
   raw["evidenceAfter"]=["streamEpoch":l.frames.streamEpoch.uuidString,"frameID":frameID,"timestampSource":"cameraPresentation"]
   try JSONSerialization.data(withJSONObject:raw).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
   check(l.recoveringCamera && !l.readyToResumeFaultPausedGame(session:saved.id),"Repeated expiry revokes prior Resume readiness")
   for _ in 0..<4 {camera(l);try healthyOFF()}
   check(!l.recoveringCamera && ai.phase == .paused && ai.timing==frozen,"Repeated recovery is OFF-only and keeps clocks paused")
   check(!recoveryActions.isEmpty && recoveryActions.allSatisfy{$0=="off"} && recoveryClicks==0,
    "Paused retry recovery cannot request point/standby or announce a placement click")
   ai.resume()
   check(ai.phase == .placing && ai.snapshot!.pendingPlacement && ai.snapshot!.id==saved.id,
    "Explicit Resume restores the same pending placement")
   camera(l);try healthyOFF();l.verifyMoveTarget(capturedAt:now,now:now)
   check(try request(l).action=="point" && l.target?.session==saved.id && l.target?.moveNumber==saved.moves.count,
    "Fresh target verification after explicit Resume can aim the preserved pending move")
   l.onRequestPublished=nil;l.onTargetIndicated=nil
  }

  // Ordinary pause and an unrechecked saved hard fault do not grant the
  // special targetless retry recovery authority.
  for retryRequired in [false,true] {
   let ai=try fixture("no-retry-authority-\(retryRequired)",pending:true),l=ai.laser
   l.setEnabled(true);camera(l)
   if retryRequired {try status(l,reason:"laser_optical_fault")} else {ai.pause()}
   let revision=l.sequence,frozen=ai.timing
   try status(l,reason:"request_lease_expired")
   check(l.sequence==revision && !l.recoveringCamera && ai.phase == .paused && ai.timing==frozen,
    "Targetless recovery requires an earlier explicit Retry, savedFault=\(retryRequired)")
   if retryRequired {check(l.gameFaultNeedsRecheck,"Transient receipt cannot clear an unrechecked hard fault")}
  }

  // A queued engine result cannot commit after the fault callback returns.
  var continuation:CheckedContinuation<String,Never>?
  let thinkingFolder=root.appendingPathComponent("thinking")
  let thinkingLaser=PhysicalLaserGuidance(directory:thinkingFolder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
  let thinking=PhysicalAI(directory:thinkingFolder,generate:{_,_ in await withCheckedContinuation {continuation=$0}},laser:thinkingLaser,uptime:{now},wallTime:{wall})
  thinking.draft.size=9;thinking.draft.humanBlack=false;check(thinking.start(),"Start thinking fixture")
  feed(thinking,thinking.cells);await Task.yield()
  check(thinking.phase == .thinking && continuation != nil,"AI completion is pending")
  thinkingLaser.setEnabled(true);camera(thinkingLaser);try status(thinkingLaser,reason:"controller_fault")
  let pausedTiming=thinking.timing
  continuation?.resume(returning:"E5");await Task.yield();await Task.yield()
  check(thinking.phase == .paused && thinking.snapshot!.moves.isEmpty && thinking.timing==pausedTiming,"Late AI completion cannot commit or switch clocks after fault")

  // Healthy OFF/recheck is not a game resume; explicit Resume is still required.
  let recover=try fixture("recover",pending:true),rl=recover.laser;rl.setEnabled(true);camera(rl);try status(rl)
  camera(rl);try status(rl,reason:nil,state:"off");rl.showAgain()
  check(recover.phase == .paused,"Hardware/native recovery never resumes game automatically")
  try status(rl,reason:nil,state:"off");recover.resume()
  check(recover.phase == .placing && recover.snapshot!.pendingPlacement && recover.snapshot!.moves.count==1,"Explicit healthy Resume restores same pending AI move")
  check(recover.snapshot!.guidanceInterruption==nil && recover.snapshot!.laserRecheckReason==nil,"Healthy OFF plus explicit recheck clears durable requirement at the next saved checkpoint")
  if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_HOST_FAULT_STATUS_FIXTURES"] {
   struct Manifest:Decodable {
    struct Fixture:Decodable {let file:String;let expectedAutoPause:Bool}
    struct Recovery:Decodable {let reasonCode:String;let faultFile:String;let confirmedOffFile:String;let healthyOffFile:String}
    let fixtures:[Fixture];let recoverySequences:[Recovery]?
   }
   let folder=URL(fileURLWithPath:path)
   let manifest=try JSONDecoder().decode(Manifest.self,from:Data(contentsOf:folder.appendingPathComponent("manifest.json")))
   check(!manifest.fixtures.isEmpty,"Actual host fault fixture manifest is nonempty")
   func rebound(_ file:String,_ l:PhysicalLaserGuidance,sequence:Int?=nil)throws->[String:Any] {
    let r=try request(l)
    var raw=try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(file))) as! [String:Any]
    raw["clockOriginUS"]=PhysicalBridgeClock.origin
    let previous=(raw["updatedAtUnix"] as? Double) ?? wall
    raw["schemaVersion"]=r.schemaVersion;raw["producer"]=l.producer.uuidString;raw["sequence"]=sequence ?? l.sequence;raw["updatedAtUnix"]=wall
    raw["playSession"]=try JSONSerialization.jsonObject(with:JSONEncoder().encode(r.playSession),options:.fragmentsAllowed)
    raw["cameraContext"]=r.cameraContext;raw["streamEpoch"]=l.frames.streamEpoch.uuidString;raw["setupId"]="setup"
    for key in ["offSinceUnix","beamOffSinceUnix"] {if let old=raw[key] as? Double {raw[key]=old+(wall-previous)}}
    for key in ["evidenceAfter","darkEvidenceAfter"] {if var e=raw[key] as? [String:Any] {e["streamEpoch"]=l.frames.streamEpoch.uuidString;e["frameID"]=frameID;raw[key]=e}}
    if var t=raw["thermal"] as? [String:Any],let old=t["receivedAtUnix"] as? Double {t["receivedAtUnix"]=old+(wall-previous);raw["thermal"]=t}
    return raw
   }
   func deliver(_ raw:[String:Any],_ l:PhysicalLaserGuidance)throws {
    let data=try JSONSerialization.data(withJSONObject:raw);_=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:data)
    try data.write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
   }
   for item in manifest.fixtures {
    let ai=try fixture("host-"+item.file),l=ai.laser;feed(ai,ai.cells)
    l.setStandbyEnabled(true);l.setEnabled(true);camera(l);try v2status(l);try v2status(l);try v2status(l,state:"holding")
    check(try ai.phase == .human && l.target==nil && request(l).action=="standby","Host fixture starts in real targetless active-game v2 scope")
    let r=try request(l)
    var raw=try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(item.file))) as! [String:Any]
    raw["clockOriginUS"]=PhysicalBridgeClock.origin
    let oldUpdated=(raw["updatedAtUnix"] as? Double) ?? wall
    raw["producer"]=l.producer.uuidString;raw["sequence"]=l.sequence;raw["updatedAtUnix"]=wall
    raw["playSession"]=try JSONSerialization.jsonObject(with:JSONEncoder().encode(r.playSession),options:.fragmentsAllowed)
    raw["cameraContext"]=r.cameraContext;raw["streamEpoch"]=l.frames.streamEpoch.uuidString;raw["setupId"]="setup"
    for key in ["offSinceUnix","beamOffSinceUnix"] {if let previous=raw[key] as? Double {raw[key]=previous+(wall-oldUpdated)}}
    for key in ["evidenceAfter","darkEvidenceAfter"] {if var evidence=raw[key] as? [String:Any] {evidence["streamEpoch"]=l.frames.streamEpoch.uuidString;raw[key]=evidence}}
    if var thermal=raw["thermal"] as? [String:Any],let received=thermal["receivedAtUnix"] as? Double {thermal["receivedAtUnix"]=received+(wall-oldUpdated);raw["thermal"]=thermal}
    let data=try JSONSerialization.data(withJSONObject:raw)
    _=try JSONDecoder().decode(PhysicalLaserGuidance.DriverStatus.self,from:data)
    try data.write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
    check((ai.phase == .paused)==item.expectedAutoPause,"Actual host classification drives native pause correctly: \(item.file)")
    check(ai.snapshot!.moves.count==1,"Host fixture cannot fabricate a move")
   }
   check(manifest.recoverySequences?.count==4,"Actual host transient recovery chains are present")
   for chain in manifest.recoverySequences ?? [] {
    for mode in ["v2-point","v2-standby","v1-point","v1-off"] {
     let point=mode.hasSuffix("point"),v2=mode.hasPrefix("v2")
     let ai=try fixture("sequence-"+chain.reasonCode+mode,pending:point),l=ai.laser
     if !point {feed(ai,ai.cells)}
     l.setStandbyEnabled(v2);l.setEnabled(true);camera(l)
     if v2 {try v2status(l);try v2status(l);try v2status(l,state:"holding")}
     else {try status(l,reason:nil,state:"off")}
     if point {l.verifyMoveTarget(capturedAt:now,now:now)}
     let failed=l.sequence
     try deliver(rebound(chain.faultFile,l),l)
     let recoveryRevision=l.sequence
     check(ai.active && !l.gameFaultNeedsRecheck,"Bootstrap unknown-light transient is not a hard thermal diagnosis")
     check(try request(l).action=="off" && recoveryRevision>failed,"Transient issues a new OFF revision")
     try deliver(rebound(chain.confirmedOffFile,l,sequence:failed),l)
     try deliver(rebound(chain.faultFile,l,sequence:failed),l)
     check(try request(l).action=="off" && l.sequence==recoveryRevision,"Rejected original fault/OFF cannot authorize recovery or churn revisions")
     if mode=="v2-standby" {now+=1;wall+=1;l.tick();check(l.sequence==recoveryRevision && ai.active,"Delayed healthy OFF keeps scoped transient recovery pending")}
     if chain.reasonCode=="hand_obstructed",mode=="v2-point" {
      l.observeCamera(hand:true,valid:true,capturedAt:now,now:now,context:"grid")
      check(try request(l).action=="off" && ai.active,"Hand during transient OFF wait keeps recovery scoped and beam off")
     }
     var healthy=try rebound(chain.healthyOffFile,l)
     try deliver(healthy,l)
     check(try request(l).action=="off","Healthy new-revision OFF alone cannot restore marking")
     now+=0.35;wall+=0.35
     for i in 0..<3 {
      healthy["updatedAtUnix"]=wall;try deliver(healthy,l);camera(l)
      if point {l.verifyMoveTarget(capturedAt:now,now:now)}
      if i<2 {check(try request(l).action=="off","Three fresh clear post-watermark frames are required")}
     }
     check(try request(l).action==(point ? "point":v2 ? "standby":"off"),"Same operation recovers from actual host chain: \(chain.reasonCode)/\(mode)")
     check(!l.recoveringCamera && !l.suppressed && ai.active,"Recovery clears only transient state without pausing or changing game")
     if mode=="v1-off" {for _ in 0..<3 {healthy["updatedAtUnix"]=wall;try deliver(healthy,l)};check(l.sequence==recoveryRevision && !l.recoveringCamera,"Healthy reason echo cannot restart targetless v1 recovery")}
    }
   }
   if let chain=manifest.recoverySequences?.first {
    var pending:CheckedContinuation<String,Never>?
    let folder=root.appendingPathComponent("decision-during-recovery")
    let l=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
    let ai=PhysicalAI(directory:folder,generate:{_,_ in await withCheckedContinuation {pending=$0}},laser:l,uptime:{now},wallTime:{wall})
    ai.draft.size=9;ai.draft.humanBlack=false;check(ai.start(),"Start AI decision/recovery fixture");feed(ai,ai.cells)
    for _ in 0..<10 {if pending != nil {break};await Task.yield()}
    check(ai.phase == .thinking && pending != nil,"Authoritative AI completion waits during targetless recovery")
    l.setStandbyEnabled(true);l.setEnabled(true);camera(l);try v2status(l);try v2status(l);try v2status(l,state:"holding")
    try deliver(rebound(chain.faultFile,l),l)
    let oldOFF=l.sequence
    let oldHealthy=try rebound(chain.healthyOffFile,l)
    pending?.resume(returning:"E5")
    for _ in 0..<10 {if ai.phase != .thinking {break};await Task.yield()}
    check(ai.phase == .placing && ai.snapshot!.moves.count==1 && l.sequence>oldOFF,"New AI target revokes old recovery evidence with a fresh OFF revision")
    try deliver(oldHealthy,l);check(try request(l).action=="off","Prior targetless healthy receipt cannot authorize new point")
    var healthy=try rebound(chain.healthyOffFile,l);try deliver(healthy,l);now+=0.35;wall+=0.35
    for i in 0..<3 {healthy["updatedAtUnix"]=wall;try deliver(healthy,l);camera(l);l.verifyMoveTarget(capturedAt:now,now:now);if i<2 {check(try request(l).action=="off","New decision needs its own three fresh frames")}}
    check(try request(l).action=="point" && l.target?.row==4 && l.target?.col==4 && ai.phase == .placing,"Same-game decision received during recovery resumes without a manual latch or phantom placement")

    let paused=try fixture("manual-pause-during-recovery",pending:true),pl=paused.laser
    pl.setStandbyEnabled(true);pl.setEnabled(true);camera(pl);try v2status(pl);try v2status(pl);try v2status(pl,state:"holding")
    pl.verifyMoveTarget(capturedAt:now,now:now);try deliver(rebound(chain.faultFile,pl),pl)
    let pausedID=paused.snapshot!.id,pausedMoves=paused.snapshot!.moves.map(\.point)
    paused.pause()
    check(try paused.phase == .paused && paused.snapshot!.pendingPlacement && paused.snapshot!.id==pausedID && paused.snapshot!.moves.map(\.point)==pausedMoves && request(pl).action=="off","Explicit Pause during transient recovery preserves pending game and requests full OFF")
    try deliver(rebound(chain.healthyOffFile,pl),pl)
    paused.resume();camera(pl);try v2status(pl);try v2status(pl);try v2status(pl)
    camera(pl);pl.verifyMoveTarget(capturedAt:now,now:now)
    check(try paused.phase == .placing && !pl.gameFaultNeedsRecheck && !pl.holdingInterrupted && request(pl).action=="point","Explicit Resume uses new OFF/camera admission without manufacturing a permanent transient latch")

    for mutation in ["session","context","epoch","setup","hard-controller","stone-seen","target-session","target-source","target-size"] {
     let ai=try fixture("blocked-recovery-"+mutation,pending:true),l=ai.laser
     l.setStandbyEnabled(true);l.setEnabled(true);camera(l);try v2status(l);try v2status(l);try v2status(l,state:"holding")
     l.verifyMoveTarget(capturedAt:now,now:now);try deliver(rebound(chain.faultFile,l),l)
     var healthy=try rebound(chain.healthyOffFile,l)
     switch mutation {
     case "session":healthy["playSession"]=["source":"ai","session":UUID().uuidString,"size":9]
     case "context":healthy["cameraContext"]="wrong-camera"
     case "epoch":healthy["streamEpoch"]=UUID().uuidString
     case "setup":healthy["setupId"]="wrong-setup"
     case "hard-controller":healthy["state"]="fault";healthy["reasonCode"]="controller_fault";healthy["requiresNewRevision"]=true
     case "target-session","target-source","target-size":
      l.setTarget(.init(source:mutation=="target-source" ? "online":"ai",session:mutation=="target-session" ? UUID():ai.snapshot!.id,
          moveNumber:1,size:mutation=="target-size" ? 19:9,row:4,col:4,black:true,decisionReceivedAtUnix:wall))
     default:l.suppress("stone_seen_at_target")
     }
     now+=0.35;wall+=0.35
     for _ in 0..<4 {healthy["updatedAtUnix"]=wall;try deliver(healthy,l);camera(l);l.verifyMoveTarget(capturedAt:now,now:now)}
     if mutation=="stone-seen" {
      let r=try request(l);check(r.action != "point" && l.suppressed && (r.action != "standby" || r.target==nil),"Observed stone remains optically suppressed; dark holding may continue")
     } else {check(try request(l).action=="off","Recovery cannot clear contradictory scope or stronger latch: \(mutation)")}
     if mutation=="hard-controller" {check(ai.phase == .paused && l.controllerResetRequired,"Hard controller fault during transient wait remains latched")}
    }
   }
  }
  print("PASS \(checks) automatic guidance-fault continuity checks")
 }
}
