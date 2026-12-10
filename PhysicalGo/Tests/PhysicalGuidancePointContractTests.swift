// Actual host-published point conversation through the native guidance facade.
// Hardware and optical proof are explicitly simulated in paired_contract_host.py.
// Producer/revision/stream identity is rebased to this isolated facade; target and
// source evidence ages/content remain those exported by the host publisher.
import Foundation

@main struct PhysicalGuidancePointContractTests {
 @MainActor static func main() throws {
  typealias L=PhysicalLaserGuidance
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("point-contract-"+UUID().uuidString)
  defer {try? FileManager.default.removeItem(at:root)}
  var checks=0
  func check(_ value:Bool,_ reason:String) {precondition(value,reason);checks+=1}
  final class Clock {var now=100.0;var wall=1000.0}
  let clock=Clock()
  var frameID:UInt64=100
  var context="point-contract-camera"
  var setup="fixture-setup"
  func request(_ l:L)throws->L.Request {try JSONDecoder().decode(L.Request.self,from:Data(contentsOf:l.directory.appendingPathComponent("request.json")))}
  func frame(_ l:L) {
   frameID+=1
   l.noteFrame(.init(streamEpoch:l.frames.streamEpoch,frameID:frameID,capturedAtUptime:clock.now,arrivedAtUptime:clock.now,capturedAtUnix:clock.wall,timestampSource:"cameraPresentation",presentationSeconds:clock.now))
   l.observeCamera(hand:false,valid:true,capturedAt:clock.now,now:clock.now,context:context)
  }
  func bootstrapStatus(_ l:L,state:String="off",calibration:PhysicalGuidanceContract.CalibrationResult?=nil,
                       staleRevision:Bool=false)throws {
   let r=try request(l),held=state=="holding"
   let watermark=L.EvidenceAfter(streamEpoch:l.frames.streamEpoch,frameID:1,timestampSource:"cameraPresentation")
   let value=L.DriverStatus(schemaVersion:r.schemaVersion,producer:l.producer,sequence:r.sequence-(staleRevision ? 1:0),updatedAtUnix:clock.wall,mode:"hardware",state:state,laserOn:false,offSinceUnix:held ? nil:clock.wall-1,detail:"Isolated bootstrap",evidenceAfter:held ? nil:watermark,setupId:setup,capabilities:["darkMotorStandbyV1","adaptiveStartupCalibrationV1"],playSession:r.playSession,cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,motorsHeld:held,motorBusPowered:held,beamOffSinceUnix:held ? clock.wall-1:nil,darkEvidenceAfter:held ? watermark:nil,thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:clock.wall,sampleAgeUpperMs:100,baseC:20,tiltC:21,maxBaseC:22,maxTiltC:23,unavailableReason:held ? nil:"power_off",controllerSession:"A1B2C3D4",controllerGeneration:1),calibrationResult:calibration)
   try JSONEncoder().encode(value).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
  }
  func activate(_ name:String,target:L.Target)throws->L {
   let l=L(directory:root.appendingPathComponent(name),automatic:false,wallTime:{clock.wall},uptime:{clock.now})
   l.setPlaySession(.init(source:target.source,session:target.session,size:target.size));l.setStandbyEnabled(true);l.setEnabled(true);frame(l)
   try bootstrapStatus(l);try bootstrapStatus(l);try bootstrapStatus(l,state:"holding")
   l.setTarget(target);frame(l);try bootstrapStatus(l,state:"holding")
   if target.purpose=="adaptiveCalibration" {l.verifyCalibration(capturedAt:clock.now,now:clock.now)}
   else {l.verifyMoveTarget(capturedAt:clock.now,now:clock.now)}
   check(try request(l).action=="point","Fixture must enter point admission through actual native OFF/holding gates")
   return l
  }
  let control=L.Target(source:"ai",session:UUID(),moveNumber:14,size:19,row:5,col:4,black:false,decisionReceivedAtUnix:clock.wall)
  let quiet=try activate("no-host-proof",target:control)
  var quietCues=0;quiet.onTargetIndicated={_ in quietCues+=1};quiet.tick()
  check(quietCues==0,"Admitted point without host optical confirmation emits no indication")
  quiet.setEnabled(false)
  let calibration=L.Target(source:"ai",session:UUID(),moveNumber:1,size:19,row:9,col:9,
                           black:false,decisionReceivedAtUnix:clock.wall,purpose:"adaptiveCalibration")
  let startup=try activate("quick-calibration",target:calibration)
  var calibrationCues=0;startup.onTargetIndicated={_ in calibrationCues+=1}
  let calibrated=PhysicalGuidanceContract.CalibrationResult(outcome:"ready",probes:8,elapsedSeconds:12)
  check(startup.adaptiveCalibrationAvailable,"Matching hardware advertises quick calibration")
  try bootstrapStatus(startup,state:"holding",calibration:calibrated)
  check(startup.adaptiveCalibrationResult==nil,"Powered darkness cannot finish calibration")
  try bootstrapStatus(startup,calibration:calibrated,staleRevision:true)
  check(startup.adaptiveCalibrationResult==nil,"An old revision cannot finish calibration")
  try bootstrapStatus(startup,calibration:calibrated)
  check(startup.adaptiveCalibrationResult?.probes==8,"Matching full OFF admits calibration completion")
  check(try request(startup).action=="off","Completion retires the calibration point")
  check(calibrationCues==0,"Calibration never announces a stone placement")
  let firstMove=L.Target(source:"ai",session:calibration.session,moveNumber:1,size:19,row:7,col:6,
                        black:true,decisionReceivedAtUnix:clock.wall)
  startup.setTarget(firstMove)
  check(startup.adaptiveCalibrationResult==nil,"Ordinary first move cannot reuse the calibration receipt")
  frame(startup);try bootstrapStatus(startup);try bootstrapStatus(startup,state:"holding")
  startup.verifyMoveTarget(capturedAt:clock.now,now:clock.now)
  check(try request(startup).target==firstMove,"Fresh first aim uses normal target admission")
  startup.setEnabled(false)

  let aiLaser=L(directory:root.appendingPathComponent("new-game-bridge"),automatic:false,
                wallTime:{clock.wall},uptime:{clock.now})
  aiLaser.setStandbyEnabled(true);aiLaser.setEnabled(true);frame(aiLaser);try bootstrapStatus(aiLaser)
  let ai=PhysicalAI(directory:root.appendingPathComponent("new-game"),generate:{_,_ in "pass"},
                    laser:aiLaser,uptime:{clock.now},wallTime:{clock.wall})
  ai.draft.size=19;ai.draft.humanBlack=true
  check(ai.start(),"A fresh assisted game can enter checking")
  func observeEmpty() throws {
   clock.now+=0.25;clock.wall+=0.25
   frame(aiLaser)
   for _ in 0..<2 {
    let action=try request(aiLaser).action
    try bootstrapStatus(aiLaser,state:action=="standby" ? "holding":"off")
   }
   var observation=BoardObservation(readings:(0..<361).map {
       .init(row:$0/19,col:$0%19,occupancy:.empty,confidence:1,delta:0)
   },size:19)
   observation.capturedAt=clock.now;observation.handObstructed=false
   ai.consume(observation,now:clock.now)
  }
  for _ in 0..<6 {try observeEmpty()}
  check(ai.phase == .checking && ai.snapshot?.moves.isEmpty==true,
        "Calibration keeps the fresh game in checking without recording a move")
  check(ai.timing.saved(at:clock.now).blackSeconds==0,"Calibration time is outside the player's clock")
  check(try request(aiLaser).target?.purpose=="adaptiveCalibration","Verified empty board yields the dedicated calibration request")
  try bootstrapStatus(aiLaser,calibration:calibrated)
  for _ in 0..<4 where ai.phase == .checking {try observeEmpty()}
  check(ai.phase == .human && ai.snapshot?.moves.isEmpty==true,"Verified OFF and empty board start ordinary play")
  ai.pause()
  guard let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_HOST_POINT_FIXTURES"] else {
   print("PASS \(checks) native point conversation checks (external fixture block not requested)");return
  }
  let folder=URL(fileURLWithPath:path)
  func json(_ name:String)throws->[String:Any] {try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(name))) as! [String:Any]}
  let manifest=try json("manifest.json")
  let target=try JSONDecoder().decode(L.Target.self,from:JSONSerialization.data(withJSONObject:manifest["target"]!))
  let adequate=try json("host-adequate.json")
  let proof=adequate["opticalEvidence"] as! [String:Any]
  context=adequate["cameraContext"] as! String;setup=adequate["setupId"] as! String
  let captureWall=proof["capturedAtUnix"] as! Double,captureUp=proof["capturedAtUptime"] as! Double
  func useClock(_ raw:[String:Any]) {clock.wall=raw["updatedAtUnix"] as! Double;clock.now=captureUp+(clock.wall-captureWall)}
  func adapted(_ raw:[String:Any],to l:L)throws->[String:Any] {
   var value=raw
   value["producer"]=l.producer.uuidString;value["sequence"]=l.sequence;value["streamEpoch"]=l.frames.streamEpoch.uuidString
   // Preserve actual host target/session/context and all source clocks. Only
   // process-local producer/revision/epoch and the flush frame watermark rebase.
   for key in ["evidenceAfter","darkEvidenceAfter"] {
    if var marker=value[key] as? [String:Any] {marker["streamEpoch"]=l.frames.streamEpoch.uuidString;marker["frameID"]=1;value[key]=marker}
   }
   if var evidence=value["opticalEvidence"] as? [String:Any] {
    evidence["producer"]=l.producer.uuidString;evidence["requestSequence"]=l.sequence;evidence["streamEpoch"]=l.frames.streamEpoch.uuidString
    value["opticalEvidence"]=evidence
   }
   return value
  }
  func deliver(_ value:[String:Any],to l:L)throws {
   try JSONSerialization.data(withJSONObject:value).write(to:l.directory.appendingPathComponent("status.json"),options:.atomic);l.tick()
  }
  useClock(adequate)
  let live=try activate("valid-conversation",target:target)
  var cues=[L.Target]();live.onTargetIndicated={cues.append($0)}
  for name in ["host-approaching-lit.json","host-approaching-dark.json"] {
   let raw=try json(name)
   // These precede adequate by only synchronous fake-worker calls. Preserve
   // their ages; consuming at the adequate clock is still within freshness.
   try deliver(adapted(raw,to:live),to:live)
   check(cues.isEmpty,"Approaching light/dark must not announce target confirmation")
   check(try request(live).action=="point","Approaching feedback preserves current point")
  }
  let accepted=try adapted(adequate,to:live)
  try deliver(accepted,to:live)
  check(cues==[target],"Actual host adequate proof reaches native indication for the exact exported target")
  check(live.lifecyclePhase == .indicating(target),"Confirmed host proof selects indicating phase")
  try deliver(accepted,to:live)
  check(cues==[target],"Duplicate actual host adequate status does not repeat click")
  for kind in ["missing-proof","expired-source","old-revision","foreign-producer","foreign-epoch","wrong-target","wrong-controller"] {
   let raw=try json(kind=="expired-source" ? "host-adequate-expired-source.json":"host-adequate.json")
   useClock(raw)
   let l=try activate(kind,target:target)
   var emitted=0;l.onTargetIndicated={_ in emitted+=1}
   var value=try adapted(raw,to:l)
   switch kind {
   case "missing-proof":value.removeValue(forKey:"opticalEvidence")
   case "old-revision":value["sequence"]=l.sequence-1
   case "foreign-producer":value["producer"]=UUID().uuidString
   case "foreign-epoch":value["streamEpoch"]=UUID().uuidString
   case "wrong-target":
    var p=value["opticalEvidence"] as! [String:Any];var t=p["target"] as! [String:Any]
    t["col"]=(target.col+1)%target.size;p["target"]=t;value["opticalEvidence"]=p
   case "wrong-controller":
    var thermal=value["thermal"] as! [String:Any];thermal["controllerGeneration"]=2;value["thermal"]=thermal
   default:break
   }
   try deliver(value,to:l)
   check(emitted==0,"\(kind) cannot announce the target")
   check(l.lifecyclePhase != .indicating(target),"\(kind) cannot enter indicating")
   l.setEnabled(false)
  }
  useClock(adequate)
  live.setEnabled(false)
  check(try request(live).action=="off","Pause publishes OFF before obsolete positive feedback")
  try deliver(accepted,to:live)
  check(cues==[target],"Old actual adequate result cannot reannounce after pause")
  check(try request(live).action=="off","Old actual adequate result cannot restart point")
  let transition=try json("host-transitioning.json")
  useClock(transition)
  try deliver(adapted(transition,to:live),to:live)
  check(!live.acceptsObservation(capturedAt:clock.now,now:clock.now,requireDarkEvidence:true),"Actual transitioning status is not dark evidence")
  let off=try json("host-off.json")
  useClock(off);clock.wall+=0.4;clock.now+=0.4
  try deliver(adapted(off,to:live),to:live);frame(live)
  check(try request(live).action=="off","Actual full OFF preserves paused intent")
  check(!live.acceptsObservation(capturedAt:clock.now,now:clock.now,requireDarkEvidence:true),"Closing schema2 advances to a legacy OFF handshake; prior receipt cannot authorize successor")
  check(try request(live).schemaVersion==1,"Disabling completes monitored motor lifecycle and publishes legacy OFF")
  // Invalid camera evidence forces OFF within the current monitored session.
  // A new raw frame after the receipt may enter recognition; this does not
  // assert hand clearance or target validity and does not authorize light.
  let flushed=try activate("actual-off-flush",target:target)
  flushed.invalidateCamera()
  check(try request(flushed).action=="off","Camera invalidation requests OFF within the current motor session")
  try deliver(adapted(off,to:flushed),to:flushed)
  frameID+=1
  flushed.noteFrame(.init(streamEpoch:flushed.frames.streamEpoch,frameID:frameID,capturedAtUptime:clock.now,arrivedAtUptime:clock.now,capturedAtUnix:clock.wall,timestampSource:"cameraPresentation",presentationSeconds:clock.now))
  check(flushed.acceptsObservation(capturedAt:clock.now,now:clock.now,requireDarkEvidence:true),"Actual full OFF plus newer flushed frame permits observation")
  flushed.setEnabled(false)
  check(cues==[target],"OFF/flush completion does not generate another indication")
  print("PASS \(checks) native point conversation checks")
 }
}
