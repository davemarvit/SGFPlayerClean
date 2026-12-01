import Foundation

/// Bounded text-only flight recorder; disk IO never runs on the camera/UI path.
final class AIRecognitionTrace {
    /// Bounded, text-only facts for one challenge transition. These are the
    /// detector/reconciler inputs at the capture, not a claimed unique cause.
    /// Called only for points newly added to or cleared from quarantine.
    static func challengeTransition(point:Int,operation:String,observation:BoardObservation,
        expected:String,accepted:String?,previousWeak:Bool,currentWeak:Bool,
        opticalOccupied:Bool,opticalMarked:Bool,reconcileOccupied:Bool,
        appearanceChanged:Bool,appearancePossible:Bool,appearanceExposed:Bool,
        restorationProposed:Bool,restorationQualified:Bool,restored:Bool,
        weakRetired:Bool,fresh:Bool,positiveChanged:Bool,
        capturedAt:Double,frameID:UInt64?,streamEpoch:UUID?)->[String:Any] {
        let size=observation.size,row=point/size,col=point%size
        let crossing=ImagePoint(x:Double(col),y:Double(row))
        let reading=observation.readings.first {$0.row==row && $0.col==col}
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        let covered=observation.coveredGridPoints.contains(point)
        let candidates:[(String,StoneFootprint)]=observation.footprints.map {("footprint",$0)} +
            observation.placementFits.map {("placement_fit",$0)} +
            observation.centeringEvidence.filter {$0.color.stone != nil}.map {("centering",$0.shape)}
        let relevant=candidates.filter {kind,shape in
            guard shape.quality.isFinite,shape.quality>=0.78,shape.center.x.isFinite,shape.center.y.isFinite,
                  shape.radiusCol.isFinite,shape.radiusRow.isFinite,shape.radiusCol>0,shape.radiusRow>0 else {return false}
            return shape.row*size+shape.col==point || shape.contains(crossing)
        }
        let shapes:[[String:Any]]=relevant.prefix(4).map {kind,shape in
            ["kind":kind,"owner":shape.row*size+shape.col,"quality":shape.quality,
             "offsetX":shape.center.x-crossing.x,"offsetY":shape.center.y-crossing.y,
             "coversCrossing":shape.contains(crossing)]
        }
        var possibleSources=[String]()
        if operation=="added" {
            if covered {possibleSources.append("covered_grid")}
            if reconcileOccupied {possibleSources.append(opticalMarked ? "marked_optical_object":"direct_optical_object")}
            if relevant.contains(where:{$0.1.row*size+$0.1.col==point}) {possibleSources.append("owned_shape")}
            if relevant.contains(where:{$0.1.contains(crossing)}) {possibleSources.append("shape_covers_crossing")}
            if let reading,let accepted,reading.occupancy != .uncertain,reading.confidence>=0.8,
               reading.occupancy.rawValue != accepted {possibleSources.append("positive_label_mismatch")}
        } else {
            if restored {possibleSources.append("stabilized_empty_restoration")}
            if weakRetired {possibleSources.append("weak_challenge_retired")}
            if fresh {possibleSources.append("fresh_agreement")}
        }
        if possibleSources.isEmpty {possibleSources=["unresolved_from_available_facts"]}
        let frame:[String:Any]
        if let frameID,let streamEpoch {
            frame=["status":"matched_camera_frame","frameID":String(frameID),
                   "streamEpoch":streamEpoch.uuidString,"capturedAtUptime":capturedAt]
        } else {frame=["status":"missing","capturedAtUptime":capturedAt]}
        return ["point":point,"operation":operation,"frame":frame,
                "reading":["occupancy":reading?.occupancy.rawValue ?? "missing",
                           "confidence":reading.map {$0.confidence as Any} ?? NSNull()] as [String:Any],
                "expected":expected,"accepted":accepted.map {$0 as Any} ?? NSNull(),
                "coveredGridPoint":covered,"manualPoint":observation.manualPoints.contains(point),
                "trackedAlias":aliases.contains(point),
                "trackedAssignmentTarget":observation.trackedAssignments[point].map {$0 as Any} ?? NSNull(),
                "shapeCount":relevant.count,"shapes":shapes,"shapeOverflow":max(0,relevant.count-4),
                "opticalOccupied":opticalOccupied,"opticalMarked":opticalMarked,
                "reconcileOccupied":reconcileOccupied,
                "appearanceChangedTarget":appearanceChanged,"appearancePossibleChange":appearancePossible,
                "appearanceExposedCrossing":appearanceExposed,
                "restorationProposed":restorationProposed,"restorationQualified":restorationQualified,
                "restored":restored,"previousWeak":previousWeak,"currentWeak":currentWeak,
                "weakRetired":weakRetired,"fresh":fresh,"positiveChanged":positiveChanged,
                "possibleSources":possibleSources]
    }
    private let queue=DispatchQueue(label:"PhysicalGo.AIRecognitionTrace",qos:.utility)
    private let url:URL
    private var entries=[[String:Any]]()
    private var pending=false
    private let placementAmbiguity:PlacementAmbiguityArchive
    init(url:URL) {self.url=url;placementAmbiguity=PlacementAmbiguityArchive(directory:url.deletingLastPathComponent())}
    func record(_ entry:[String:Any]) {
        queue.async { [self] in
            guard JSONSerialization.isValidJSONObject(entry) else {return}
            entries.append(entry)
            if entries.count>1200 {entries.removeFirst(entries.count-1200)}
            guard !pending else {return};pending=true
            queue.asyncAfter(deadline:.now()+1) { [self] in
                defer {pending=false}
                guard let data=try? JSONSerialization.data(withJSONObject:entries) else {return}
                try? FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
                try? data.write(to:url,options:.atomic)
            }
        }
    }
    /// Event-based metadata retention independent of the rolling trace and
    /// image recording. No disk IO or JSON encoding on the camera/UI path.
    func recordPlacementAmbiguity(_ evidence:PlacementAmbiguityDiagnostic) {
        queue.async { [self] in
            do {_ = try placementAmbiguity.record(evidence)}
            catch {record(["reason":"placement_ambiguity_diagnostic_write_failed",
                "atUnix":evidence.atUnix,"detail":error.localizedDescription])}
        }
    }
    /// Two bounded sampled-state snapshots, independent of continuous image
    /// recording. Encoding and IO stay off the camera and main queues.
    func recordHandStall(_ evidence:HandOutlineTracker.StallEvidence,calibration:BoardCalibration,
                         session:UUID?,moveNumber:Int?,atUnix:Double) {
        struct Snapshot:Encodable {
            let schemaVersion=1
            let atUnix:Double
            let session:UUID?
            let moveNumber:Int?
            let calibration:BoardCalibration
            let evidence:HandOutlineTracker.StallEvidence
        }
        let snapshot=Snapshot(atUnix:atUnix,session:session,moveNumber:moveNumber,
                              calibration:calibration,evidence:evidence)
        queue.async { [self] in
            let directory=url.deletingLastPathComponent()
            let current=directory.appendingPathComponent("hand-clearance-stall.json")
            let previous=directory.appendingPathComponent("hand-clearance-stall-previous.json")
            do {
                let data=try JSONEncoder().encode(snapshot)
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                if let old=try? Data(contentsOf:current) {try old.write(to:previous,options:.atomic)}
                try data.write(to:current,options:.atomic)
            } catch {
                record(["reason":"hand_clearance_diagnostic_write_failed","atUnix":atUnix,
                        "detail":error.localizedDescription])
            }
        }
    }

}
