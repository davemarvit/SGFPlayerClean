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
  func pixels(white:Set<Int>=[40],black:Set<Int>=[10])->GrayFrame {
   let side=512
   var bytes=[UInt8](repeating:0,count:side*side)
   for y in 0..<side {for x in 0..<side {
    let c=(Double(x)/Double(side-1)-0.1)/0.1,r=(Double(y)/Double(side-1)-0.1)/0.1
    var value=210.0+3*sin(Double(x)*0.7)
    if abs(c-c.rounded())<0.023 || abs(r-r.rounded())<0.023 {value=65}
    for p in black {if hypot(c-Double(p%9),r-Double(p/9))<0.45 {value=22}}
    for p in white {
     let d=hypot(c-Double(p%9),r-Double(p/9))
     if d<0.46 {value=254-74*d*d/(0.46*0.46)}
    }
    bytes[y*side+x]=UInt8(max(0,min(255,value.rounded())))
   }}
   return .init(width:side,height:side,pixels:bytes)
  }
  let original=pixels(),extraWhite=pixels(white:[40,41]),nextBlack=pixels(black:[10,42])
  check(KnownPendingWhiteEvidence.surface(original,cal,at:40)?.supportsWhite==true,"Synthetic target supplies actual optical White evidence")
  check(KnownPendingWhiteEvidence.supportsExposedBoard(original,cal,at:41),"Synthetic glare crossing has printed board evidence")
  check(!HistoryAppearancePatch.sample(original,cal,41)!.matches(HistoryAppearancePatch.sample(extraWhite,cal,41)!),"New disk changes fixed empty appearance")
  func fixture(_ name:String,restoring:Bool=false)->PhysicalAI {
   let dir=root.appendingPathComponent(name);try! FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=9
   let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:[.init(point:10),.init(point:40,decisionReceivedAtUnix:999)],pendingPlacement:true,
      timing:PhysicalAITiming(blackSeconds:2602.56209045765,whiteSeconds:95.67349762585945))
   if !restoring {try! JSONEncoder().encode(saved).write(to:dir.appendingPathComponent("current.json"))}
   let laser=PhysicalLaserGuidance(directory:dir.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   return PhysicalAI(directory:dir,generate:{_,_ in calls+=1;try await Task.sleep(nanoseconds:60_000_000_000);return "pass"},laser:laser,uptime:{now},wallTime:{wall})
  }
  @discardableResult func feed(_ ai:PhysicalAI,image:GrayFrame?=nil,target:Occupancy = .white,glare:Occupancy = .white,
       black:Bool=false,unknown:Set<Int>=[],shape:Bool=true,shapeQuality:Double=0.99,shapeOffset:Double=0,secondBlack:Bool=false,context:String="grid",hand:Bool?=false,
       metadataMode:String="current")->BoardObservation {
   now+=0.25;wall+=0.25
   let l=ai.laser
   let f=l.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:"cameraPresentation",presentationSeconds:now),now:now,wall:wall)
   l.noteFrame(f);l.observeCamera(hand:hand,valid:true,capturedAt:now,now:now,context:context)
   var values=ai.cells;values[40]=target.rawValue;values[41]=glare.rawValue;if black {values[42]="black"};if secondBlack {values[43]="black"}
   var o=BoardObservation(readings:values.enumerated().map {p,v in
    .init(row:p/9,col:p%9,occupancy:unknown.contains(p) ? .uncertain:Occupancy(rawValue:v)!,confidence:unknown.contains(p) ? 0.5:1,delta:0)
   },size:9,capturedAt:now,handObstructed:hand)
   if black && shape {o.footprints=[.init(row:4,col:6,center:.init(x:6+shapeOffset,y:4),radiusCol:0.43,radiusRow:0.43,quality:shapeQuality)]}
   var metadata=f
   if metadataMode=="foreign" {metadata = .init(streamEpoch:UUID(),frameID:f.frameID,capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,timestampSource:"cameraPresentation",presentationSeconds:now)}
   if metadataMode=="old" {metadata = .init(streamEpoch:f.streamEpoch,frameID:f.frameID-1,capturedAtUptime:now-0.25,arrivedAtUptime:now,capturedAtUnix:wall-0.25,timestampSource:"cameraPresentation",presentationSeconds:now-0.25)}
   let appearance=image.map {PhysicalAI.AppearanceFrame(frame:$0,calibration:cal,metadata:metadata)}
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
  let cacheObservation=BoardObservation(readings:cacheAI.cells.enumerated().map {p,v in
      .init(row:p/9,col:p%9,occupancy:p==41 ? .uncertain:Occupancy(rawValue:v)!,confidence:1,delta:0)},size:9)
  let cacheMetadata=cacheAI.laser.frames.frame(capturedAt:now,timestamp:nil,now:now,wall:wall)
  let cacheImage=PhysicalAI.AppearanceFrame(frame:marked,calibration:cal,metadata:cacheMetadata)
  let undisputed=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[])
  let disputed=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[41])
  let undisputedAgain=cacheAI.opticalHistoryEvidence(cacheObservation,image:cacheImage,weak:[])
  check(!undisputed.occupied.contains(41) && disputed.occupied.contains(41) && !undisputedAgain.occupied.contains(41),
        "Same-frame manual and active challenge sets cannot reuse an inapplicable optical result")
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
  check(!manual.canPass(at:now),"External stream restart cannot reuse the old transient appearance anchor")
  manual.pause()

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
  let invalid=Policy.reconcile(observation:raw,expected:expected,accepted:expected,pendingPoint:999,expectedPlacementColor:.white,independentlyVerifiedPendingWhite:true)
  check(invalid.values.count==81,"Invalid optional target witness cannot index-crash")
  print("History continuation: \(checks) checks, \(failures) failures; synthetic pixels and broker metadata, no hardware.")
  if failures>0 {exit(1)}
 }
}
