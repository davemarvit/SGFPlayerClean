import Foundation

/// Physical geometry is separate from the authoritative game position. This
/// value type runs on the camera analysis queue and never changes SGF or OGS.
struct EstablishedStoneTracker {
    struct Track: Codable, Equatable {
        let point:Int
        let color:Occupancy
        var shape:StoneFootprint
        var lastSeen:Double
        // Only for neighbor-masked refits. Preserve the original outline for
        // recognition, duplicate handling and independent first-pass checks.
        var maskedCenter:ImagePoint?
    }
    struct Report: Codable {
        var tracked=0
        var updated=0
        var uncertain=[Int]()
        var remapped=[Int:Int]() // raw detection -> game intersection, NOT labels
        var possibleBoardShift=false
        var scanSeconds=0.0
        var processingSeconds=0.0
        var scanned=false
    }
    private struct Proposal {let color:Occupancy;var shape:StoneFootprint;var first:Double;var last:Double;var count:Int
        var placement:ImagePoint?
        var placementCount=0
        mutating func observePlacement(_ center:ImagePoint?) {
            if let a=placement,let b=center,hypot(a.x-b.x,a.y-b.y)<=0.09 {
                placementCount += 1
            } else {
                placement=center
                placementCount=center == nil ? 0 : 1
            }
        }
    }
    private struct Disk {var shape:StoneFootprint;var sources:Set<Int>;let color:Occupancy;var confidence:Double
        var placements=[ImagePoint]()
    }
    private(set) var tracks=[Int:Track]()
    private var proposals=[Int:Proposal]()
    private var context=""
    private var shiftStarted:Double?
    private var lastFrame:Double?
    private var lastScan = -Double.infinity
    private(set) var report=Report()
    static let scanInterval=0.5

    // Keep the eligibility test and the motion test on the same limits.
    private static let minimumMotionTracks=4
    private static let anchorLifetime=2.0
    struct StationaryAnchorCheck {
        fileprivate let context:String
        fileprivate let expected:[Occupancy]
        fileprivate let sourceTime:Double
        fileprivate let sourceTracks:[Int:Track]
        fileprivate let referenceIdentity:UUID
        fileprivate let referenceGrid:BoardCalibration
        fileprivate let checkedAt:Double
        let isolated:Bool

        func samePosition(_ key:String,_ cells:[Occupancy],_ reference:GrayFrame,_ grid:BoardCalibration)->Bool {
            context==key && expected==cells && referenceIdentity==reference.patchIdentity && referenceGrid==grid
        }
    }

    func needsSafetyFits(at now:Double)->Bool {
        tracks.values.lazy.filter {now-$0.lastSeen<=Self.anchorLifetime}.prefix(Self.minimumMotionTracks).count
            == Self.minimumMotionTracks
    }

    // Current-frame motion evidence only. Refit every live dark-approved
    // anchor with the same optical fitter as recognition. Missing or weak
    // fits count against the quorum. Contradictions never qualify for continuity.
    func stationaryAnchors(frame:GrayFrame,reference:GrayFrame,grid:BoardCalibration,refGrid:BoardCalibration,
                           expected:[Occupancy],context key:String,at now:Double,
                           correction:Double,shift:BoardChroma?,after previous:StationaryAnchorCheck?=nil,
                           allowIsolated:((Int)->Bool)?=nil,fitRejected:(()->Void)?=nil,diagnostic:((String)->Void)?=nil)->StationaryAnchorCheck? {
        diagnostic?("anchor_context")
        guard let shift,key==context,let lastFrame,now>lastFrame,
              expected.count==grid.size*grid.size else {return nil}
        // Each successful optical check can establish continuity of checking
        // this same dark-approved snapshot. Track ages still come from the
        // original dark frames, and every anchor is fitted again below.
        let continued=previous.map {
            $0.context==key && $0.expected==expected && $0.sourceTime==lastFrame &&
            $0.sourceTracks==tracks && $0.referenceIdentity==reference.patchIdentity &&
            $0.referenceGrid==refGrid && now>$0.checkedAt && now-$0.checkedAt<=1
        } ?? false
        guard now-lastFrame<=1 || continued else {return nil}
        let anchors=tracks.values.filter {now-$0.lastSeen<=Self.anchorLifetime}
        guard anchors.count>=Self.minimumMotionTracks,
              anchors.allSatisfy({now>=$0.lastSeen && expected.indices.contains($0.point) &&
                                    expected[$0.point]==$0.color}) else {return nil}
        // Zero confidence identifies search seeds. They never enter a board
        // observation, the detector cache, or the saved position.
        let seeds=anchors.map {IntersectionReading(row:$0.point/grid.size,col:$0.point%grid.size,
                                                  occupancy:$0.color,confidence:0,delta:0)}
        let (fits,_)=StoneGeometry.independentFits(seeds,frame:frame,reference:reference,calibration:grid,
            referenceCalibration:refGrid,correction:correction,colorShift:shift)
        var isolated=false
        let stationary=Self.stationary(anchors:anchors,fits:fits,size:grid.size,diagnostic:diagnostic,
            allowIsolated:{ count in
                guard let prior=previous,!prior.isolated,prior.samePosition(key,expected,reference,refGrid),
                      now>prior.checkedAt,now<prior.checkedAt+CameraFrameTimestamp.safetyMaximumAge,
                      allowIsolated?(count)==true else {return false}
                isolated=true
                return true
            }) {
            StoneGeometry.refitTouchingAnchors(seeds,fits:fits,frame:frame,reference:reference,
                calibration:grid,referenceCalibration:refGrid,correction:correction,colorShift:shift)
        }
        guard stationary else {fitRejected?();return nil}
        return StationaryAnchorCheck(context:key,expected:expected,sourceTime:lastFrame,sourceTracks:tracks,
            referenceIdentity:reference.patchIdentity,referenceGrid:refGrid,checkedAt:now,isolated:isolated)
    }

    // Never retry a disagreement, a duplicate or a sparse set. Refit only
    // when enough independent anchors agree but coverage falls short.
    static func stationary(anchors:[Track],fits:[StoneFootprint?],size:Int,
                           diagnostic:((String)->Void)?=nil,
                           allowIsolated:((Int)->Bool)?=nil,
                           refit:(()->[StoneFootprint?])?=nil)->Bool {
        // A shortage may use separate fixed-edge evidence once. Check every
        // fit for disagreement before considering even three good matches.
        func shortage(_ n:Int)->Bool {
            guard n>=3,allowIsolated?(n)==true else {return false}
            diagnostic?("isolated_landmarks \(n)/\(anchors.count)")
            return true
        }
        guard let first=stationaryCount(anchors:anchors,fits:fits,size:size) else {
            diagnostic?("anchor_conflict");return false
        }
        let required=max(minimumMotionTracks,(anchors.count*7+9)/10)
        if first>=required {diagnostic?("anchors \(first)/\(anchors.count)");return true}
        guard first>=minimumMotionTracks,let refit else {
            diagnostic?("insufficient_anchors \(first)/\(anchors.count)");return shortage(first)
        }
        // Only weak slots are remeasured with neighbor masks. A first-pass
        // conflict already returned above and cannot be rescued by this path.
        guard let second=stationaryCount(anchors:anchors,fits:refit(),size:size,initial:fits) else {
            diagnostic?("refit_conflict");return false
        }
        diagnostic?("refit \(first)->\(second)/\(anchors.count)")
        return second>=required || shortage(second)
    }

    private static func stationaryCount(anchors:[Track],fits:[StoneFootprint?],size:Int,initial:[StoneFootprint?]?=nil)->Int? {
        guard anchors.count==fits.count,anchors.count>=minimumMotionTracks else {return nil}
        var stable=[ImagePoint]()
        for i in anchors.indices {
            let anchor=anchors[i],fit=fits[i]
            guard let fit,fit.quality>=0.90 else {continue}
            let p=fit.center
            var baseline=anchor.shape.center
            if let initial,(initial[i]?.quality ?? 0)<0.90,let masked=anchor.maskedCenter {
                baseline=masked
            }
            guard fit.row*size+fit.col==anchor.point,
                  hypot(p.x-baseline.x,p.y-baseline.y)<=0.09,
                  hypot(p.x-Double(fit.col),p.y-Double(fit.row))<=0.65,
                  !stable.contains(where:{hypot(p.x-$0.x,p.y-$0.y)<0.18}) else {return nil}
            stable.append(p)
        }
        return stable.count
    }

    // A displacement streak cannot continue without enough independent
    // anchors. Do not let an old streak bridge a heartbeat without fits.
    mutating func observeWithoutSafetyFits(context:String,now:Double) {
        reset()
        self.context=context
        lastFrame=now
    }

    /// Safety-only continuation: reuse dark-approved anchors with their
    /// original lastSeen limits and carry only the coherent-motion streak.
    /// Never transfer safety-derived tracks/proposals into game recognition.
    mutating func observeSafetyMovement(_ raw:BoardObservation,anchor:Self,
            expected:[Occupancy],context newContext:String,now:Double,valid:Bool)->Bool {
        let previousContext=context,previousShift=shiftStarted,previousFrame=lastFrame
        self=anchor
        if previousContext==newContext {
            shiftStarted=previousShift;lastFrame=previousFrame
        }
        _=observe(raw,expected:expected,context:newContext,now:now,valid:valid)
        let hazard=report.possibleBoardShift
        tracks=anchor.tracks;proposals=anchor.proposals;lastScan=anchor.lastScan
        return hazard
    }
    mutating func reset() {self=Self()}
    private func distance(_ a:ImagePoint,_ b:ImagePoint)->Double {hypot(a.x-b.x,a.y-b.y)}
    private func disks(_ observation:BoardObservation)->[Disk] {
        var result=[Disk]()
        // Merge two fits of the SAME physical disk, never two nearby stones.
        // Conflicting colors/outlines remain separate and block association.
        for (index,shape) in (observation.footprints+observation.placementFits).enumerated() {
            let p=shape.row*observation.size+shape.col
            guard observation.readings.indices.contains(p),shape.quality>=0.90,
                  shape.center.x.isFinite,shape.center.y.isFinite,
                  (-0.65...Double(observation.size)-0.35).contains(shape.center.x),
                  (-0.65...Double(observation.size)-0.35).contains(shape.center.y),
                  (0.30...0.65).contains(shape.radiusCol),(0.30...0.65).contains(shape.radiusRow),
                  observation.readings[p].confidence>=0.90,
                  observation.readings[p].occupancy.stone != nil,
                  !observation.manualPoints.contains(p) else {continue}
            let reading=observation.readings[p]
            if let i=result.firstIndex(where:{$0.color==reading.occupancy && distance($0.shape.center,shape.center)<0.18 &&
                abs($0.shape.radiusCol-shape.radiusCol)<0.12 && abs($0.shape.radiusRow-shape.radiusRow)<0.12}) {
                if index>=observation.footprints.count {result[i].placements.append(shape.center)}
                result[i].sources.insert(p)
                result[i].confidence=min(result[i].confidence,reading.confidence)
                if shape.quality>result[i].shape.quality {result[i].shape=shape}
            } else {result.append(Disk(shape:shape,sources:[p],color:reading.occupancy,confidence:reading.confidence,
                                      placements:index>=observation.footprints.count ? [shape.center] : []))}
        }
        return result
    }
    /// Each disk and each logical intersection must have exactly one plausible
    /// partner. Ambiguity is retained; a nearest-neighbor guess is insufficient.
    private func associations(_ disks:[Disk],expected:[Occupancy],size:Int,now:Double)->[Int:Int] {
        var byPoint=[Int:[Int]](),byDisk=[Int:[Int]]()
        for (d,disk) in disks.enumerated() {
            let row=Int(disk.shape.center.y.rounded()),col=Int(disk.shape.center.x.rounded())
            for r in max(0,row-1)...min(size-1,row+1) {
                for c in max(0,col-1)...min(size-1,col+1) {
                    let p=r*size+c
                    guard expected[p]==disk.color else {continue}
                    let logical=ImagePoint(x:Double(c),y:Double(r))
                    guard distance(logical,disk.shape.center)<=0.65 else {continue}
                    if let track=tracks[p],now-track.lastSeen<=Self.anchorLifetime {
                        guard distance(track.shape.center,disk.shape.center)<=0.40 else {continue}
                    } else {
                        guard disk.sources.contains(p),disk.shape.contains(logical,padding:-0.04) else {continue}
                    }
                    byPoint[p,default:[]].append(d);byDisk[d,default:[]].append(p)
                }
            }
        }
        var matches=[Int:Int]()
        for (p,ds) in byPoint where ds.count==1 && byDisk[ds[0]]?.count==1 {matches[p]=ds[0]}
        return matches
    }
    mutating func observe(_ raw:BoardObservation,expected:[Occupancy],context newContext:String,
                          now:Double,valid:Bool=true)->BoardObservation {
        let processingStart=ProcessInfo.processInfo.systemUptime
        report=Report()
        defer {report.processingSeconds=ProcessInfo.processInfo.systemUptime-processingStart}
        guard valid,!raw.lightingBlocked,expected.count==raw.size*raw.size,
              raw.readings.count==expected.count,raw.size>0,
              raw.readings.enumerated().allSatisfy({$0.element.row==$0.offset/raw.size && $0.element.col==$0.offset%raw.size}),
              now.isFinite else {reset();return raw}
        if context != newContext {reset();context=newContext}
        if let lastFrame {
            guard now>lastFrame else {return raw}
            if now-lastFrame>1 {tracks=[:];proposals=[:];shiftStarted=nil;lastScan = -Double.infinity}
        }
        lastFrame=now
        // Captures, undo, new games and color changes invalidate identities.
        tracks=tracks.filter{expected[$0.key]==$0.value.color}
        proposals=proposals.filter{expected[$0.key]==$0.value.color}
        let visible=disks(raw),matches=associations(visible,expected:expected,size:raw.size,now:now)
        var displacements=[ImagePoint]()
        for (p,d) in matches {
            if let track=tracks[p],now-track.lastSeen<=Self.anchorLifetime {
                let next=visible[d].shape.center
                displacements.append(.init(x:next.x-track.shape.center.x,y:next.y-track.shape.center.y))
            }
        }
        var coherentShift=false
        if displacements.count>=Self.minimumMotionTracks {
            let dx=displacements.map(\.x).sorted()[displacements.count/2]
            let dy=displacements.map(\.y).sorted()[displacements.count/2]
            coherentShift=hypot(dx,dy)>0.18 &&
                Double(displacements.filter{hypot($0.x-dx,$0.y-dy)<0.09}.count)/Double(displacements.count)>=0.7
        }
        if coherentShift {
            if shiftStarted == nil {shiftStarted=now}
            report.possibleBoardShift=now-shiftStarted!>=0.5
            proposals=[:];report.tracked=tracks.count;return raw
        }
        shiftStarted=nil
        if now-lastScan>=Self.scanInterval {
            let start=ProcessInfo.processInfo.systemUptime
            lastScan=now;report.scanned=true
            for p in expected.indices where expected[p].stone != nil {
                guard let d=matches[p] else {proposals[p]=nil;report.uncertain.append(p);continue}
                let shape=visible[d].shape
                // Large/unresolved displacement is visible as a warning. It
                // must not be assimilated repeatedly into an unbounded drift.
                let logical=ImagePoint(x:Double(p%raw.size),y:Double(p/raw.size))
                guard shape.contains(logical,padding:0.06) else {proposals[p]=nil;report.uncertain.append(p);continue}
                if var proposal=proposals[p],now-proposal.last<=1.1,distance(proposal.shape.center,shape.center)<=0.12 {
                    proposal.shape=shape;proposal.last=now;proposal.count += 1;proposals[p]=proposal
                } else {proposals[p]=Proposal(color:expected[p],shape:shape,first:now,last:now,count:1)}
                // A masked reference must belong to this one disk and point
                // and agree across three dark scans. Never learn from safety.
                let disk=visible[d]
                let placement=disk.sources==[p] && disk.placements.count==1 ? disk.placements.first : nil
                proposals[p]?.observePlacement(placement)
                if let proposal=proposals[p],proposal.count>=3,now-proposal.first>=1 {
                    tracks[p]=Track(point:p,color:expected[p],shape:shape,lastSeen:now,
                                    maskedCenter:proposal.placementCount>=3 ? placement : nil)
                    report.updated += 1
                }
            }
            report.scanSeconds=ProcessInfo.processInfo.systemUptime-start
        }
        report.tracked=tracks.count
        // Fresh geometry must independently match on EVERY delivered frame.
        // Stored shapes alone never supply occupancy or hide a captured stone.
        var readings=raw.readings,remapped=[Int:Int]()
        for (p,d) in matches {
            guard let track=tracks[p],now-track.lastSeen<=Self.anchorLifetime,
                  // Quarantine a duplicate immediately during a supported nudge;
                  // do not let it become a move while geometry earns three views.
                  distance(track.shape.center,visible[d].shape.center)<=0.40,
                  visible[d].shape.contains(.init(x:Double(p%raw.size),y:Double(p/raw.size)),padding:0.06),
                  !raw.manualPoints.contains(p) else {continue}
            let aliases=visible[d].sources.filter{$0 != p}
            guard !aliases.isEmpty,
                  aliases.allSatisfy({expected[$0] == .empty && !raw.manualPoints.contains($0)}),
                  raw.readings[p].occupancy == .uncertain || raw.readings[p].occupancy==expected[p],
                  !visible.enumerated().contains(where:{$0.offset != d && !$0.element.sources.isDisjoint(with:visible[d].sources.union([p]))}) else {continue}
            readings[p] = .init(row:p/raw.size,col:p%raw.size,occupancy:expected[p],confidence:visible[d].confidence,delta:raw.readings[p].delta)
            for alias in aliases {
                // No positive empty evidence: suppress a duplicate as UNKNOWN,
                // never train an empty label from the historical expectation.
                readings[alias] = .init(row:alias/raw.size,col:alias%raw.size,occupancy:.uncertain,confidence:0,delta:raw.readings[alias].delta)
                remapped[alias]=p
            }
        }
        report.remapped=remapped
        guard !remapped.isEmpty else {return raw}
        // Preserve same-image provenance. Reading replacement and reassignment
        // invalidate only receipts whose original pixel claim no longer applies.
        var interpreted=raw
        interpreted.readings=readings
        interpreted.trackedAssignments=remapped
        return interpreted
    }
}
