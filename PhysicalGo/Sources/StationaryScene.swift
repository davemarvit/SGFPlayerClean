import Foundation

/// Scoped to one immutable lit scene. Never carries over to a new camera,
/// target or reference. A late sample spends its own age before publication.
final class StationaryAlignmentWindow: @unchecked Sendable {
    enum Outcome:Equatable {case unchanged, pending, shifted, expired, rejected}
    private let lock=NSLock()
    private var confirmed:Double
    private var next:Double
    private var newest:Double
    private var stopped:Outcome?
    init(reference:Double) {
        confirmed=reference
        newest=reference
        next=reference+5
    }
    // Always process affirmative displacement, including out-of-order results.
    // A missed check keeps its old expiry. Never revive a retired scene.
    func observe(capture:Double,now:Double,aligned:Bool?)->Outcome {
        lock.lock();defer {lock.unlock()}
        if let stopped {return stopped}
        guard capture.isFinite,now.isFinite,capture<=now else {return .rejected}
        if aligned==false {stopped = .shifted;return .shifted}
        if now>=confirmed+30 {stopped = .expired;return .expired}
        guard capture>newest else {return aligned==true ? .unchanged:.pending}
        newest=capture
        if capture>=next {
            next=capture+5
            if aligned==true {confirmed=capture}
        }
        return aligned==nil ? .pending:.unchanged
    }
}

/// Fixed observation of an already registered board. No occupancy labels,
/// rolling reference, permission lifetime or authority to steer a new target.
struct StationaryScene {
    final class Request {
        // Per-exposure binding shared by analysis and publication. Never
        // mutate an installed template. Only the serial primary worker can
        // resolve a pending binding, once, before any pixel analysis.
        private(set) var scene:StationaryScene?
        private var pending:(()->StationaryScene?)?
        init(scene:StationaryScene?,pending:(()->StationaryScene?)?=nil) {
            self.scene=scene
            self.pending=scene==nil ? pending:nil
        }
        func resolveForAnalysis() {
            guard let pending else {return}
            self.pending=nil
            scene=pending()
        }
    }
    struct Reading {
        let peak:Double
        let mean:Double
        let rim:StationaryRim.Measurement?
        let reason:String
        var stable:Bool {reason=="stationary_scene"}
        var directScore:StationaryPixels.Difference?
        // Geometry may be sound even if the appearance comparison failed.
        // Only the direct path can supply a bounded exterior explanation.
        var reviewAppearance:Bool {reason=="scene_change" && directScore != nil}
        var traceMetrics:[String:Double] {
            var result:[String:Double]=["peak":peak,"mean":mean,"maximumPixels":rim?.maximumPixels ?? -1,
                "residualCells":rim?.residualCells ?? -1,"sides":Double(rim?.sides ?? 0)]
            if let d=directScore {
                result["boardMean"]=d.boardMean
                result["perimeterBoardPeak"]=d.boardPeak
                result["woodSamples"]=d.woodSamples.map(Double.init)
                result["unresolvedTile"]=d.edges?.unresolvedTile.map(Double.init)
                for (name,window) in [("localVeto",d.veto),("excluded",d.outside),("perimeter",d.perimeter)] {
                    if let w=window {
                        result[name+"X"]=Double(w.x);result[name+"Y"]=Double(w.y)
                        result[name+"Side"]=Double(w.side);result[name+"Mean"]=w.mean
                    }
                }
            }
            return result
        }
    }
    let grid:BoardCalibration
    let epoch:UUID
    let frameID:UInt64
    let captured:Double
    let revision:Int
    let sequence:Int?
    private let image:GrayFrame
    private let direct:(StationaryPixels,StationaryRim)?
    // Only needed on a missed pose. Compare against the fixed board, never
    // a previously delayed exposure or a rolling outline background.
    func intactForVisionWait(_ current:StationaryPixels,boundary:HandBoardBoundary)->Bool {
        guard let (base,_)=direct,let a=base.departureStrip(grid,boundary),
              let b=current.departureStrip(grid,boundary) else {return false}
        return !b.broken(since:a)
    }
    var supportsDirect:Bool {direct != nil}
    private let referenceSides:Int
    private let alignmentWindow:StationaryAlignmentWindow
    private let rim:StationaryRim
    private let centers:[Int]
    private let footprint:StationaryPixels.Footprint?
    // Fixed 1080p installation. This tolerance applies only to a held cue.
    // Reacquisition and the next point use the normal alignment checks.
    private static let holdLimitPixels=1.5

    init?(image:GrayFrame,grid:BoardCalibration,epoch:UUID,frameID:UInt64,captured:Double,revision:Int,sequence:Int?) {
        guard captured.isFinite,captured>=0,let rim=StationaryRim(reference:image,grid:grid),
              let check=rim.measure(image),check.maximumPixels<=0.5,check.residualCells<=0.025 else {return nil}
        // Keep all the wood, plus a margin beyond the physical perimeter.
        // A change in the room outside this region has no placement meaning.
        let cols=(image.width+15)/16
        var inside=[Int]()
        for y in 0..<(image.height/16) {
            for x in 0..<(image.width/16) {
                let center=ImagePoint(x:Double(x*16+8)/Double(image.width-1),
                                      y:Double(y*16+8)/Double(image.height-1))
                guard let spot=grid.gridPoint(for:center) else {return nil}
                if (-1.25...19.25).contains(spot.x),(-1.25...19.25).contains(spot.y) {
                    inside.append(y*cols+x)
                }
            }
        }
        guard !inside.isEmpty else {return nil}
        centers=inside
        // Acquisition and dark observation keep the original full view.
        // The coarse footprint alone cannot separate the room from the wood.
        footprint=sequence != nil && image.width==1920 && image.height==1080
            ? StationaryPixels.Footprint(centers:inside):nil
        // Anchor both ends of a direct comparison to the same luminance
        // scale, without converting the full reference a second time.
        if sequence != nil,let source=image.cameraSource,let pixels=StationaryPixels(source),
           let profile=StationaryRim(reference:pixels,grid:grid),
           let check=profile.measure(pixels),check.maximumPixels<=0.5,check.residualCells<=0.025 {
            direct=(pixels,profile)
            referenceSides=check.sides
        } else {direct=nil;referenceSides=check.sides}
        alignmentWindow=StationaryAlignmentWindow(reference:captured)
        self.grid=grid;self.epoch=epoch;self.frameID=frameID;self.captured=captured
        self.revision=revision;self.sequence=sequence;self.image=image;self.rim=rim
    }

    func entryEvidence(_ current:StationaryPixels,boundary:HandBoardBoundary)->StationaryPixels.EntryEvidence? {
        guard sequence != nil,let (base,_)=direct else {return nil}
        return current.entryEvidence(from:base,grid:grid,boundary:boundary)
    }

    // No new reference or second exposure. A compact component must retain
    // local structure in the same camera coordinates as the verified cue.
    func checkOutline(_ current:StationaryPixels,frame:HandOutlineFrame,indices:[Int],darkEdge:Bool=false)->String? {
        guard let (base,_)=direct,sequence != nil,frame.cells==grid.size,
              !indices.isEmpty,indices.count<=64 else {return "scope"}
        var centers=[Int](),inside=[Int]()
        for i in indices {
            let (x,y)=frame.grid(i)
            let p=grid.point(col:x,row:y)
            guard p.x.isFinite,p.y.isFinite,(0...1).contains(p.x),(0...1).contains(p.y) else {return "projection"}
            let column=Int((p.x*Double(current.width-1)).rounded())
            let row=Int((p.y*Double(current.height-1)).rounded())
            let center=row*current.width+column
            centers.append(center)
            if frame.boundary?.contains(x:x,y:y)==true {inside.append(center)}
        }
        if darkEdge {
            guard centers.count==inside.count else {return "boundary"}
            return current.darkEdgeDetail(from:base,centers:centers)
        }
        return current.outlineDetail(from:base,centers:centers,inside:inside)
    }

    // Brightness is a search cue. A patch with few original edges has
    // not by itself lost any detail. Require an independent current view
    // of the board and keep every positive contour and loss veto.
    func stationaryVariation(_ verdict:Reading,_ current:StationaryPixels,boundary:HandBoardBoundary)->String {
        guard sequence != nil,let (base,_)=direct,verdict.reviewAppearance,
              let score=verdict.directScore,score.woodSamples != nil,
              let raw=score.edges,raw.reference>=40,
              ["variation_review","sparse","exterior_review"].contains(raw.reason),
              let rim=verdict.rim,rim.maximumPixels<=Self.holdLimitPixels,rim.residualCells<=0.025,
              let entry=entryEvidence(current,boundary:boundary) else {return "ineligible"}
        if entry.clear && intactForVisionWait(current,boundary:boundary) {return "structure_intact"}
        // Actual lost edges are decisive. A flood that hit the pixel budget
        // or a color run across the rim is only a candidate crossing. Look
        // for the crossing again after removing broad common brightness.
        guard entry.clear || entry.reason=="extent" else {return entry.reason}
        let p=StationaryPixels.Perimeter(grid:grid,boundary:boundary)
        guard let comparison=current.lightComparison(from:base,perimeter:p) else {return "strip"}
        let residual=comparison.difference(base,centers:centers,footprint:footprint,perimeter:p,registered:true)
        guard residual.woodSamples != nil,!residual.changed ||
              ["variation_review","sparse","exterior_review"].contains(residual.edges?.reason ?? "") else {
            return residual.edges?.reason ?? "changed"
        }
        guard let crossing=entryEvidence(comparison,boundary:boundary),crossing.clear else {return "entry"}
        guard intactForVisionWait(comparison,boundary:boundary) else {return "strip"}
        return "no_crossing"
    }

    // The raw contour still proposes darkness. Check it against the
    // original geometry, including tiles no longer selected after removing
    // common brightness. Never replace the actual capture or fit a new pose.
    func contourEvidence(_ verdict:Reading,_ current:StationaryPixels,boundary:HandBoardBoundary)->String {
        guard sequence != nil,let (base,_)=direct,verdict.reviewAppearance,
              let score=verdict.directScore,score.woodSamples != nil,
              let raw=score.edges,raw.reason=="contour",raw.reference>=40,
              let search=raw.contourSearch,!search.seeds.isEmpty,
              ["visible","exterior_review","sparse"].contains(search.prior),
              let rim=verdict.rim,rim.maximumPixels<=Self.holdLimitPixels,rim.residualCells<=0.025,
              entryEvidence(current,boundary:boundary)?.clear==true,
              intactForVisionWait(current,boundary:boundary) else {return "unverified_structure"}
        let p=StationaryPixels.Perimeter(grid:grid,boundary:boundary)
        guard let comparison=current.lightComparison(from:base,perimeter:p),
              let rows=current.spans(p)?.rows else {return "missing_comparison"}
        guard comparison.connectedChange(from:base,grid:grid,rows:rows,seeds:search.seeds)==nil
              else {return "persistent_contour"}
        let residual=comparison.difference(base,centers:centers,footprint:footprint,perimeter:p,registered:true)
        guard residual.woodSamples != nil,!residual.changed ||
              ["variation_review","sparse","exterior_review"].contains(residual.edges?.reason ?? ""),
              entryEvidence(comparison,boundary:boundary)?.clear==true,
              intactForVisionWait(comparison,boundary:boundary) else {return "residual_change"}
        return "no_structural_change"
    }

    // A changing reflection inside an unmoved dark stone can create or
    // erase a complete contour. Require localization of ALL the evidence,
    // plus independent agreement of the stone silhouette in every octant.
    // Never infer occupancy or grant illumination from this measurement.
    func remoteEdgeEvidence(_ verdict:Reading,_ current:StationaryPixels,boundary:HandBoardBoundary,
                            target:PhysicalGuidanceContract.Target)->String {
        guard let sequence,let (base,_)=direct,verdict.reviewAppearance,
              target.source=="ai",target.purpose==nil,target.size==grid.size,
              (0..<grid.size).contains(target.col),(0..<grid.size).contains(target.row),
              let score=verdict.directScore,score.woodSamples != nil,
              let raw=score.edges,raw.reference>=40,!raw.unresolvedLoss,
              raw.reason=="loss" || raw.reason=="contour",
              let rim=verdict.rim,rim.maximumPixels<=Self.holdLimitPixels,rim.residualCells<=0.025,
              entryEvidence(current,boundary:boundary)?.clear==true,
              intactForVisionWait(current,boundary:boundary),
              let rows=current.spans(.init(grid:grid,boundary:boundary))?.rows else {return "unverified_structure"}
        let prior=raw.contourSearch?.prior ?? raw.reason
        guard ["visible","sparse","exterior_review","loss"].contains(prior),
              prior != "loss" || !raw.lossSites.isEmpty else {return "unresolved_edges"}
        let w=current.width,h=current.height
        var sites=raw.lossSites,rays=0,peak=0.0,distance=0.0
        var finding="unlocalized_change"
        defer {
            PhysicalLatencyTrace.shared?.record("stationary_edge_review",
                fields:["sequence":String(sequence),"anchor":String(frameID),"cause":raw.reason,"finding":finding],
                metrics:["lossSites":Double(raw.lossSites.count),"sites":Double(sites.count),
                         "distanceCells":distance,"matchedRays":Double(rays),"peakMatchedPixels":peak])
        }
        if raw.reason=="contour" {
            guard let search=raw.contourSearch,!search.seeds.isEmpty,
                  current.connectedChange(from:base,grid:grid,rows:rows,seeds:search.seeds,
                    acceptInterior:{ component in
                        sites.formUnion(component)
                        return sites.count<=512
                    })==nil else {return finding}
        }
        func position(_ i:Int)->ImagePoint? {
            grid.gridPoint(for:.init(x:Double(i%w)/Double(w-1),y:Double(i/w)/Double(h-1)))
        }
        guard let first=sites.min(),let q=position(first) else {return finding}
        let x=q.x.rounded(),y=q.y.rounded()
        distance=hypot(x-Double(target.col),y-Double(target.row))
        guard x>=0,y>=0,x<Double(grid.size),y<Double(grid.size),distance>=2 else {return finding}
        // A changed site must lie inside one dark object in both images.
        // Do not excuse another region, the outer edge, or a bright cover.
        for i in sites {
            guard let p=position(i),hypot(p.x-x,p.y-y)<=0.43,
                  max(base[i],current[i])<=128 else {return finding}
        }
        finding="silhouette_changed"
        // Project in grid space so the ring follows perspective. Look for
        // the outward step to wood after a dark band. A printed grid line
        // may obscure one or two rays, but never an entire sector.
        for octant in 0..<8 {
            let before=rays
            for ray in 0..<8 {
                let angle=(Double(8*octant+ray)+0.5)*Double.pi/32
                let u=cos(angle),v=sin(angle)
                var a:Int?,b:Int?,darkA=0,darkB=0
                for k in 22...75 {
                    let r=Double(k)/100
                    let p=grid.point(col:x+u*r,row:y+v*r)
                    guard (0...1).contains(p.x),(0...1).contains(p.y) else {return finding}
                    let px=Int((p.x*Double(w-1)).rounded()),py=Int((p.y*Double(h-1)).rounded())
                    guard rows[py].contains(px) else {return finding}
                    let i=py*w+px
                    if base[i]<=56 {darkA=k}
                    if current[i]<=56 {darkB=k}
                    if k>=30 {
                        if a==nil,k-darkA<=8,base[i]>=96 {a=i}
                        if b==nil,k-darkB<=8,current[i]>=96 {b=i}
                    }
                    if a != nil && b != nil {break}
                }
                guard let a,let b else {continue}
                let delta=hypot(Double(a%w-b%w),Double(a/w-b/w))
                if delta<=2.25 {rays+=1;peak=max(peak,delta)}
            }
            guard rays-before>=6 else {return finding}
        }
        guard rays>=58 else {return finding}
        finding="remote_structure_intact"
        return finding
    }

    func inspect(_ current:StationaryPixels,boundary:HandBoardBoundary?=nil,heldCapture:Double?=nil)->Reading? {
        guard let (base,profile)=direct else {return nil}
        let perimeter=sequence == nil ? nil:boundary.map {StationaryPixels.Perimeter(grid:grid,boundary:$0)}
        // A current displacement veto runs on every frame. Only scheduled
        // comparisons refresh the alignment window. A missing rim alone
        // cannot explain any independent change in the wooden surface.
        let edge=profile.measure(current)
        // Only an independently registered stationary pair may exclude
        // the room. Neither a color mask nor a quiet scene proves alignment.
        let measured=edge.map { $0.maximumPixels<=Self.holdLimitPixels && $0.residualCells<=0.025 }
        let score=current.difference(base,centers:centers,footprint:footprint,perimeter:perimeter,
                                     registered:measured==true)
        var value=reading(peak:score.peak,mean:score.mean,changed:score.changed,edge:edge)
        if let stamp=heldCapture,sequence != nil,stamp>captured {
            // A full confirmation requires the original extent of rim
            // support. The motion check still needs both axes on every view.
            // Losing one redundant side need not invalidate either axis.
            let full:Bool? = measured==true && (edge?.sides ?? 0)<referenceSides ? nil:measured
            let result=alignmentWindow.observe(capture:stamp,now:ProcessInfo.processInfo.systemUptime,
                aligned:full)
            switch result {
            case .shifted:
                if measured != false {return nil}
            case .rejected: return nil
            case .expired:
                value=Reading(peak:score.peak,mean:score.mean,rim:edge,reason:"alignment_expired")
            case .pending:
                // Keep every independent scene, hand, visibility and spot
                // check in force. A missing axis still yields rim_missing.
                break
            case .unchanged: break
            }
        }
        value.directScore=score
        return value
    }

    // Opt in only for an attended diagnostic run. Consume the slot once
    // per sequence, twice per process, including on write failure. Never encode or wait here.
    private static let saveIncident=ProcessInfo.processInfo.environment["PHYSICAL_GO_SCENE_INCIDENT"]=="1"
    private static let incidentLock=NSLock()
    private static var incidents=Set<Int>()
    private static func claimIncident(_ sequence:Int)->Bool {
        guard incidentLock.try() else {return false}
        defer {incidentLock.unlock()}
        return incidents.count<2 && incidents.insert(sequence).inserted
    }
    struct Incident:Codable {
        let format:String
        let referenceID:UInt64,referenceTime:Double,sequence:Int
        let current:PhysicalLaserFrameBroker.Frame
        let grid:BoardCalibration,boundary:HandBoardBoundary
        let reason:String,metrics:[String:Double]
        let referencePixels:Data,currentPixels:Data
    }
    func recordIncident(_ reading:Reading,_ pixels:StationaryPixels,
                        capture:PhysicalLaserFrameBroker.Frame,boundary:HandBoardBoundary) {
        guard Self.saveIncident,!reading.stable,let sequence,let (base,_)=direct,
              capture.streamEpoch==epoch,capture.frameID>frameID,
              Self.claimIncident(sequence) else {return}
        DispatchQueue.global(qos:.utility).async {
            let file="ScenePair-\(epoch.uuidString)-\(sequence)-\(frameID)-\(capture.frameID).plist"
            let directory=CaptureFolders.root.appendingPathComponent("Calibration",isDirectory:true)
            do {
                try CaptureFolders.prepareDirectory(directory)
                let pair=Incident(format:"BGRA8-1920x1080",referenceID:frameID,referenceTime:captured,
                    sequence:sequence,current:capture,grid:grid,boundary:boundary,reason:reading.reason,
                    metrics:reading.traceMetrics,referencePixels:base.diagnosticBytes(),currentPixels:pixels.diagnosticBytes())
                let encoder=PropertyListEncoder()
                encoder.outputFormat = .binary
                try encoder.encode(pair).write(to:directory.appendingPathComponent(file),options:.withoutOverwriting)
                PhysicalLatencyTrace.shared?.record("scene_incident_saved",fields:["file":file],metrics:[:])
            } catch {
                PhysicalLatencyTrace.shared?.record("scene_incident_failed",fields:["file":file],metrics:[:])
            }
        }
    }

    func inspect(_ current:GrayFrame)->Reading? {
        guard let score=CameraTileDifference.compare(current:.init(pixels:current.pixels,width:current.width,height:current.height),
            previous:nil,reference:.init(pixels:image.pixels,width:image.width,height:image.height)).reference else {return nil}
        // One edge can fluctuate strongly. Require spatial support in
        // board coordinates. Hand, lighting and dot checks stay independent.
        let columns=(current.width+15)/16
        let sums=score.tileSums
        var changed=false,total=0
        for i in centers {
            total+=Int(sums[i])
            guard i%columns>0,i>columns else {continue}
            if score.peakTileMean>36 {
                let top=Int(sums[i-columns-1])+Int(sums[i-columns])
                let bottom=Int(sums[i-1])+Int(sums[i])
                if top+bottom>36*1024 {changed=true;break}
            }
            if score.peakTileMean>18,i%columns>=3,i>=columns*3+3 {
                var area=0
                for row in 0..<4 {
                    let end=i-row*columns
                    area+=Int(sums[end])+Int(sums[end-1])+Int(sums[end-2])+Int(sums[end-3])
                }
                if area>18*4096 {changed=true;break}
            }
        }
        if total>8*256*centers.count {changed=true}
        return reading(peak:score.peakTileMean,mean:score.mean,changed:changed,edge:rim.measure(current))
    }
    private func reading(peak:Double,mean:Double,changed:Bool,edge:StationaryRim.Measurement?)->Reading {
        let reason:String
        if let edge {
            if edge.residualCells>0.025 {reason="rim_disagreement"}
            else if edge.maximumPixels>Self.holdLimitPixels {reason="rim_movement"}
            else {reason=changed ? "scene_change":"stationary_scene"}
        } else {reason="rim_missing"}
        return Reading(peak:peak,mean:mean,rim:edge,reason:reason)
    }
}
