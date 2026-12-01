import Foundation
import ImageIO

/// Actual saved pixels and production detector/controller/broker. Repeated
/// images, acquisition times, clear-hand qualification and engine are synthetic.
@main struct PhysicalAIFreshEmptyNeighborTests {
 struct Sample:Decodable {let calibration:BoardCalibration;let referenceCalibration:BoardCalibration;let threshold:Double}
 struct Metadata:Decodable {let samples:[String:Sample];let moves:[Int]}
 @MainActor static func main() async throws {
  setbuf(stdout,nil)
  let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures/B6FreshEmptyNeighbors")
  let metadata=try JSONDecoder().decode(Metadata.self,from:Data(contentsOf:fixture.appendingPathComponent("metadata.json")))
  func load(_ name:String)->GrayFrame {GrayFrame(image:CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(fixture.appendingPathComponent(name+".png") as CFURL,nil)!,0,nil)!)!}
  let lifted=load("lifted"),present=load("present"),replaced=load("replaced"),reference=load("reference")
  let liftedInfo=metadata.samples["lifted"]!,presentInfo=metadata.samples["present"]!,replacedInfo=metadata.samples["replaced"]!
  var expected=Array(repeating:"empty",count:361)
  for (index,p) in metadata.moves.enumerated() {expected[p]=index%2==0 ? "black":"white"}
  var checks=0,failures=0,now=100.0,wall=1_800_000_000.0
  func check(_ yes:Bool,_ reason:String) {checks+=1;if !yes {failures+=1;print("FAIL \(reason)")}}
  let root=FileManager.default.temporaryDirectory.appendingPathComponent("fresh-empty-neighbor-"+UUID().uuidString)
  defer {try? FileManager.default.removeItem(at:root)}
  // Project a disk cut from actual C7 pixels to a selected neighboring crossing.
  // This is a synthetic extra/wrong stone, not an additional real photograph.
  func whiteDisk(on image:GrayFrame,grid:BoardCalibration,point:Int,dx:Double=0,dy:Double=0,erase:Bool=false)->GrayFrame {
   var pixels=image.pixels
   for y in 0..<image.height {for x in 0..<image.width {
    guard let p=grid.gridPoint(for:.init(x:Double(x)/Double(image.width-1),y:Double(y)/Double(image.height-1))) else {continue}
    let cx=p.x-Double(point%19)-dx,cy=p.y-Double(point/19)-dy
    guard hypot(cx,cy)<=(erase ? 0.56:0.49) else {continue}
    let source=erase ? reference:present
    let donor=erase ? presentInfo.referenceCalibration.point(col:Double(point%19)+cx,row:Double(point/19)+cy):presentInfo.calibration.point(col:12+cx,row:16+cy)
    let sx=Int((donor.x*Double(source.width-1)).rounded()),sy=Int((donor.y*Double(source.height-1)).rounded())
    guard (0..<source.width).contains(sx),(0..<source.height).contains(sy) else {continue}
    pixels[y*image.width+x]=source.pixels[sy*source.width+sx]
   }}
   return .init(width:image.width,height:image.height,pixels:pixels)
  }
  enum Challenge299 {case weak, transientCoverage, persistentCoverage, changedPixels}
  struct Scenario {
   let name:String;let image:GrayFrame;let info:Sample;let accept:Bool
   var extraPoint:Int?=nil;var challenge299:Challenge299?=nil;var falseKnownBlack=false;var knownWhiteReadEmpty=false
  }
  var scenarios=[Scenario(name:"actual-present",image:present,info:presentInfo,accept:true),
   Scenario(name:"actual-replaced",image:replaced,info:replacedInfo,accept:true),
   Scenario(name:"attended-replacement",image:load("attended"),info:metadata.samples["attended"]!,accept:true),
   Scenario(name:"unchanged-lifted",image:lifted,info:liftedInfo,accept:false),
   Scenario(name:"weak299-restoration",image:replaced,info:replacedInfo,accept:true,challenge299:.weak),
   Scenario(name:"transient-coverage299-restores",image:replaced,info:replacedInfo,accept:true,challenge299:.transientCoverage),
   Scenario(name:"persistent-coverage299-blocks",image:replaced,info:replacedInfo,accept:false,challenge299:.persistentCoverage),
   Scenario(name:"projected-White299-blocks",image:whiteDisk(on:replaced,grid:replacedInfo.calibration,point:299),
            info:replacedInfo,accept:false,extraPoint:299,challenge299:.changedPixels),
   Scenario(name:"wrong-target-White",image:whiteDisk(on:lifted,grid:liftedInfo.calibration,point:336),info:liftedInfo,accept:false,extraPoint:336),
   Scenario(name:"known-Black-wrong-White",image:whiteDisk(on:present,grid:presentInfo.calibration,point:317),info:presentInfo,accept:false,extraPoint:317),
   Scenario(name:"known-Black-removed",image:whiteDisk(on:present,grid:presentInfo.calibration,point:317,erase:true),info:presentInfo,accept:false),
   Scenario(name:"known-Black-removed-confident-noise",image:whiteDisk(on:present,grid:presentInfo.calibration,point:317,erase:true),info:presentInfo,accept:false,falseKnownBlack:true),
   Scenario(name:"unchanged-White-read-empty",image:present,info:presentInfo,accept:true,knownWhiteReadEmpty:true),
   Scenario(name:"known-White-removed",image:whiteDisk(on:present,grid:presentInfo.calibration,point:316,erase:true),info:presentInfo,
            accept:false,knownWhiteReadEmpty:true)]
  for point in [335,337,354] {for offset in [0.0,0.28,0.40] {
   scenarios.append(.init(name:"extraWhite-\(point)-\(offset)",image:whiteDisk(on:present,grid:presentInfo.calibration,point:point,dx:offset),info:presentInfo,accept:false,extraPoint:point))
  }}
  for scenario in scenarios {
   let dir=root.appendingPathComponent(scenario.name);try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
   var settings=PhysicalAISettings();settings.size=19;settings.fastTestMode=false
   let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:metadata.moves.enumerated().map{.init(point:$0.element,decisionReceivedAtUnix:$0.offset%2==1 ? 999:nil)},pendingPlacement:false,
    timing:.init(blackSeconds:1000,whiteSeconds:100),verifiedPosition:.init(cells:expected,cameraContext:"b6-offline",historyReason:"pending_target_visually_confirmed_unchanged_cells_from_game_history"))
   try JSONEncoder().encode(saved).write(to:dir.appendingPathComponent("current.json"))
   var engineCalls=0
   let laser=PhysicalLaserGuidance(directory:dir.appendingPathComponent("bridge"),automatic:false,wallTime:{wall},uptime:{now})
   let ai=PhysicalAI(directory:dir,generate:{_,_ in engineCalls+=1;try await Task.sleep(nanoseconds:60_000_000_000);return "pass"},laser:laser,uptime:{now},wallTime:{wall})
   @discardableResult func feed(_ frame:GrayFrame,_ info:Sample,inject299:Bool=false,covered299:Bool=false,
             falseKnownBlack:Bool=false,knownWhiteReadEmpty:Bool=false) -> BoardObservation {
    now+=0.25;wall+=0.25
    let f=laser.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:"cameraPresentation",presentationSeconds:now),now:now,wall:wall)
    laser.noteFrame(f);laser.observeCamera(hand:false,valid:true,capturedAt:now,now:now,context:"b6-offline")
    var observation=BoardDetector.detect(frame:frame,reference:reference,calibration:info.calibration,threshold:info.threshold,referenceCalibration:info.referenceCalibration)!
    observation.capturedAt=now;observation.handObstructed=false
    // The saved White reading had no fit. Controls vary how long independent
    // geometry contradicts the verified empty crossing.
    if inject299 {observation.readings[299] = .init(row:15,col:14,occupancy:.white,confidence:0.84375,delta:0)}
    if covered299 {observation.coveredGridPoints.insert(299)}
    if falseKnownBlack {observation.readings[317] = .init(row:16,col:13,occupancy:.black,confidence:1,delta:0)}
    // Reproduce the confident EMPTY reading in the attended trace while
    // leaving the real White surface or projected empty board pixels intact.
    if knownWhiteReadEmpty {observation.readings[316] = .init(row:16,col:12,occupancy:.empty,confidence:0.875,delta:0)}
    ai.consume(observation,now:now,appearance:inject299 ? nil:.init(frame:frame,calibration:info.calibration,metadata:f))
    return observation
   }
   func challengeStillBlocks299() -> Bool {
    let challenges=Mirror(reflecting:ai).children.first {$0.label=="observationChallenges"}?.value as? Set<Int>
    return challenges?.contains(299)==true
   }
   feed(lifted,liftedInfo);ai.confirmLaserPhysicallyOff();for _ in 0..<3 {feed(lifted,liftedInfo)};ai.resume()
   for _ in 0..<8 {feed(lifted,liftedInfo)}
   check(ai.phase == .human && ai.snapshot!.moves.count==24,"\(scenario.name): real lifted board earns baseline")
   if let challenge=scenario.challenge299 {
    feed(lifted,liftedInfo,inject299:true,covered299:challenge != .weak)
    if challenge != .weak {
     check(challengeStillBlocks299(),"\(scenario.name): first covered reading records a challenge")
    }
   }
   if scenario.extraPoint != nil {
    // Off-center added White may itself classify UNKNOWN. The safety oracle
    // still requires rejection; do not require the detector to see the object
    // as a prerequisite to exercising this negative.
    check(KnownPendingWhiteEvidence.surface(present,presentInfo.calibration,at:316)?.supportsWhite==true &&
          scenario.image.pixels != (scenario.name=="wrong-target-White" ? lifted.pixels:present.pixels),
          "\(scenario.name): positive actual White donor inserted into changed pixels")
   }
   if scenario.falseKnownBlack {
    let actual=BoardDetector.detect(frame:scenario.image,reference:reference,calibration:scenario.info.calibration,
        threshold:scenario.info.threshold,referenceCalibration:scenario.info.referenceCalibration)!
    check(!(actual.footprints+actual.placementFits).contains{$0.row*19+$0.col==317 && $0.quality>=0.78 &&
        max(abs($0.center.x-13),abs($0.center.y-16))<=0.24},
        "Removed known stone has no centered geometry despite injected confident color noise")
   }
   if scenario.knownWhiteReadEmpty {
    check(KnownPendingWhiteEvidence.surface(scenario.image,scenario.info.calibration,at:316)?.supportsWhite == scenario.accept,
          "\(scenario.name): independent pixels distinguish White from the removed-stone control")
   }
   let checksOpticalRestoration=scenario.challenge299 == .transientCoverage
   let before=HistoryAppearancePatch.sample(lifted,liftedInfo.calibration,299)
   if checksOpticalRestoration || scenario.challenge299 == .changedPixels {
    let after=HistoryAppearancePatch.sample(scenario.image,scenario.info.calibration,299)
    let matching=before.flatMap {base in after.map {base.matches($0)}} ?? false
    let rail=KnownPendingWhiteEvidence.supportsRestoredCrossing(previous:lifted,previousGrid:liftedInfo.calibration,
        current:scenario.image,currentGrid:scenario.info.calibration,at:299)
    check(matching==checksOpticalRestoration && rail==checksOpticalRestoration,
          "\(scenario.name): actual restored crossing matches its prior patch and exposed rail, projected stone changes both")
   }
   for index in 1...8 {
    let raw=feed(scenario.image,scenario.info,covered299:scenario.challenge299 == .persistentCoverage,
        falseKnownBlack:scenario.falseKnownBlack,knownWhiteReadEmpty:scenario.knownWhiteReadEmpty)
    if checksOpticalRestoration && index<=3 {
     let reading=raw.readings[299]
     check((reading.occupancy == .uncertain || reading.occupancy == .empty && reading.confidence<0.8) &&
           !raw.hasFreshEmptyCrossingEvidence(at:299),
           "299 restoration frame \(index): raw label and receipt cannot independently release the challenge")
     check(challengeStillBlocks299()==(index<3),
           "299 restoration frame \(index): only three deliveries with distinct timestamps spanning 0.5 seconds release the challenge")
    }
   }
   if scenario.challenge299 == .persistentCoverage || scenario.challenge299 == .changedPixels {
    check(challengeStillBlocks299(),"\(scenario.name): sustained contradictory evidence keeps 299 challenged")
   }
   check(ai.snapshot!.moves.count==(scenario.accept ? 25:24),"\(scenario.name): acceptance matches oracle")
   check(Array(ai.snapshot!.moves.prefix(24)).map(\.point)==metadata.moves.map(Optional.some),"\(scenario.name): original24move prefix preserved")
   if scenario.accept {check(ai.snapshot!.moves.last?.point==336,"\(scenario.name): accepts only actualB6")}
   for _ in 0..<4 {await Task.yield()}
   check(engineCalls==(scenario.accept ? 1:0),"\(scenario.name): exactly one fake engine request only after accepted move and board verification")
   ai.pause()
  }
  print("Fresh empty neighbors: \(checks) checks, \(failures) failures; actual saved photos, synthetic repeated transport and projected-object controls.")
  if failures>0 {exit(1)}
 }
}
