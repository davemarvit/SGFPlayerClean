import Foundation
import CoreGraphics
import Combine

/// Offline controller + real frame-broker counter/epoch tests. Every observation
/// and timestamp here is synthetic; no app, camera, defaults or serial access.
@main struct PhysicalAIManualPlacementTests {
 @MainActor static func main() async throws {
  setbuf(stdout,nil)
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("manual-white-"+UUID().uuidString)
  defer {IsolatedExperimentModel.cleanup();try? FileManager.default.removeItem(at:root)}
  var now=100.0,wall=1000.0,checks=0,failures=0
  var engineCalls=[String:Int]()
  func check(_ condition:Bool,_ label:String) {checks+=1;if !condition {failures+=1;print("FAIL \(label)")}}
  func fixture(_ name:String,moves:[Int?]=[10,40],humanBlack:Bool=true,pending:Bool=true)throws->PhysicalAI {
   let dir=root.appendingPathComponent(name);try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=9;settings.humanBlack=humanBlack
   let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves.map{.init(point:$0,decisionReceivedAtUnix:999)},pendingPlacement:pending,
     timing:PhysicalAITiming(blackSeconds:2602.56209045765,whiteSeconds:95.67349762585945,blackToPlay:moves.count%2==0))
   try JSONEncoder().encode(saved).write(to:dir.appendingPathComponent("current.json"))
   return load(dir)
  }
  func load(_ dir:URL)->PhysicalAI {
   let laser=PhysicalLaserGuidance(directory:dir.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   return PhysicalAI(directory:dir,generate:{_,_ in engineCalls[dir.path,default:0]+=1;try await Task.sleep(nanoseconds:60_000_000_000);return "pass"},laser:laser,uptime:{now},wallTime:{wall})
  }
  func dir(_ ai:PhysicalAI)->URL {ai.savedURL!.deletingLastPathComponent()}
  func frame(_ ai:PhysicalAI,context:String="new-grid",hand:Bool?=false,valid:Bool=true,source:String="cameraPresentation",step:Double=0.25) {
   now+=step;wall+=step
   let l=ai.laser
   let f=l.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:source,presentationSeconds:source=="cameraPresentation" ? now:nil),now:now,wall:wall)
   l.noteFrame(f);l.observeCamera(hand:hand,valid:valid,capturedAt:now,now:now,context:context)
  }
  @discardableResult func observe(_ ai:PhysicalAI,values:[String]?=nil,unknown:Set<Int>=[40],context:String="new-grid",hand:Bool?=false,valid:Bool=true,source:String="cameraPresentation",manual:Set<Int>=[],footprints:[StoneFootprint]=[],covered:Set<Int>=[],model:ExperimentModel?=nil,appearance:(GrayFrame,BoardCalibration)?=nil)->BoardObservation {
   frame(ai,context:context,hand:hand,valid:valid,source:source)
   var o=BoardObservation(readings:(values ?? ai.cells).enumerated().map {p,v in
    .init(row:p/9,col:p%9,occupancy:unknown.contains(p) ? .uncertain:Occupancy(rawValue:v)!,confidence:unknown.contains(p) ? 0.5:1,delta:0)
   },size:9)
   o.capturedAt=now;o.handObstructed=hand;o.manualPoints=manual;o.footprints=footprints;o.coveredGridPoints=covered
   let image=appearance.flatMap { frame,grid in
    ai.laser.diagnosticFrame(capturedAt:now).map {PhysicalAI.AppearanceFrame(frame:frame,calibration:grid,metadata:$0)}
   }
   if let model {model.deliverLiveObservation(o,now:now,appearance:image)} else {ai.consume(o,now:now,appearance:image)}
   return o
  }
  func prepare(_ ai:PhysicalAI) {
   frame(ai);ai.confirmLaserPhysicallyOff()
   observe(ai);observe(ai)
  }
  let coldOff=try fixture("cold-start-off")
  let coldTiming=coldOff.timing
  check(coldOff.canConfirmLaserPhysicallyOff && !coldOff.laser.physicalOffCameraReady,
        "Cold reload displays camera wait before offering an OFF assertion")
  coldOff.confirmLaserPhysicallyOff()
  check(!coldOff.hasManualPhysicalOff && coldOff.phase == .paused && coldOff.timing==coldTiming,
        "Click before any camera view creates no OFF barrier and preserves the paused game")
  frame(coldOff,valid:false)
  check(!coldOff.laser.physicalOffCameraReady,"Camera context alone is insufficient while alignment is invalid")
  frame(coldOff,hand:true)
  check(!coldOff.laser.physicalOffCameraReady,"A hand blocks OFF assertion readiness")
  frame(coldOff)
  check(coldOff.laser.physicalOffCameraReady,"Fresh aligned clear camera enables OFF assertion")
  coldOff.laser.invalidateCamera()
  check(!coldOff.laser.physicalOffCameraReady,"Camera revocation disables an already-open OFF confirmation")
  coldOff.confirmLaserPhysicallyOff()
  check(!coldOff.hasManualPhysicalOff && coldOff.phase == .paused,"A delayed dialog action cannot assert OFF with revoked camera")
  frame(coldOff)
  now+=1.5;wall+=1.5
  coldOff.confirmLaserPhysicallyOff()
  check(!coldOff.hasManualPhysicalOff,"A stale clear camera cannot support an OFF assertion")
  frame(coldOff);coldOff.confirmLaserPhysicallyOff()
  check(coldOff.hasManualPhysicalOff && coldOff.phase == .paused && coldOff.timing==coldTiming,
        "Retry after fresh camera succeeds without unpausing or changing clocks")
  let offScope=PhysicalGuidanceContract.PlaySession(source:"ai",session:coldOff.snapshot!.id,size:9)
  check(coldOff.laser.manualPlacementAuthority(session:offScope)==nil,"OFF assertion cannot reuse its pre-confirmation camera frame")
  frame(coldOff)
  check(coldOff.laser.manualPlacementAuthority(session:offScope)==nil,"OFF assertion still needs the existing flush delay")
  frame(coldOff)
  check(coldOff.laser.manualPlacementAuthority(session:offScope) != nil,"Fresh post-confirmation camera supplies ordinary dark authority")
  coldOff.resume()
  check(coldOff.phase == .placing && coldOff.snapshot!.moves.count==2,"Qualified Resume preserves the pending placement and move history")
  coldOff.pause()

  let ordinary=try fixture("cold-board-only-resume")
  ordinary.resume()
  check(ordinary.phase == .placing && !ordinary.hasManualPhysicalOff,
        "Ordinary board-only Resume remains available without an OFF assertion")
  ordinary.pause()
  func offer(_ ai:PhysicalAI)->PhysicalAI.ManualPlacementOffer {
   guard let value=ai.beginManualPlacement(orientation:0) else {fatalError("Expected eligible fixture")};return value
  }
  let publishing=try fixture("availability-publication")
  var availability=[Bool]()
  let subscription=publishing.$manualPlacementAvailable.sink {availability.append($0)}
  prepare(publishing);for _ in 0..<10 {observe(publishing)}
  check(availability == [false,true],"Stable eligible frames publish availability once, not twice per camera cycle")
  observe(publishing,hand:true);observe(publishing)
  check(availability == [false,true,false,true],"Availability publishes actual loss and recovery")
  publishing.interruptObservation(reason:"camera_hand_obstruction")
  publishing.interruptObservation(reason:"camera_hand_obstruction")
  check(availability == [false,true,false,true,false],"Repeated camera early-return callbacks publish unavailable only once")
  subscription.cancel()
  let paused=try fixture("paused");let original=paused.snapshot!,clock=paused.timing,sgf=PhysicalAI.sgf(original)
  observe(paused)
  check(!paused.manualPlacementAvailable && paused.beginManualPlacement(orientation:0)==nil,"Disabled guidance is not explicit physical-OFF authority")
  prepare(paused)
  check(paused.manualPlacementAvailable && paused.snapshot!.pendingPlacement,"Clear manual-dark evidence offers action without accepting target")
  let token=offer(paused)
  check(paused.confirmManualPlacement(token,orientation:0),"Explicit paused White confirmation succeeds")
  check(paused.phase == .paused && paused.timing==clock,"Paused acceptance preserves exact clocks and anchor")
  check(paused.snapshot!.moves.map(\.point)==original.moves.map(\.point) && PhysicalAI.sgf(paused.snapshot!)==sgf,"Human assertion cannot append history or change SGF")
  check(paused.snapshot!.moves.last!.decisionReceivedAtUnix==999 && !paused.snapshot!.pendingPlacement,"Original decision time retained; pending flag cleared")
  check(paused.snapshot!.manualPlacementReceipts?.count==1 && paused.snapshot!.verifiedPosition?.manualOrigins?.count==1,"Durable receipt and baseline retain human provenance")
  check(!paused.confirmManualPlacement(token,orientation:0),"Duplicate confirmation is one-shot")
  await Task.yield()
  check(engineCalls[dir(paused).path,default:0]==0,"Manual acceptance itself issues no AI request")
  let reload=load(dir(paused));check(reload.snapshot!.manualPlacementReceipts==paused.snapshot!.manualPlacementReceipts && reload.timing==clock,"Reload preserves receipt and paused clock")
  // Existing physical-OFF confirmation belongs to the runtime, not a saved permission.
  check(!reload.hasManualPhysicalOff,"Reload cannot inherit runtime physical-OFF authority")
  check(reload.canConfirmLaserPhysicallyOff,"Saved human receipt leaves an explicit OFF reassertion path after reload")
  prepare(reload);check(reload.hasManualPhysicalOff,"New explicit assertion acquires runtime OFF authority after reload")
  reload.resume();for _ in 0..<4 {observe(reload)}
  var reloadedBlack=reload.cells;reloadedBlack[2]="black"
  for _ in 0..<3 {observe(reload,values:reloadedBlack)}
  check(reload.snapshot!.moves.count==3 && reload.snapshot!.moves.last!.point==2 && reload.snapshot!.verifiedPosition?.manualOrigins?.count==1,
        "Reloaded human baseline permits fresh ordinary next Black with a new explicit OFF assertion")
  reload.pause()
  paused.resume();check(paused.phase == .checking,"Paused manual placement resumes through ordinary checking")
  for _ in 0..<4 {observe(paused,unknown:[40,20,21])}
  check(paused.phase == .human && paused.snapshot!.moves.count==2,"UNKNOWN at manually confirmed stone and unchanged cells does not restall")
  var next=paused.cells;next[0]="black"
  for _ in 0..<3 {observe(paused,values:next,unknown:[40,20,21])}
  check(paused.snapshot!.moves.count==3 && paused.snapshot!.moves.last!.point==0,"Ordinary fresh stable legal Black move accepted after manual baseline")
  check(paused.snapshot!.verifiedPosition?.manualOrigins?.count==1 && paused.snapshot!.manualPlacementReceipts?.count==1,"Camera transition does not relabel baseline as camera-only provenance")
  for _ in 0..<3 {observe(paused,unknown:[40,20,21])}
  for _ in 0..<10 where engineCalls[dir(paused).path,default:0]==0 {await Task.yield()}
  check(paused.phase == .thinking && engineCalls[dir(paused).path,default:0]==1,"Accepted Black and stable board issue exactly one next AI request")
  for _ in 0..<3 {observe(paused,unknown:[40,20,21])};await Task.yield()
  check(paused.snapshot!.moves.count==3 && engineCalls[dir(paused).path,default:0]==1,"Repeated board frames do not duplicate Black or next AI request")
  paused.pause()
  let continued=load(dir(paused));check(continued.snapshot!.verifiedPosition?.manualOrigins?.count==1,"Mixed baseline survives next-Black reload")

  let active=try fixture("active");prepare(active);active.resume()
  for _ in 0..<3 {observe(active)}
  let activeClock=active.timing,activeToken=offer(active)
  check(active.confirmManualPlacement(activeToken,orientation:0) && active.phase == .human,"Active placement advances to normal human turn")
  check(active.timing==activeClock && active.timing.blackToPlay,"Placement confirmation does not switch/charge clock a second time")
  await Task.yield()
  check(engineCalls[dir(active).path,default:0]==0,"Active placement completion does not request another AI move")
  active.pause()

  // Scope B human assertion resolves UNKNOWN/assignment uncertainty; it does
  // not override independent objects or positive contradictory occupancy.
  let ambiguousOld=try fixture("unchanged-ambiguous",moves:[10,20,70,40]);prepare(ambiguousOld)
  let retainedShape=StoneFootprint(row:2,col:2,center:.init(x:2.35,y:2),radiusCol:0.43,radiusRow:0.43,quality:0.90)
  let oldReading=observe(ambiguousOld,footprints:[retainedShape])
  let retainedEvidence=PhysicalBoardTransitionEvidence.reconcile(observation:oldReading,expected:ambiguousOld.cells,
    accepted:ambiguousOld.cells,pendingPoint:40,expectedPlacementColor:.white)
  check(retainedEvidence.ambiguousPoints.contains(20) && retainedEvidence.retainedPoints.contains(20) && retainedEvidence.challengePoints.isEmpty,
        "Regression fixture exercises ordinary retained unchanged ambiguity")
  check(ambiguousOld.manualPlacementAvailable,"Explicit unchanged-rest assertion permits retained ambiguous old White")
  let unclearNeighbor=try fixture("unclear-neighbor");prepare(unclearNeighbor)
  let neighborReading=observe(unclearNeighbor,unknown:[31])
  let neighborEvidence=PhysicalBoardTransitionEvidence.reconcile(observation:neighborReading,expected:unclearNeighbor.cells,
    accepted:unclearNeighbor.cells,pendingPoint:40,expectedPlacementColor:.white)
  check(neighborEvidence.ambiguousPoints.contains(40) && neighborEvidence.changedPoints.isEmpty && neighborEvidence.challengePoints.isEmpty,
        "Regression fixture exercises target matching White with UNKNOWN unchanged neighbor")
  check(unclearNeighbor.manualPlacementAvailable,"Better target color evidence cannot hide the human assertion because a neighbor is UNKNOWN")
  for kind in ["displaced-target","spanning-target","extra-object","covered-empty","halfway-object","empty-target","wrong-target","extra-white"] {
   let ai=try fixture("independent-"+kind);prepare(ai)
   var values=ai.cells,unknown:Set<Int>=[40],shapes=[StoneFootprint](),covered=Set<Int>()
   switch kind {
   case "displaced-target":unknown=[];shapes=[.init(row:4,col:4,center:.init(x:4.49,y:4),radiusCol:0.43,radiusRow:0.43,quality:0.99)]
   case "spanning-target":unknown=[];shapes=[.init(row:4,col:4,center:.init(x:4.55,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.99)]
   case "extra-object":unknown.insert(31);shapes=[.init(row:3,col:4,center:.init(x:4,y:3),radiusCol:0.43,radiusRow:0.43,quality:0.99)]
   case "covered-empty":unknown.insert(31);covered=[31]
   case "halfway-object":unknown.insert(30);shapes=[.init(row:3,col:3,center:.init(x:3.5,y:3),radiusCol:0.43,radiusRow:0.43,quality:0.99)]
   case "empty-target":unknown=[];values[40]="empty"
   case "wrong-target":unknown=[];values[40]="black"
   case "extra-white":values[70]="white"
   default:break
   }
   let raw=observe(ai,values:values,unknown:unknown,footprints:shapes,covered:covered)
   let evidence=PhysicalBoardTransitionEvidence.reconcile(observation:raw,expected:ai.cells,accepted:ai.cells,pendingPoint:40,expectedPlacementColor:.white)
   check(!evidence.changedPoints.isEmpty || !evidence.challengePoints.isEmpty,"Production reconciliation independently challenges \(kind)")
   check(!ai.manualPlacementAvailable && ai.beginManualPlacement(orientation:0)==nil,"Human assertion cannot override \(kind)")
   let blocked=evidence.changedPoints.union(evidence.challengePoints).union([40])
   observe(ai,unknown:blocked)
   check(!ai.manualPlacementAvailable,"\(kind) cannot fade into UNKNOWN and erase challenge")
   observe(ai,unknown:[])
   check(ai.manualPlacementAvailable,"Fresh positive restoration clears \(kind) challenge")
  }

  // Dialog and authority races. A rejected action leaves saved history/pending intact.
  for race in ["cancel","orientation","context","epoch","enabled","reconfirm","stale","hand","unknown-hand","alignment","callback","correction","settings","resume","natural"] {
   let ai=try fixture(race);prepare(ai)
   if race=="natural" {ai.resume();for _ in 0..<3 {observe(ai)}}
   let t=offer(ai)
   switch race {
   case "cancel":ai.cancelManualPlacement()
   case "orientation":break
   case "context":observe(ai,context:"other-grid")
   case "epoch":ai.laser.invalidateCamera();observe(ai)
   case "enabled":ai.laser.setEnabled(true)
   case "reconfirm":ai.confirmLaserPhysicallyOff();observe(ai);observe(ai)
   case "stale":now+=2;wall+=2
   case "hand":observe(ai,hand:true)
   case "unknown-hand":observe(ai,hand:nil)
   case "alignment":observe(ai,valid:false)
   case "callback":observe(ai,source:"callback")
   case "correction":observe(ai,manual:[10])
   case "settings":ai.setFastTestMode(true)
   case "resume":ai.resume()
   case "natural":for _ in 0..<3 {observe(ai,unknown:[])}
   default:break
   }
   check(!ai.confirmManualPlacement(t,orientation:race=="orientation" ? 1:0),"Token rejects \(race) race")
   check(ai.snapshot!.moves.count==2 && ai.snapshot!.manualPlacementReceipts==nil,"Rejected \(race) does not fabricate receipt/history")
   if race != "natural" {check(ai.snapshot!.pendingPlacement,"Rejected \(race) retains pending move")}
   ai.pause()
  }
  let replaced=try fixture("replaced-game");prepare(replaced);let oldGameOffer=offer(replaced),oldID=replaced.snapshot!.id
  replaced.finish();check(replaced.start(),"New isolated game fixture starts after explicit finish")
  check(replaced.snapshot!.id != oldID && !replaced.confirmManualPlacement(oldGameOffer,orientation:0) && replaced.snapshot!.moves.isEmpty,
        "Old game dialog cannot mutate replacement game")
  replaced.pause()
  let contradictory=try fixture("contradiction");prepare(contradictory)
  var wrong=contradictory.cells;wrong[70]="white"
  observe(contradictory,values:wrong)
  check(!contradictory.manualPlacementAvailable,"Definite non-target contradiction blocks assertion")
  observe(contradictory,unknown:[40,70])
  check(!contradictory.manualPlacementAvailable,"Contradiction cannot disappear into next UNKNOWN")
  observe(contradictory)
  check(contradictory.manualPlacementAvailable,"Fresh positive restoration clears contradiction")
  wrong=contradictory.cells;wrong[40]="black";observe(contradictory,values:wrong,unknown:[])
  check(!contradictory.manualPlacementAvailable,"Wrong-color target cannot be manually accepted")
  let uncertain=try fixture("many-uncertain");prepare(uncertain)
  observe(uncertain,unknown:Set([40]+Array(45...70)))
  check(uncertain.manualPlacementAvailable,"Scope B explicitly allows unchanged-rest uncertainty after new context")
  let t=offer(uncertain);observe(uncertain,unknown:Set([40]+Array(45...70)))
  check(uncertain.confirmManualPlacement(t,orientation:0),"New same-context frame need not force another dialog")
  uncertain.resume();for _ in 0..<4 {observe(uncertain,unknown:Set([40]+Array(45...70)))}
  check(uncertain.phase == .human,"Broad human baseline permits unchanged-rest continuation")
  observe(uncertain,unknown:Set([40]+Array(45...70)),context:"another-grid")
  for _ in 0..<3 {observe(uncertain,unknown:Set([40]+Array(45...70)),context:"another-grid")}
  uncertain.pause()
  check(uncertain.snapshot!.verifiedPosition==nil && uncertain.snapshot!.manualPlacementReceipts?.count==1,"New camera context revokes active baseline, preserves audit receipt")

  for (name,moves,humanBlack,pending) in [("ai-black",[40] as [Int?],false,true),("pass",[10,nil],true,true),("not-pending",[10,40],true,false),("capture",[0,1,80,9],true,true)] {
   let ai=try fixture(name,moves:moves,humanBlack:humanBlack,pending:pending)
   check(!ai.canManuallyConfirmPendingWhite,"Narrow scope excludes \(name)")
  }
  // A newer safety frame must not dismiss the open dialog before its board
  // result completes. Stable scope and momentary click eligibility differ.
  let interleaved=try fixture("interleaved");prepare(interleaved);let it=offer(interleaved)
  for _ in 0..<4 {
   frame(interleaved);interleaved.centeringEnabled=false
   check(interleaved.manualPlacementOffer==it,"Pending analysis frame preserves stable dialog scope")
   observe(interleaved)
  }
  check(interleaved.confirmManualPlacement(it,orientation:0),"Dialog survives multiple interleaved safety/board completions")
  let reordered=try fixture("reordered");prepare(reordered);let rt=offer(reordered),l=reordered.laser
  let old=rt.openingCapturedAt-0.01
  l.noteFrame(.init(streamEpoch:l.frames.streamEpoch,frameID:rt.openingFrameID-1,capturedAtUptime:old,arrivedAtUptime:now,capturedAtUnix:wall-0.01,timestampSource:"cameraPresentation",presentationSeconds:old))
  l.observeCamera(hand:false,valid:true,capturedAt:old,now:now,context:"new-grid")
  var older=BoardObservation(readings:reordered.cells.enumerated().map {p,v in
   .init(row:p/9,col:p%9,occupancy:p==40 ? .uncertain:Occupancy(rawValue:v)!,confidence:p==40 ? 0.5:1,delta:0)
  },size:9);older.capturedAt=old;older.handObstructed=false;reordered.consume(older,now:now)
  check(!reordered.confirmManualPlacement(rt,orientation:0),"Older reordered frame cannot authorize a newer dialog")
  let session=try fixture("session-rebase");prepare(session)
  let nextSession=PhysicalLaserGuidance.PlaySession(source:"ai",session:UUID(),size:9)
  session.laser.setPlaySession(nextSession);frame(session);frame(session)
  check(!session.laser.hasManualPhysicalOff(session:nextSession) && session.laser.manualPlacementAuthority(session:nextSession)==nil,
        "Camera-only session rebase cannot transfer original user assertion to another game")

  // Production paused-mode routing, private state, no direct ai.consume call.
  let routed=try fixture("model-routing")
  let model=IsolatedExperimentModel.make(automaticGridDetection:false,restoreViewSettings:false,ai:routed)
  model.playMode = .ai;model.soundMode = .off;model.recoverySpeechEnabled=false;model.recorder.clock.audible=false
  model.diagnosticSettings.enabled=false;model.refreshOccupiedReference=false
  frame(routed);routed.confirmLaserPhysicallyOff()
  for _ in 0..<3 {observe(routed,model:model)}
  check(routed.phase == .paused && routed.manualPlacementAvailable,"ExperimentModel routes paused observation to review without advancing game")
  let mt=offer(routed);routed.interruptObservation(reason:"camera_hand_obstruction")
  check(!routed.manualPlacementAvailable && routed.manualPlacementOffer==mt,"Real callback early-return invalidates availability, preserves stable scope")
  observe(routed,model:model)
  check(routed.confirmManualPlacement(mt,orientation:0),"Fresh routed clear evidence restores eligible explicit assertion")
  routed.resume();for _ in 0..<4 {observe(routed,model:model)}
  var black=routed.cells;black[0]="black"
  for _ in 0..<3 {observe(routed,values:black,model:model)}
  check(routed.snapshot!.moves.count==3,"Actual model routing continues with ordinary next Black")
  routed.pause()

  // Expected labels becoming White do not train an occupied pixel reference.
  // Uniform synthetic pixels intentionally carry no independent White object.
  let canvas=CGContext(data:nil,width:256,height:256,bitsPerComponent:8,bytesPerRow:1024,
    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
  canvas.setFillColor(CGColor(red:0.65,green:0.55,blue:0.4,alpha:1));canvas.fill(CGRect(x:0,y:0,width:256,height:256))
  let pixels=GrayFrame(image:canvas.makeImage()!)!,cal=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
  var reference=OccupiedReference(),before=Array(repeating:Occupancy.empty,count:81)
  before[10] = .black
  check(reference.captureConfirmed(frame:pixels,calibration:cal,position:before,identity:"private-reference",now:0),"Private before-image fixture initialized")
  var after=before;after[40] = .white
  let raw=BoardObservation(readings:after.enumerated().map {p,v in
   .init(row:p/9,col:p%9,occupancy:p==40 ? .uncertain:v,confidence:p==40 ? 0.5:1,delta:0)
  },size:9)
  var promoted=false
  for n in 1...80 {
   let result=reference.observe(raw,independent:raw,frame:pixels,calibration:cal,expected:after,
      identity:"private-reference",now:Double(n)*0.25,valid:true,allowRefresh:true)
   promoted = promoted || reference.report.anchored.contains(40) || reference.report.refreshed.contains(40) || result.signature[40] == .white
  }
  let encoded=try JSONSerialization.jsonObject(with:JSONEncoder().encode(reference)) as! [String:Any]
  check(!promoted && (encoded["whiteAnchors"] as? [String:Any])?["40"]==nil && (encoded["entries"] as? [String:Any])?["40"]==nil,
        "Manual expected White plus UNKNOWN never creates White training patch/anchor")

  // A captured crossing remains a required observation after its removal was
  // saved. Current board pixels locate a pending White with unreadable neighbors,
  // even when this cold restart has no previous image or target outline.
  let captureMoves=[0,2,1,10,80,9]
  let (target,prisoner,neighbor)=(9,0,18)
  let imageWidth=256
  let spacing=0.8/8
  func whiteDomeImage(at points:[Int],bounded:Bool=true)->GrayFrame {
   let centers=points.map {cal.point(col:Double($0%9),row:Double($0/9))}
   let values=(0..<imageWidth*imageWidth).map { p -> UInt8 in
    let x=Double(p%imageWidth)/Double(imageWidth-1),y=Double(p/imageWidth)/Double(imageWidth-1)
    let radiusSquared=centers.map {pow((x-$0.x)/spacing,2)+pow((y-$0.y)/spacing,2)}.min()!
    if !bounded {return UInt8(235-75*min(radiusSquared,0.32*0.32))}
    return radiusSquared<0.45*0.45 ? UInt8(235-125*radiusSquared):140
   }
   return .init(width:imageWidth,height:imageWidth,pixels:values)
  }
  let captureImage=whiteDomeImage(at:[target])
  let rimlessImage=whiteDomeImage(at:[target],bounded:false)
  let establishedWhiteImage=whiteDomeImage(at:[target,10])
  check(KnownPendingWhiteEvidence.hasCenteredWhiteBody(captureImage,cal,at:target),
        "Synthetic White image supports a centered dome and independent rim")
  check(KnownPendingWhiteEvidence.surface(rimlessImage,cal,at:target)?.supportsWhite==true &&
        !KnownPendingWhiteEvidence.hasCenteredWhiteBody(rimlessImage,cal,at:target),
        "Smooth bright surface alone does not establish a White stone")
  for kind in ["complete","prisoner-unknown","prisoner-returned","prisoner-covered","prisoner-manual","target-absent",
               "target-uncertain","target-rimless","unchanged-white-read-empty","known-white-removed","extra-white","no-verified-baseline"] {
   let captureDir=root.appendingPathComponent("automatic-capture-"+kind)
   try FileManager.default.createDirectory(at:captureDir,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=9
   var baseline=Array(repeating:"empty",count:81)
   // One prisoner already appears empty in the saved baseline as well as in
   // the removal ledger. The final position cannot borrow this empty label.
   baseline[1]="black";baseline[2]="white";baseline[10]="white";baseline[80]="black"
   let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,
    moves:captureMoves.map{.init(point:$0,decisionReceivedAtUnix:999)},pendingPlacement:true,pendingCaptureCleanup:true,
    captureIndication:.init(moveNumber:captureMoves.count,acceptedAtUnix:999,removed:[prisoner]),
    verifiedPosition:kind=="no-verified-baseline" ? nil:.init(cells:baseline,cameraContext:"new-grid"))
   try JSONEncoder().encode(saved).write(to:captureDir.appendingPathComponent("current.json"))
   let capture=load(captureDir)
   check(capture.lastCapturePoints==[0,1] && !capture.canManuallyConfirmPendingWhite,
         "Capture requires automatic camera placement and removal")
   frame(capture);capture.confirmLaserPhysicallyOff();capture.resume()
   check(capture.hasManualPhysicalOff && capture.phase == .placing && capture.timing.anchor==nil,
         "Capture resume obtains camera-only authority and keeps the multiple-capture clock paused")
   var values=capture.cells,unknown:Set<Int>=[neighbor],covered=Set<Int>(),manual=Set<Int>()
   switch kind {
   case "prisoner-unknown":unknown.insert(prisoner)
   case "prisoner-returned":values[prisoner]="black"
   case "prisoner-covered":covered.insert(prisoner)
   case "prisoner-manual":manual.insert(prisoner)
   case "target-uncertain","target-rimless":unknown.insert(target)
   case "unchanged-white-read-empty","known-white-removed":values[10]="empty"
   case "extra-white":values[40]="white"
   default:break
   }
   let image=kind=="target-absent" ? pixels:kind=="target-rimless" ? rimlessImage:
             kind=="unchanged-white-read-empty" ? establishedWhiteImage:captureImage
   for _ in 0..<2 {observe(capture,values:values,unknown:unknown,manual:manual,covered:covered,appearance:(image,cal))}
   check(capture.snapshot!.pendingPlacement,"\(kind): two camera witnesses cannot complete capture")
   observe(capture,values:values,unknown:unknown,hand:true,appearance:(image,cal))
   for _ in 0..<2 {observe(capture,values:values,unknown:unknown,manual:manual,covered:covered,appearance:(image,cal))}
   check(capture.snapshot!.pendingPlacement,"\(kind): obstruction resets the camera witness sequence")
   for _ in 0..<4 {observe(capture,values:values,unknown:unknown,manual:manual,covered:covered,appearance:(image,cal))}
   let complete=["complete","target-uncertain","unchanged-white-read-empty"].contains(kind)
   check(capture.phase == (complete ? .human:.placing) && capture.snapshot!.pendingPlacement != complete,
         "\(kind): only a current matching board with a visible White and both empty prisoners completes capture")
   check(capture.snapshot!.moves.map(\.point)==saved.moves.map(\.point) && capture.snapshot!.manualPlacementReceipts==nil,
         "\(kind): automatic verification preserves moves and manual receipts")
   if complete {
    check(capture.snapshot!.captureIndication==nil && capture.snapshot!.pendingCaptureCleanup==false && capture.timing.anchor != nil,
          "Verified capture clears cleanup and starts the next clock once")
   }
   capture.pause()
  }

  // Atomic current.json failure vs derived SGF failure are different boundaries.
  let pre=try fixture("before-save");prepare(pre);let pt=offer(pre),preClock=pre.timing
  let current=dir(pre).appendingPathComponent("current.json")
  try FileManager.default.removeItem(at:current);try FileManager.default.createDirectory(at:current,withIntermediateDirectories:false)
  check(!pre.confirmManualPlacement(pt,orientation:0),"Authoritative save failure reports failure")
  check(pre.snapshot!.pendingPlacement && pre.snapshot!.manualPlacementReceipts==nil && pre.timing==preClock,"Precommit failure rolls back staged baseline, preserves pending/clocks")
  let post=try fixture("after-save");prepare(post);let qt=offer(post),sgfURL=post.savedURL!
  try FileManager.default.createDirectory(at:sgfURL,withIntermediateDirectories:false)
  check(!post.confirmManualPlacement(qt,orientation:0),"Derived export failure follows existing failure policy")
  let durable=load(dir(post))
  check(!durable.snapshot!.pendingPlacement && durable.snapshot!.manualPlacementReceipts?.count==1 && durable.snapshot!.verifiedPosition?.manualOrigins?.count==1,"Postcommit failure retains exactly-once authoritative human receipt")
  check(!post.confirmManualPlacement(qt,orientation:0),"Export failure cannot reuse consumed token")
  print("Manual pending White: \(checks) checks, \(failures) failures; offline synthetic observations and real broker epochs only.")
  if failures>0 {exit(1)}
 }
}
