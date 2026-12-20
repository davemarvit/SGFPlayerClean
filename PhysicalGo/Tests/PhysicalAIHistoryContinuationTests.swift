import Foundation

/// Synthetic pixels + observations exercise production controller/broker policy.
/// Actual saved-image composed tests are recorded separately by the reviewer.
@main struct PhysicalAIHistoryContinuationTests {
 @MainActor static func main() async throws {
  setbuf(stdout,nil)
  var checks=0,failures=0,now=100.0,wall=1000.0,calls=0
  func check(_ yes:Bool,_ why:String) {checks+=1;if !yes {failures+=1;print("FAIL \(why)")}}
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("history-continuation-"+UUID().uuidString)
  defer {try? FileManager.default.removeItem(at:root)}
  let cal=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
  func pixels(white:Set<Int>=[40],black:Set<Int>=[10],texturedWhite:Set<Int>=[])->GrayFrame {
   let side=512
   var bytes=[UInt8](repeating:0,count:side*side)
   for y in 0..<side {for x in 0..<side {
    let c=(Double(x)/Double(side-1)-0.1)/0.1,r=(Double(y)/Double(side-1)-0.1)/0.1
    var value=210.0+3*sin(Double(x)*0.7)
    if abs(c-c.rounded())<0.023 || abs(r-r.rounded())<0.023 {value=65}
    for p in black {if hypot(c-Double(p%9),r-Double(p/9))<0.45 {value=22}}
    for p in white {
     let d=hypot(c-Double(p%9),r-Double(p/9))
     if d<0.46 {
      value=texturedWhite.contains(p) ? 226+28*sin(Double(x)*0.8)*cos(Double(y)*0.7):254-74*d*d/(0.46*0.46)
     }
    }
    bytes[y*side+x]=UInt8(max(0,min(255,value.rounded())))
   }}
   return .init(width:side,height:side,pixels:bytes)
  }
  let original=pixels(),extraWhite=pixels(white:[40,41]),nextBlack=pixels(black:[10,42])
  check(KnownPendingWhiteEvidence.surface(original,cal,at:40)?.supportsWhite==true,"Synthetic target supplies actual optical White evidence")
  check(KnownPendingWhiteEvidence.supportsExposedBoard(original,cal,at:41),"Synthetic glare crossing has printed board evidence")
  check(!HistoryAppearancePatch.sample(original,cal,41)!.matches(HistoryAppearancePatch.sample(extraWhite,cal,41)!),"New disk changes fixed empty appearance")
  func fixture(_ name:String,restoring:Bool=false,engineResponse:String?=nil,verifiedPendingBaseline:Bool=false,
               ordinaryBlack:Bool=false,generate:PhysicalAI.Generate?=nil)->PhysicalAI {
   let dir=root.appendingPathComponent(name);try! FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=9
   var saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:[.init(point:10),.init(point:40,decisionReceivedAtUnix:999)],pendingPlacement:!ordinaryBlack,
      timing:PhysicalAITiming(blackSeconds:2602.56209045765,whiteSeconds:95.67349762585945))
   if verifiedPendingBaseline || ordinaryBlack {
    var prior=Array(repeating:"empty",count:81);prior[10]="black"
    if ordinaryBlack {prior[40]="white"}
    let reason=ordinaryBlack ? "pending_target_visually_confirmed_unchanged_cells_from_game_history":"camera_verified_transition"
    saved.verifiedPosition = .init(cells:prior,cameraContext:"grid",historyReason:reason)
   }
   if !restoring {try! JSONEncoder().encode(saved).write(to:dir.appendingPathComponent("current.json"))}
   let laser=PhysicalLaserGuidance(directory:dir.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   return PhysicalAI(directory:dir,generate:generate ?? {_,_ in calls+=1;if let engineResponse {return engineResponse};try await Task.sleep(nanoseconds:60_000_000_000);return "pass"},laser:laser,uptime:{now},wallTime:{wall})
  }
  @discardableResult func feed(_ ai:PhysicalAI,image:GrayFrame?=nil,target:Occupancy = .white,glare:Occupancy = .white,
       black:Bool=false,unknown:Set<Int>=[],shape:Bool=true,shapeQuality:Double=0.99,shapeOffset:Double=0,secondBlack:Bool=false,context:String="grid",hand:Bool?=false,
       metadataMode:String="current",overrides:[Int:Occupancy]=[:],advance:Bool=true,malformed:Bool=false,
       grid:BoardCalibration?=nil,valid:Bool=true,lighting:Bool=false,covered:Set<Int>=[],
       manual:Set<Int>=[],aliases:[Int:Int]=[:],extraFootprints:[StoneFootprint]=[],
       confidenceOverrides:[Int:Double]=[:])->BoardObservation {
   if advance {now+=0.25;wall+=0.25}
   let l=ai.laser
   let f=l.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:"cameraPresentation",presentationSeconds:now),now:now,wall:wall)
   l.noteFrame(f);l.observeCamera(hand:hand,valid:valid,capturedAt:now,now:now,context:context)
   var values=ai.cells;values[40]=target.rawValue;values[41]=glare.rawValue;if black {values[42]="black"};if secondBlack {values[43]="black"}
   var o=BoardObservation(readings:values.enumerated().map {p,v in
    .init(row:p/9,col:p%9,occupancy:overrides[p] ?? (unknown.contains(p) ? .uncertain:Occupancy(rawValue:v)!),confidence:confidenceOverrides[p] ?? (unknown.contains(p) ? 0.5:1),delta:0)
   },size:9,capturedAt:now,handObstructed:hand)
   if malformed {o.readings[1]=o.readings[0]}
   if black && shape {o.footprints=[.init(row:4,col:6,center:.init(x:6+shapeOffset,y:4),radiusCol:0.43,radiusRow:0.43,quality:shapeQuality)]}
   o.coveredGridPoints=covered
   o.manualPoints=manual
   o.trackedAssignments=aliases
   o.footprints+=extraFootprints
   o.lightingBlocked=lighting
   var metadata=f
   if metadataMode=="foreign" {metadata = .init(streamEpoch:UUID(),frameID:f.frameID,capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,timestampSource:"cameraPresentation",presentationSeconds:now)}
   if metadataMode=="old" {metadata = .init(streamEpoch:f.streamEpoch,frameID:f.frameID-1,capturedAtUptime:now-0.25,arrivedAtUptime:now,capturedAtUnix:wall-0.25,timestampSource:"cameraPresentation",presentationSeconds:now-0.25)}
   let appearance=image.map {PhysicalAI.AppearanceFrame(frame:$0,calibration:grid ?? cal,metadata:metadata)}
   ai.consume(o,now:now,appearance:appearance);return o
  }
  func prepare(_ ai:PhysicalAI) {
   feed(ai,target:.uncertain,glare:.empty);ai.confirmLaserPhysicallyOff()
   feed(ai,target:.uncertain,glare:.empty);feed(ai,target:.uncertain,glare:.empty)
  }
  // Identical frame pixels may be reviewed with different manual/active challenge sets.
  // A marked disk has no full smooth dome, but becomes a strong body when disputed.
  let cacheAI=fixture("cache")
  var markedPixels=extraWhite.pixels
  for y in 252...258 {for x in 286...327 {markedPixels[y*512+x]=65}}
  let marked=GrayFrame(width:512,height:512,pixels:markedPixels)
  check(KnownPendingWhiteEvidence.surface(marked,cal,at:41)?.supportsWhite != true &&
        KnownPendingWhiteEvidence.hasMarkedWhiteBody(marked,cal,at:41),"Marked-disk cache fixture needs scoped body evidence")
  check(!KnownPendingWhiteEvidence.supportsRestoredCrossing(previous:marked,previousGrid:cal,current:marked,currentGrid:cal,at:41),
        "A line on a centered marked White disk cannot serve as an exposed crossing")
  let cacheObservation=BoardObservation(readings:cacheAI.cells.enumerated().map {p,v in
      .init(row:p/9,col:p%9,occupancy:p==41 ? .uncertain:Occupancy(rawValue:v)!,confidence:1,delta:0)},size:9)
  let cacheMetadata=cacheAI.laser.frames.frame(capturedAt:now,timestamp:nil,now:now,wall:wall)
  let cacheImage=PhysicalAI.AppearanceFrame(frame:marked,calibration:cal,metadata:cacheMetadata)
  let undisputed=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[])
  let disputed=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[41])
  let undisputedAgain=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[])
  check(!undisputed.occupied.contains(41) && disputed.occupied.contains(41) && !undisputedAgain.occupied.contains(41),
        "Same-frame manual and active challenge sets cannot reuse an inapplicable optical result")
  // Use a real Pause and the production idle worker. A verified anchor
  // may accelerate the prior half only. The current board is still unknown.
  for extra in [false,true] {
   let ai=fixture(extra ? "prepared-conflict":"prepared-reply")
   prepare(ai);ai.resume()
   for _ in 0..<5 {feed(ai,image:original,unknown:[30,31,39])}
   check(ai.phase == .human,"Prepared comparison requires an initial verified position")
   ai.pause()
   for _ in 0..<300 where ai.preparingResume {try await Task.sleep(nanoseconds:10_000_000)}
   check(ai.phase == .paused && ai.hasPreparedHistory,"Idle preparation attached the historical patches")
   ai.resume()
   check(ai.phase == .checking && ai.snapshot!.moves.count==2,"Warm Resume still requires a fresh board")
   let view=extra ? pixels(black:[10,42,43]):nextBlack
   for _ in 0..<7 {feed(ai,image:view,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:0.89,secondBlack:extra)}
   check(ai.snapshot!.moves.count==(extra ? 2:3),"Prepared history changed the single and competing placement rules")
   ai.shutdown()
  }
  let natural=fixture("natural");prepare(natural);natural.resume()
  for _ in 0..<5 {feed(natural,image:original,unknown:[30,31,39])}
  check(natural.phase == .human && !natural.snapshot!.pendingPlacement && natural.snapshot!.moves.count==2,"Known target verifies naturally through weak off-target White and UNKNOWN old cells")
  check(natural.snapshot!.manualPlacementReceipts==nil && natural.snapshot!.verifiedPosition?.historyReason=="pending_target_visually_confirmed_unchanged_cells_from_game_history","Natural acceptance has honest distinct provenance, no fabricated human receipt")
  let previousCalls=calls
  for _ in 0..<3 {feed(natural,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:0.89)}
  check(natural.snapshot!.moves.count==3 && natural.snapshot!.moves.last!.point==42,"Fresh Black beside unchanged glare is accepted")
  for _ in 0..<3 {feed(natural,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:0.89)}
  for _ in 0..<10 where calls==previousCalls {await Task.yield()}
  check(calls==previousCalls+1 && natural.phase == .thinking,"Following board check starts exactly one AI request")
  for _ in 0..<3 {feed(natural,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:0.89)};await Task.yield()
  check(calls==previousCalls+1 && natural.snapshot!.moves.count==3,"Repeated glare and board cannot duplicate Black or engine request")
  natural.pause()

  // A later engine-known White can be optically confirmed despite UNKNOWN
  // color only after its previously accepted empty crossing actually changes.
  let nextWhite=pixels(white:[40,60],black:[10,42])
  for mode in ["changed-target","requalified-target","still-empty","wrong-coordinate","raw-black","raw-empty","extra-object","no-anchor","malformed","foreign-frame"] {
   let ai=fixture("optical-target-"+mode,engineResponse:"G3");prepare(ai);ai.resume()
   for _ in 0..<5 {feed(ai,image:original)}
   for _ in 0..<6 {feed(ai,image:nextBlack,black:true,shapeQuality:0.89)}
   for _ in 0..<100 where ai.snapshot!.moves.count<4 {await Task.yield()}
   check(ai.snapshot!.moves.count==4 && ai.snapshot!.moves.last!.point==60 && ai.snapshot!.pendingPlacement,
         "Optical target fixture has an actual next engine decision and accepted empty prior")
   if mode=="no-anchor" {ai.laser.invalidateCamera()}
   if mode=="requalified-target" {ai.interruptObservation(reason:"camera_alignment_rejected")}
   let pixelsNow=mode=="still-empty" ? nextBlack:mode=="wrong-coordinate" ? pixels(white:[40,61],black:[10,42]):
       mode=="extra-object" ? pixels(white:[40,60,61],black:[10,42]):nextWhite
   let overrides:[Int:Occupancy]=mode=="raw-black" ? [60:.black]:mode=="raw-empty" ? [60:.empty]:[:]
   if mode=="changed-target" || mode=="requalified-target" {
    for _ in 0..<2 {feed(ai,image:pixelsNow,black:true,unknown:[60])}
    check(ai.snapshot!.pendingPlacement,"Two optical target frames cannot finish placement")
    for _ in 0..<4 {feed(ai,image:pixelsNow,black:true,unknown:[60],advance:false)}
    check(ai.snapshot!.pendingPlacement,"Duplicate capture times cannot manufacture a third witness")
   }
   let samples = mode=="requalified-target" ? 9:5
   for _ in 0..<samples {feed(ai,image:pixelsNow,black:true,unknown:[60,61],metadataMode:mode=="foreign-frame" ? "foreign":"current",
       overrides:overrides,malformed:mode=="malformed")}
   check((!ai.snapshot!.pendingPlacement)==(["changed-target","requalified-target"].contains(mode)),"Changed-empty optical target policy: \(mode)")
   check(ai.snapshot!.moves.count==4 && ai.snapshot!.manualPlacementReceipts==nil,"Optical target proof never invents a move or user assertion")
   ai.pause()
  }

  for mode in ["wrong-center","second-change","missing-anchor","nonfinite-outline"] {
   let ai=fixture("black-"+mode);prepare(ai);ai.resume()
   for _ in 0..<5 {feed(ai,image:original,unknown:[30,31,39])}
   check(ai.phase == .human,"Negative Black fixture has qualified history anchor")
   if mode=="missing-anchor" {ai.laser.invalidateCamera()}
   for _ in 0..<5 {feed(ai,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:mode=="nonfinite-outline" ? .infinity:0.89,
       shapeOffset:mode=="wrong-center" ? 0.4:0,secondBlack:mode=="second-change")}
   check(ai.snapshot!.moves.count==2,"Anchored Black alternative rejects \(mode)")
   ai.pause()
  }
  let earlyReplyExtra=pixels(white:[40,50],black:[10,42]),earlyReplyDouble=pixels(black:[10,42,43])
  for mode in ["cold-pair","wrong-target-color","missing-target","late-target","no-black-body",
               "double-reply","extra-white","moved-black","aliased-black","aliased-white","alias-then-clear","different-camera"] {
   let ai=fixture("early-reply-"+mode,verifiedPendingBaseline:true)
   prepare(ai);ai.resume()
   let current=mode=="no-black-body" ? original:mode=="extra-white" ? earlyReplyExtra:mode=="double-reply" ? earlyReplyDouble:nextBlack
   func pairedFrame(target:Occupancy = .white,advance:Bool=true,aliasTarget:Bool=false) {
    feed(ai,image:current,target:target,glare:.uncertain,black:true,
        unknown:mode=="double-reply" ? [41,50,51]:[41,43,50,51],shapeQuality:0.82,
        shapeOffset:mode=="moved-black" ? 0.26:0,secondBlack:mode=="double-reply",
        context:mode=="different-camera" ? "other-grid":"grid",
        overrides:mode=="double-reply" ? [43:.black]:mode=="extra-white" ? [50:.white]:[:],
        advance:advance,aliases:mode=="aliased-black" ? [42:43]:mode=="aliased-white" || aliasTarget ? [40:39]:[:])
   }
   if mode=="late-target" {for _ in 0..<6 {pairedFrame(target:.empty)}}
   if mode=="alias-then-clear" {for _ in 0..<6 {pairedFrame(aliasTarget:true)}}
   let target:Occupancy=mode=="wrong-target-color" ? .black:mode=="missing-target" ? .empty:.white
   for _ in 0..<2 {pairedFrame(target:target)}
   for _ in 0..<3 {pairedFrame(target:target,advance:false)}
   check(ai.snapshot!.pendingPlacement && ai.snapshot!.moves.count==2,"Early reply needs fresh pair over the whole window: \(mode)")
   for _ in 0..<6 {pairedFrame(target:target)}
   if ["cold-pair","late-target","alias-then-clear"].contains(mode) {
    check(ai.snapshot!.moves.count==3 && ai.snapshot!.moves.last?.point==42 && !ai.snapshot!.pendingPlacement,
          "Cold camera baseline admits one centered Black with current White target: \(mode)")
   } else {
    check(ai.snapshot!.pendingPlacement && ai.snapshot!.moves.count==2,"Invalid early pair leaves White pending: \(mode)")
   }
   check(ai.snapshot!.moves.prefix(2).map(\.point)==[10,40] && ai.snapshot!.moves[1].decisionReceivedAtUnix==999 &&
         ai.snapshot!.manualPlacementReceipts==nil,"Early reply preserves the existing decision and creates no manual receipt: \(mode)")
   ai.pause()
  }
  // A verified board can resume without an earlier visual anchor, or
  // enter the active human turn from readings without binding earlier pixels.
  let coldRemoval=pixels(white:[],black:[10,42])
  for mode in ["resume","active","absent","wrong-color","halfway","double","known-stone-removed","different-camera"] {
   let ai=fixture("ordinary-cold-black-"+mode,ordinaryBlack:true)
   prepare(ai)
   check(ai.hasManualPhysicalOff,"Verified saved game established physical OFF authority: "+mode)
   ai.resume()
   if mode=="active" {
    for _ in 0..<5 {feed(ai,glare:.empty)}
    check(ai.phase == .human,"Verified prior reached active human turn without binding an image")
   } else {
    check(ai.phase == .checking,"Cold ordinary fixture begins in saved-game checking")
   }
   let image=mode=="absent" ? original:mode=="wrong-color" ? pixels(white:[40,42]):
      mode=="double" ? earlyReplyDouble:mode=="known-stone-removed" ? coldRemoval:nextBlack
   func replyFrame(advance:Bool=true) {
    feed(ai,image:image,target:mode=="known-stone-removed" ? .empty:.white,glare:.uncertain,
      black:true,unknown:[41,50,51],shapeQuality:0.86,shapeOffset:mode=="halfway" ? 0.50:0,
      secondBlack:mode=="double",context:mode=="different-camera" ? "other-grid":"grid",
      overrides:mode=="wrong-color" ? [42:.white]:[:],advance:advance)
   }
   for _ in 0..<2 {replyFrame()}
   for _ in 0..<3 {replyFrame(advance:false)}
   check(ai.snapshot!.moves.count==2,"Ordinary cold Black needs independent observations: "+mode)
   for _ in 0..<6 {replyFrame()}
   let succeeds=["resume","active"].contains(mode)
   check(ai.snapshot!.moves.count==(succeeds ? 3:2) && ai.snapshot!.moves.last?.point==(succeeds ? 42:40),
         "Only one centered Black reply on the verified board is admitted: "+mode+" phase="+ai.phase.rawValue+" status="+ai.status+" moves="+String(ai.snapshot!.moves.count))
   ai.pause()
  }
  // A transport epoch does not erase immutable visual history; it does erase
  // permission to use it until fresh distributed same-pose comparisons finish.
  let shifted=BoardCalibration(size:9,corners:cal.corners.map{.init(x:$0.x+0.035,y:$0.y)})!
  let darkened=GrayFrame(width:original.width,height:original.height,pixels:original.pixels.map{UInt8(max(0,Int($0)-25))})
  for mode in ["recover","paused-recover","alignment-recover","context","grid","lighting","hand","metadata","gaps","unknown-hand","background","extra-white","known-stone-removed","known-stone-unknown-removed"] {
   let ai=fixture("epoch-"+mode);prepare(ai);ai.resume()
   for _ in 0..<5 {feed(ai,image:original,unknown:[30,31,39])}
   check(ai.phase == .human,"Epoch fixture has independently verified appearance")
   let before=ai.snapshot!.moves.count
   if mode=="alignment-recover" {ai.interruptObservation(reason:"camera_alignment_rejected")}
   else {ai.laser.invalidateCamera()}
   if mode=="paused-recover" {ai.pause();ai.resume()}
   for _ in 0..<2 {feed(ai,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51])}
   check(ai.snapshot!.moves.count==before,"Two fresh samples cannot restore history and accept a move")
   if !["recover","paused-recover","alignment-recover"].contains(mode) {ai.interruptObservation(reason:"camera_alignment_rejected")}
   for _ in 0..<8 {
    if mode=="gaps" {now+=0.75;wall+=0.75}
    feed(ai,image:mode=="background" ? darkened:mode=="known-stone-unknown-removed" ? pixels(white:[],black:[10,42]):mode=="extra-white" ? pixels(white:[40,41],black:[10,42]):nextBlack,
         target:mode=="known-stone-unknown-removed" ? .uncertain:mode=="known-stone-removed" ? .empty:.white,black:true,unknown:[30,31,32,33,39,50,51],
         context:mode=="context" ? "new-grid":"grid",hand:mode=="unknown-hand" ? nil:mode=="hand" ? true:false,
         metadataMode:mode=="metadata" ? "foreign":"current",grid:mode=="grid" ? shifted:nil,
         lighting:mode=="lighting")
   }
   check(ai.snapshot!.moves.count==before+(["recover","paused-recover","alignment-recover"].contains(mode) ? 1:0),
         "Fresh same-context recovery respects \(mode) boundary")
   ai.pause()
  }

  let restartSource=fixture("reload");prepare(restartSource);restartSource.resume()
  for _ in 0..<5 {feed(restartSource,image:original,unknown:[30,31,39])};restartSource.pause()
  let restarted=fixture("reload",restoring:true)
  check(restarted.snapshot!.pendingPlacement==false && restarted.canConfirmLaserPhysicallyOff && !restarted.hasManualPhysicalOff,
        "Reloaded natural history permits a new explicit OFF assertion without restoring authority")
  prepare(restarted);restarted.resume()
  for _ in 0..<5 {feed(restarted,image:original,unknown:[30,31,39])}
  check(restarted.phase == .human && restarted.snapshot!.manualPlacementReceipts==nil,
        "Same-context saved history plus current exposed-board evidence re-earns transient anchor")
  for _ in 0..<3 {feed(restarted,image:nextBlack,black:true,unknown:[30,31,32,33,39,50,51],shapeQuality:0.89)}
  check(restarted.snapshot!.moves.count==3 && restarted.snapshot!.moves.last!.point==42,"Re-earned anchor permits fresh Black after reload")
  restarted.pause()

  let whiteRemoved=pixels(white:[],black:[10,42])
  let wrongReply=pixels(white:[40,42])
  let twoReplies=pixels(black:[10,42,43])
  let displacedWhite=StoneFootprint(row:4,col:4,center:.init(x:4.4,y:4),radiusCol:0.43,radiusRow:0.43,quality:0.96)
  check(KnownPendingWhiteEvidence.hasCenteredWhiteBody(nextBlack,cal,at:40) &&
        !KnownPendingWhiteEvidence.hasCenteredWhiteBody(whiteRemoved,cal,at:40),"Established White fixture has independent dome and rim evidence")
  for mode in ["human","checking","missing-white","wrong-old-color","covered","alias","shape","manual","different-camera","wrong-reply","extra-reply"] {
   let name="established-white-"+mode
   let source=fixture(name);prepare(source);source.resume()
   for _ in 0..<5 {feed(source,image:original,glare:.empty)}
   source.pause()
   let ai=fixture(name,restoring:true);prepare(ai);ai.resume()
   if mode != "checking" {
    // First accept the fresh classifications without an image to exercise
    // live human play with verified labels and no retained pixel anchor.
    for _ in 0..<5 {feed(ai,glare:.empty)}
    check(ai.phase == .human,"\(mode): live fallback fixture starts from verified history")
   }
   // A current false empty label followed by UNKNOWN must not erase the
   // challenge. The next move still needs the actual White body in each frame.
   feed(ai,target:.empty,glare:.empty)
   feed(ai,target:.uncertain,glare:.empty)
   let image=mode=="missing-white" ? whiteRemoved:mode=="wrong-reply" ? wrongReply:mode=="extra-reply" ? twoReplies:nextBlack
   let context=mode=="different-camera" ? "different-grid":"grid"
   for _ in 0..<2 {
    feed(ai,image:image,target:.empty,glare:.empty,black:true,context:context)
   }
   check(ai.snapshot!.moves.count==2,"\(mode): two frames do not complete the next move")
   // Reset the pending cohort before switching to the control board.
   feed(ai,target:.uncertain,glare:.empty,hand:true)
   let target:Occupancy=mode=="wrong-old-color" ? .black:.empty
   let overrides:[Int:Occupancy]=mode=="wrong-reply" ? [42:.white]:[:]
   for _ in 0..<6 {
    feed(ai,image:image,target:target,glare:.empty,black:true,secondBlack:mode=="extra-reply",context:context,
         overrides:overrides,covered:mode=="covered" ? [40]:[],manual:mode=="manual" ? [40]:[],
         aliases:mode=="alias" ? [40:39]:[:],extraFootprints:mode=="shape" ? [displacedWhite]:[])
   }
   let accepted=["human","checking"].contains(mode)
   check(ai.snapshot!.moves.count==(accepted ? 3:2) && ai.snapshot!.moves.last?.point==(accepted ? 42:40),
         "\(mode): fresh established White proof permits only the legal Black reply")
   check(ai.snapshot!.manualPlacementReceipts==source.snapshot!.manualPlacementReceipts,
         "\(mode): recovery preserves manual receipts")
   ai.pause()
  }

  // A challenge acquired during a search survives the decision. An
  // unchanged crossing can recover without restarting the camera session.
  for mode in ["clear","real-white","real-black","covered","alias","correction","no-image","obstruction","foreign","gap"] {
   var releaseDecision=false,searches=0
   let ai=fixture("live-restoration-"+mode,generate:{_,_ in
    searches+=1
    while !releaseDecision {try Task.checkCancellation();await Task.yield()}
    return "G3"
   })
   prepare(ai);ai.resume()
   for _ in 0..<5 {feed(ai,image:original,glare:.empty)}
   for _ in 0..<6 {feed(ai,image:nextBlack,glare:.empty,black:true)}
   for _ in 0..<20 where searches==0 {await Task.yield()}
   check(ai.phase == .thinking && searches==1,"Live restoration fixture reaches KataGo search: \(mode)")
   // A transient covered White reading records a strong object challenge.
   feed(ai,black:true,covered:[41])
   for _ in 0..<2 {feed(ai,image:nextBlack,glare:.uncertain,black:true,unknown:[41])}
   releaseDecision=true
   for _ in 0..<20 where ai.phase != .placing {await Task.yield()}
   check(ai.phase == .placing && ai.snapshot?.moves.last?.point==60,"Live challenge fixture reaches named AI placement: \(mode)")
   let current = mode=="real-white" ? pixels(white:[40,41,60],black:[10,42]):
       mode=="real-black" ? pixels(white:[40,60],black:[10,41,42]):nextWhite
   func placingFrame(_ advance:Bool=true,hand:Bool?=false) {
    feed(ai,image:mode=="no-image" ? nil:current,glare:.uncertain,black:true,unknown:[41],
        hand:hand,metadataMode:mode=="foreign" ? "foreign":"current",overrides:[60:.white],advance:advance,
        covered:mode=="covered" ? [41]:[],manual:mode=="correction" ? [41]:[],
        aliases:mode=="alias" ? [41:42]:[:])
   }
   for _ in 0..<2 {placingFrame()}
   for _ in 0..<4 {placingFrame(false)}
   check(ai.snapshot!.pendingPlacement,"Two fresh frames and duplicate deliveries leave placement pending: \(mode)")
   if mode=="obstruction" {
    placingFrame(true,hand:true)
    for _ in 0..<2 {placingFrame()}
    check(ai.snapshot!.pendingPlacement,"A hand interrupts crossing restoration")
    // Two clear frames followed by a hand cannot pool their witnesses.
    for _ in 0..<2 {placingFrame(true,hand:true);placingFrame();placingFrame()}
   } else {
    for _ in 0..<6 {
     if mode=="gap" {now+=0.7;wall+=0.7}
     placingFrame()
    }
   }
   check(ai.snapshot!.pendingPlacement==(mode != "clear"),"Uninterrupted restoration admits only a clear unchanged crossing: \(mode)")
   check(ai.snapshot!.moves.count==4 && searches==1 && ai.snapshot!.manualPlacementReceipts==nil,
         "Crossing restoration changes neither accepted moves nor receipts: \(mode)")
   ai.pause()
  }

  let retryExtra=pixels(white:[40,41],black:[10,42]),retryMissing=pixels(white:[],black:[10,42])
  for mode in ["restored-board","extra-white","missing-white","covered","no-pixels","different-camera"] {
   var attempts=0,finishFirstSearch=false
   let ai=fixture("retry-"+mode,generate:{_,_ in
    attempts+=1
    if attempts==1 {
     while !finishFirstSearch {try Task.checkCancellation();await Task.yield()}
     throw PhysicalAI.Failure(message:"Synthetic engine timeout")
    }
    try await Task.sleep(nanoseconds:60_000_000_000)
    return "pass"
   })
   prepare(ai)
   if mode=="restored-board",let offer=ai.beginManualPlacement(orientation:0) {
    check(ai.confirmManualPlacement(offer,orientation:0),"Retry fixture begins with a durable manual receipt")
   }
   ai.resume()
   for _ in 0..<5 {feed(ai,image:original)}
   for _ in 0..<6 {feed(ai,image:nextBlack,glare:.empty,black:true)}
   for _ in 0..<20 where attempts==0 {await Task.yield()}
   check(attempts==1 && ai.phase == .thinking && ai.snapshot!.moves.count==3,"Retry fixture reaches the first search")
   // A shape-backed contradiction during the first search leaves a strong
   // quarantine at this previously empty point.
   feed(ai,glare:.white,black:true,covered:[41])
   now+=12.75;wall+=12.75
   let expectedWhite=ai.timing.elapsed(black:false,at:now)
   finishFirstSearch=true
   for _ in 0..<20 where ai.phase != .failed {await Task.yield()}
   check(ai.phase == .failed,"Retry fixture receives the first engine failure")
   let snapshot=ai.snapshot!
   let reloaded=fixture("retry-"+mode,restoring:true)
   check(reloaded.phase == .paused && reloaded.timing.anchor==nil &&
         reloaded.timing.whiteSeconds==expectedWhite && reloaded.timing==ai.timing,
         "\(mode): engine failure persists the paused clock at detection")
   check(reloaded.snapshot!.moves.map(\.point)==snapshot.moves.map(\.point) &&
         reloaded.snapshot!.verifiedPosition?.cells==snapshot.verifiedPosition?.cells &&
         reloaded.snapshot!.verifiedPosition?.cameraContext==snapshot.verifiedPosition?.cameraContext &&
         reloaded.snapshot!.verifiedPosition?.historyReason==snapshot.verifiedPosition?.historyReason &&
         reloaded.snapshot!.verifiedPosition?.manualOrigins==snapshot.verifiedPosition?.manualOrigins &&
         reloaded.snapshot!.manualPlacementReceipts==snapshot.manualPlacementReceipts &&
         (mode != "restored-board" || snapshot.manualPlacementReceipts?.count==1),
         "\(mode): engine failure save preserves verified history and existing receipts")
   ai.resume()
   let image=mode=="extra-white" ? retryExtra:mode=="missing-white" ? retryMissing:mode=="no-pixels" ? nil:nextBlack
   let context=mode=="different-camera" ? "other-grid":"grid"
   for _ in 0..<2 {
    feed(ai,image:image,target:.empty,glare:.uncertain,black:true,unknown:[41],context:context,covered:mode=="covered" ? [41]:[])
   }
   await Task.yield()
   check(attempts==1,"\(mode): two frames cannot requalify a failed search")
   for _ in 0..<8 {
    feed(ai,image:image,target:.empty,glare:.uncertain,black:true,unknown:[41],context:context,covered:mode=="covered" ? [41]:[])
   }
   for _ in 0..<20 {await Task.yield()}
   check(attempts==(mode=="restored-board" ? 2:1),"\(mode): Retry only requests another move after a matching restored board")
   check(ai.snapshot!.moves.map(\.point)==snapshot.moves.map(\.point) && ai.snapshot!.manualPlacementReceipts==snapshot.manualPlacementReceipts,
         "\(mode): Retry preserves accepted history and manual receipts")
   ai.pause()
  }

  for mode in ["uncertain-target","empty-target","off-target-only","no-image","foreign","old","extra-white"] {
   let ai=fixture(mode);prepare(ai);ai.resume()
   for _ in 0..<5 {
    feed(ai,image:mode=="no-image" ? nil:mode=="extra-white" ? extraWhite:original,
       target:mode=="uncertain-target" || mode=="off-target-only" ? .uncertain:mode=="empty-target" ? .empty:.white,
       metadataMode:mode=="foreign" || mode=="old" ? mode:"current")
   }
   check(ai.snapshot!.pendingPlacement && ai.snapshot!.moves.count==2,"Natural path rejects \(mode)")
   ai.pause()
  }
  let manual=fixture("manual");prepare(manual)
  for _ in 0..<3 {feed(manual,image:original,target:.uncertain)}
  let frozen=manual.timing
  check(manual.manualPlacementAvailable,"Uncertain target retains explicit human option despite exposed-rail glare")
  let offer=manual.beginManualPlacement(orientation:0)!
  check(manual.confirmManualPlacement(offer,orientation:0) && manual.timing==frozen,"Explicit assertion creates fixed appearance with exact paused clocks")
  manual.resume();for _ in 0..<5 {feed(manual,image:original,target:.uncertain)}
  check(manual.phase == .human && manual.snapshot!.manualPlacementReceipts?.count==1,"Same appearance survives controlled Resume without reassertion")
  for _ in 0..<3 {feed(manual,image:extraWhite,target:.uncertain)}
  check(manual.snapshot!.moves.count==2 && !manual.canPass(at:now),"New White at attested glare point breaks appearance retention")
  for _ in 0..<3 {feed(manual,image:extraWhite,target:.uncertain,glare:.uncertain)}
  check(!manual.canPass(at:now),"Supported White cannot fade to UNKNOWN and escape quarantine")
  for _ in 0..<3 {feed(manual,image:original,target:.uncertain,glare:.empty)}
  check(manual.canPass(at:now),"Fresh empty restoration requalifies the known position")
  manual.laser.invalidateCamera()
  for _ in 0..<5 {feed(manual,image:original,target:.uncertain)}
  check(!manual.canPass(at:now),"External stream restart cannot immediately reuse the old transient appearance anchor")
  for _ in 0..<4 {feed(manual,image:original,target:.uncertain)}
  check(manual.canPass(at:now),"Fresh distributed comparison requalifies history without inventing a new user assertion")
  manual.pause()

  check(KnownPendingWhiteEvidence.showsExposedCrossing(original,cal,at:41) &&
        !KnownPendingWhiteEvidence.showsExposedCrossing(extraWhite,cal,at:41) &&
        !KnownPendingWhiteEvidence.showsExposedCrossing(marked,cal,at:41),
        "Current visible crossing separates real wood from clean and marked White disks")
  let coldExtra=pixels(white:[40,41],black:[10,42])
  for mode in ["clear","true-white","strong-white-label","covered","aliased","foreign-camera","missing-pixels"] {
   var requests=0
   let ai=fixture("cold-empty-"+mode,ordinaryBlack:true,generate:{_,_ in
    requests+=1
    try await Task.sleep(nanoseconds:60_000_000_000)
    return "pass"
   })
   ai.resume()
   // Brief geometry challenges a saved empty point. Later detector labels
   // alternate between UNKNOWN and a low positive off-turn White.
   feed(ai,glare:.white,covered:[41],confidenceOverrides:[41:0.84])
   for sequence in 1...16 {
    let current=mode=="true-white" ? coldExtra:mode=="missing-pixels" ? nil:nextBlack
    feed(ai,image:current,glare:sequence%2==0 ? .white:.uncertain,black:true,
        context:mode=="foreign-camera" ? "other-grid":"grid",covered:mode=="covered" ? [41]:[],
        aliases:mode=="aliased" ? [41:50]:[:],confidenceOverrides:[41:mode=="strong-white-label" ? 0.95:0.84])
    if sequence==2 {
     check(ai.snapshot!.moves.count==2,"Cold empty recovery needs distinct evidence over the stability window: \(mode)")
    }
   }
   check(ai.snapshot!.moves.count==(mode=="clear" ? 3:2),"Cold exposed crossing only releases corroborated empty wood: \(mode)")
   for _ in 0..<20 {await Task.yield()}
   check(requests==(mode=="clear" ? 1:0),"Continuing White noise cannot demand a duplicate or stop a verified Black move's engine reply: \(mode)")
   if mode=="clear" {
    check(ai.snapshot!.moves.last?.point==42 && ai.snapshot!.verifiedPosition?.cells[41]=="empty",
          "Cold recovery records only the legal Black move, leaving the challenged crossing verified empty")
   }
   ai.pause()
  }

  // The persisted White decision changes its target to White in the
  // expected position. Scope recovery point by point against the verified
  // preceding physical board while White and the early Black reply settle.
  let texturedPending=pixels(black:[10,42],texturedWhite:[40])
  check(KnownPendingWhiteEvidence.surface(texturedPending,cal,at:40)?.supportsWhite==false &&
        KnownPendingWhiteEvidence.showsExposedCrossing(texturedPending,cal,at:41),
        "Textured White target lacks the specialized dome proof while its neighbor shows a visible printed crossing")
  let whiteTargetFit=StoneFootprint(row:4,col:4,center:.init(x:4,y:4),radiusCol:0.43,radiusRow:0.43,quality:0.99)
  for mode in ["clear","ordinary-white","actual-extra-white","covered","alias","missing-target","no-off-authority"] {
   var requests=0
   let ai=fixture("cold-pending-white-empty-"+mode,verifiedPendingBaseline:true,generate:{_,_ in
    requests+=1;try await Task.sleep(nanoseconds:60_000_000_000);return "pass"
   })
   if mode != "no-off-authority" {prepare(ai)}
   ai.resume()
   for _ in 0..<2 {feed(ai,target:.uncertain,glare:.uncertain)}
   feed(ai,target:.uncertain,glare:.white,covered:[41],confidenceOverrides:[41:0.84])
   let challenges=Mirror(reflecting:ai).children.first {$0.label=="observationChallenges"}?.value as? Set<Int>
   check(challenges?.contains(41)==true,"Cold pending White fixture records a strong challenge before optical recovery: \(mode)")
   let current=mode=="actual-extra-white" ? coldExtra:mode=="ordinary-white" ? texturedPending:nextBlack
   for sequence in 1...16 {
    feed(ai,image:current,target:mode=="missing-target" ? .empty:.white,
        glare:sequence%2==0 ? .white:.uncertain,black:true,
        covered:mode=="covered" ? [41]:[],aliases:mode=="alias" ? [41:51]:[:],
        extraFootprints:mode=="missing-target" ? []:[whiteTargetFit],confidenceOverrides:[41:0.84])
    if sequence==2 {check(ai.snapshot!.pendingPlacement,"Cold pending White recovery requires the full optical window: \(mode)")}
   }
   for _ in 0..<20 {await Task.yield()}
   let acceptsPair=mode=="clear" || mode=="ordinary-white"
   check(ai.snapshot!.moves.count==(acceptsPair ? 3:2) &&
         ai.snapshot!.pendingPlacement == !acceptsPair && requests==(acceptsPair ? 1:0),
         "Cold empty restoration admits only the verified White and single legal Black reply: \(mode)")
   if acceptsPair {
    check(ai.snapshot!.moves.map(\.point)==[10,40,42] && ai.snapshot!.moves[1].decisionReceivedAtUnix==999 &&
          ai.snapshot!.verifiedPosition?.cells[41]=="empty",
          "Cold empty restoration leaves the recorded White decision and the exposed crossing intact")
   }
   ai.pause()
  }

  var warmRequests=0
  let warm=fixture("anchored-pending-white-empty",ordinaryBlack:true,generate:{_,_ in
   warmRequests+=1
   if warmRequests==1 {return "G3"}
   try await Task.sleep(nanoseconds:60_000_000_000);return "pass"
  })
  prepare(warm);warm.resume()
  for _ in 0..<5 {feed(warm,image:original,glare:.empty)}
  for _ in 0..<8 {feed(warm,image:nextBlack,glare:.empty,black:true)}
  for _ in 0..<40 where warm.phase != .placing {await Task.yield()}
  check(warm.snapshot!.moves.map(\.point)==[10,40,42,60] && warm.snapshot!.pendingPlacement,
        "Warm fixture has a camera anchor and a newly saved White decision")
  if warm.phase == .placing {
   feed(warm,glare:.white,overrides:[60:.uncertain],covered:[41],confidenceOverrides:[41:0.84])
   let warmPair=pixels(white:[40,60],black:[10,42,43])
   let replyFit=StoneFootprint(row:4,col:7,center:.init(x:7,y:4),radiusCol:0.43,radiusRow:0.43,quality:0.99)
   for sequence in 1...10 {
    feed(warm,image:warmPair,glare:sequence%2==0 ? .white:.uncertain,
        overrides:[60:.white,43:.black],extraFootprints:[replyFit],confidenceOverrides:[41:0.84])
   }
  }
  check(warm.snapshot!.moves.map(\.point)==[10,40,42,60,43] && !warm.snapshot!.pendingPlacement &&
        warm.snapshot!.verifiedPosition?.cells[41]=="empty",
        "Anchored pending White and one early Black reply can settle an off-target exposed crossing")
  warm.pause()

  let beforeCenteredWhite=pixels(white:[])
  var centeredLabels=Array(repeating:"empty",count:81);centeredLabels[10]="black"
  let directWhiteFit=StoneFootprint(row:4,col:4,center:.init(x:4,y:4),radiusCol:0.44,radiusRow:0.44,quality:0.96)
  var directReadings=centeredLabels.enumerated().map {p,label in
   IntersectionReading(row:p/9,col:p%9,occupancy:Occupancy(rawValue:label)!,confidence:1,delta:0)
  }
  directReadings[40] = .init(row:4,col:4,occupancy:.white,confidence:0.90,delta:0)
  for mode in ["cold","warm","same-pixels","aliased","covered","wrong-color","displaced","absent"] {
   var observed=BoardObservation(readings:directReadings,size:9,capturedAt:now,handObstructed:false)
   observed.footprints=[directWhiteFit]
   if mode=="aliased" {observed.trackedAssignments=[40:41]}
   if mode=="covered" {observed.coveredGridPoints=[40]}
   if mode=="wrong-color" {observed.readings[40] = .init(row:4,col:4,occupancy:.black,confidence:1,delta:0)}
   if mode=="displaced" {observed.footprints=[.init(row:4,col:4,center:.init(x:4.3,y:4),radiusCol:0.44,radiusRow:0.44,quality:0.96)]}
   var decision:String?
   let prior: (GrayFrame,BoardCalibration)? = mode=="warm" ? (beforeCenteredWhite,cal):mode=="same-pixels" ? (original,cal):nil
   let witness=KnownPendingWhiteEvidence.locallyAlignedWhiteTarget(observation:observed,point:40,
      verified:centeredLabels,frame:mode=="absent" ? beforeCenteredWhite:original,calibration:cal,
      prior:prior,decision:{decision=$0})
   let expectedWitness = mode=="cold" || mode=="warm"
   check(expectedWitness ? witness?.resolvesAssignment==true && decision=="pendingWhiteDirectCentered" : witness==nil,
         "Two agreeing centered outlines locate an actual White only at the pending crossing: \(mode)")
  }

  // Pure production reconciliation tracks weak and strong reasons separately.
  typealias Policy=PhysicalBoardTransitionEvidence
  var expected=Array(repeating:"empty",count:81);expected[40]="white"
  var raw=BoardObservation(readings:expected.enumerated().map {p,v in .init(row:p/9,col:p%9,occupancy:p==41 ? .white:Occupancy(rawValue:v)!,confidence:1,delta:0)},size:9)
  let strict=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,expectedPlacementColor:.white)
  check(strict.challengePoints.contains(41) && strict.weakWhiteChallengePoints.contains(41),"Default caller remains strict and records weak reason")
  raw.readings[41] = .init(row:4,col:5,occupancy:.uncertain,confidence:0.5,delta:0)
  let allowed=Policy.RetainedEmptyEvidence(points:[41],source:.appearanceMatchedHistory)
  let recovered=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,expectedPlacementColor:.white,
      quarantined:strict.challengePoints,weakWhiteChallenges:strict.weakWhiteChallengePoints,retainedEmpty:allowed)
  check(!recovered.challengePoints.contains(41) && recovered.retiredWeakWhiteChallenges==[41],"Only known weak quarantine can retire with scoped appearance proof")
  raw.readings[41] = .init(row:4,col:5,occupancy:.white,confidence:1,delta:0)
  raw.footprints=[.init(row:4,col:5,center:.init(x:5,y:4),radiusCol:0.43,radiusRow:0.43,quality:0.99)]
  let strong=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,expectedPlacementColor:.white,retainedEmpty:allowed)
  check(strong.challengePoints.contains(41) && strong.weakWhiteChallengePoints.isEmpty,"Independent object makes strong persistent reason")
  raw.footprints=[]
  let fadedShape=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,expectedPlacementColor:.white,
      quarantined:strong.challengePoints,weakWhiteChallenges:strong.weakWhiteChallengePoints,retainedEmpty:allowed)
  raw.readings[41] = .init(row:4,col:5,occupancy:.uncertain,confidence:0.5,delta:0)
  let faded=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,expectedPlacementColor:.white,
      quarantined:fadedShape.challengePoints,weakWhiteChallenges:fadedShape.weakWhiteChallengePoints,retainedEmpty:allowed)
  check(faded.challengePoints.contains(41) && faded.weakWhiteChallengePoints.isEmpty && faded.values[41]==nil,"Object→unoutlined White→UNKNOWN stays strongly quarantined")
  raw.handObstructed=false
  var crossing=Policy.AppearanceComparison()
  crossing.emptyRestorationCandidates=[41]
  let verified=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:40,
      expectedPlacementColor:.white,quarantined:[41],independentlyOccupied:[41],appearance:crossing,
      stabilizedEmptyRestorations:[41],markedWhiteFits:[41])
  check(verified.restoredEmptyPoints==[41] && verified.retainedPoints.contains(41),
        "Only a stabilized exposed rail can override a broad neighboring marked-surface fit")
  crossing.exposedEmptyCrossings=[41]
  for mode in ["pending target","prisoner","direct optical body"] {
   let blocked=Policy.reconcile(observation:raw,expected:expected,accepted:expected,
       pendingPoint:mode=="pending target" ? 41:40,expectedPlacementColor:.white,quarantined:[41],
       independentlyOccupied:mode=="direct optical body" ? [41]:[],appearance:crossing,
       prisonerPoints:mode=="prisoner" ? [41]:[],stabilizedEmptyRestorations:[41])
   check(blocked.restoredEmptyPoints.isEmpty && blocked.challengePoints.contains(41),
         "An exposed crossing witness cannot retire a challenge to a \(mode)")
  }
  let invalid=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:999,expectedPlacementColor:.white,independentlyVerifiedPendingWhite:true)
  check(invalid.values.count==81,"Invalid optional target witness cannot index-crash")

  // An assisted New game can be saved without momentarily starting play.
  do {
   let folder=root.appendingPathComponent("new-paused")
   let gameFile=folder.appendingPathComponent("current.json")
   let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   var requestedDecisions=0
   let ai=PhysicalAI(directory:folder,generate:{_,_ in requestedDecisions+=1;return "E5"},
                     laser:laser,uptime:{now},wallTime:{wall})
   ai.draft.size=9
   ai.draft.humanBlack=false
   check(ai.start(startPaused:true),"Create a new paused AI game")
   let firstSave=try Data(contentsOf:gameFile)
   let initial=try JSONDecoder().decode(PhysicalAI.Snapshot.self,from:firstSave)
   check(ai.phase == .paused && !ai.active && laser.playSession==nil && laser.target==nil,
         "First save stays outside active play and guidance")
   check(initial.id==ai.snapshot?.id && initial.moves.isEmpty && initial.timing==PhysicalAITiming(),
         "The authoritative first save has a new identity, no moves and zero paused clocks")
   for _ in 0..<5 {feed(ai,target:.empty,glare:.empty)}
   check(try Data(contentsOf:gameFile)==firstSave && ai.timing==PhysicalAITiming() && requestedDecisions==0,
         "Empty evidence while paused cannot start clocks, ask for a decision or change the save")
   let replaced=ai.start(startPaused:true)
   check(try Data(contentsOf:gameFile)==firstSave && !replaced,"Paused creation cannot replace an unfinished game")
   let reopened=PhysicalAI(directory:folder,generate:{_,_ in "pass"},
       laser:PhysicalLaserGuidance(directory:folder.appendingPathComponent("reopened-bridge"),automatic:false),
       uptime:{now},wallTime:{wall})
   check(reopened.phase == .paused && reopened.snapshot?.id==initial.id && reopened.timing==PhysicalAITiming(),
         "The saved game reopens paused with the same identity and clocks")
   ai.resume()
   check(ai.phase == .checking && ai.timing.anchor==nil && requestedDecisions==0,
         "Explicit Resume starts verification without starting the clocks")
   for _ in 0..<5 {feed(ai,target:.black,glare:.empty)}
   check(ai.phase == .checking && ai.timing.anchor==nil && requestedDecisions==0 && ai.snapshot?.moves.isEmpty==true,
         "A nonempty board cannot start the new game")
   for _ in 0..<5 {feed(ai,target:.empty,glare:.empty)}
   for _ in 0..<40 where ai.phase != .placing {await Task.yield()}
   check(ai.phase == .placing && requestedDecisions==1 && ai.snapshot?.id==initial.id
         && ai.snapshot?.moves.count==1 && ai.timing.anchor != nil,
         "Fresh empty proof after Resume starts the same game and requests exactly one AI decision")
   ai.pause()

   let ordinaryFolder=root.appendingPathComponent("new-ordinary")
   let ordinary=PhysicalAI(directory:ordinaryFolder,generate:{_,_ in "pass"},
       laser:PhysicalLaserGuidance(directory:ordinaryFolder.appendingPathComponent("bridge"),automatic:false))
   check(ordinary.start() && ordinary.phase == .checking && ordinary.active,
         "Ordinary Start keeps its existing immediate checking behavior")
  }
  print("History continuation: \(checks) checks, \(failures) failures; synthetic pixels and broker metadata, no hardware.")
  if failures>0 {exit(1)}
 }
}
