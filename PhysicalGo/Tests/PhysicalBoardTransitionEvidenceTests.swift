// Pure controller reconciliation tests. Synthetic observations are not pixel
// replays, current camera evidence, or temporal/laser clearance authority.
import Foundation

@main struct PhysicalBoardTransitionEvidenceTests {
    static func main() {
        var checks=0
        func check(_ value:Bool,_ message:String) {precondition(value,message);checks+=1}
        typealias Policy=PhysicalBoardTransitionEvidence
        func frame(_ cells:[String],size:Int=9)->BoardObservation {
            BoardObservation(readings:cells.enumerated().map{.init(row:$0.offset/size,col:$0.offset%size,
                occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)},size:size,capturedAt:100,handObstructed:false)
        }
        func reading(_ o:inout BoardObservation,_ p:Int,_ value:Occupancy,_ confidence:Double) {
            o.readings[p] = .init(row:p/o.size,col:p%o.size,occupancy:value,confidence:confidence,delta:0)
        }
        func shape(_ p:Int,size:Int=9,dx:Double=0,dy:Double=0,quality:Double=0.99)->StoneFootprint {
            .init(row:p/size,col:p%size,center:.init(x:Double(p%size)+dx,y:Double(p/size)+dy),radiusCol:0.44,radiusRow:0.44,quality:quality)
        }
        do {
            // D3 beside C3 and the edge case B3 beside A3, in all orientations.
            // Leave one cell of wood outside the grid for the perimeter checks.
            let grid=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            let clipped=BoardCalibration(size:9,corners:[.init(x:0,y:0),.init(x:1,y:0),
                .init(x:1,y:1),.init(x:0,y:1)])!
            func uniform(_ value:UInt8)->GrayFrame {
                GrayFrame(width:401,height:401,pixels:Array(repeating:value,count:401*401))
            }
            // A capture and reply with one weak, unchanged diagonal vacancy.
            // The target outline is centered but below the unique-fit cutoff.
            func printedBoard(_ variant:String)->GrayFrame {
                var pixels=[UInt8](repeating:165,count:401*401)
                for y in 180...220 {for x in 180...220 {
                    if abs(x-200)<=1 || (variant != "oneRail" && abs(y-200)<=1) {
                        pixels[y*401+x]=55
                    }
                }}
                let color:[UInt8]=variant=="neutral" ? [165,165,165,255]:[198,165,103,255]
                return GrayFrame(width:401,height:401,pixels:pixels,
                    colorBytes:Array(repeating:color,count:pixels.count).flatMap{$0})
            }
            let printed=printedBoard("both")
            for (p,prisoner,reply) in [(30,29,48),(50,51,32)] {
                let q=40
                for variant in ["visible","oneRail","neutral","wrongFrame","noImage","hand","light",
                                "white","black","uncertain","covered","manual","alias","quarantine",
                                "object","changed","missingFit","wrongColor","prisoner","noHistory"] {
                    let image=["oneRail","neutral"].contains(variant) ? printedBoard(variant):printed
                    var prior=Array(repeating:"empty",count:81)
                    prior[prisoner]="white"
                    var expected=prior
                    expected[prisoner]="empty";expected[p]="black"
                    var o=frame(expected)
                    o.footprints=[shape(reply),shape(p,dx:0.08,quality:0.91)]
                    o.evidenceFrameID=variant=="wrongFrame" ? UUID():image.patchIdentity
                    reading(&o,reply,.white,1)
                    reading(&o,q,Occupancy(rawValue:variant) ?? .empty,0.75)
                    var changes=Policy.AppearanceComparison()
                    switch variant {
                    case "hand":o.handObstructed=true
                    case "light":o.lightingBlocked=true
                    case "covered":o.coveredGridPoints.insert(q)
                    case "manual":o.manualPoints.insert(q)
                    case "alias":o.trackedAssignments[q]=q+1
                    case "object":o.placementFits.append(shape(q))
                    case "changed":changes.possibleChanges.insert(q)
                    case "missingFit":o.footprints.removeLast()
                    case "wrongColor":reading(&o,p,.white,1)
                    default:break
                    }
                    let result=Policy.reconcile(observation:o,expected:expected,accepted:variant=="noHistory" ? nil:prior,
                        pendingPoint:p,expectedPlacementColor:.black,quarantined:variant=="quarantine" ? [q]:[],
                        appearance:changes,placementImage:variant=="noImage" ? nil:(image,grid),
                        prisonerPoints:variant=="prisoner" ? [prisoner,q]:[prisoner],earlyReplyColor:.white)
                    let resolved=result.freshEmptyPlacementNeighbors[p]==[q] && result.freshPoints.contains(p) &&
                        result.freshPoints.contains(prisoner) && result.earlyReplyPoints==[reply] &&
                        result.values[q]=="empty" && result.unresolvedPoints.isEmpty
                    check(resolved == (variant=="visible"),"Pending capture vacancy: "+variant)
                }
            }
            let wood=HistoryAppearancePatch.sample(uniform(165),grid,40)!
            for color:Occupancy in [.black,.white] {
                let current=uniform(color == .black ? 30:240)
                let after=HistoryAppearancePatch.sample(current,grid,40)!
                check(wood.hasCoherentChange(to:after,toward:color),"Signed stone change")
                check(!wood.hasCoherentChange(to:after,toward:color == .white ? .black:.white),"Wrong turn")
                let shift=HistoryAppearancePatch.surroundingBrightnessShift(previous:uniform(165),previousGrid:grid,
                    current:current,currentGrid:grid,point:40)
                check(!wood.hasCoherentChange(to:after,surroundingShift:shift,toward:color),"Shared illumination")
                let delta=HistoryAppearancePatch.localChange(previous:uniform(165),previousGrid:grid,
                    current:current,currentGrid:grid,point:40,color:color)
                check(delta?.dominant==false,"Whole-board change cannot nominate a move")
            }
            // B2 beside the weak A3 crossing. Rotate the edge normal independently
            // of the move. Also test both directions along the same diagonal.
            for (q,p) in [(4,12),(4,14),(76,66),(76,68),(36,28),(36,46),(44,34),(44,52),
                          (4,13),(76,67),(36,37),(44,43),(40,30),(40,32),(40,48),(40,50),
                          (40,31),(40,39),(40,41),(40,49)] {
                let prior=Array(repeating:"empty",count:81)
                let edge=q != 40
                let x=q%9,y=q/9
                let dx=p%9-x,dy=p/9-y
                let nx=edge ? (x==0 ? 1 : (x==8 ? -1 : 0)) : (dy==0 ? dx:0)
                let ny=edge ? (y==0 ? 1 : (y==8 ? -1 : 0)) : dy
                for color:Occupancy in [.white,.black] {
                    for pending in [false,true] {
                        let cases = ["visible","second","covered","hand","light","wrongColor","changed",
                                     "alias","manual","quarantine","noImage","capture","unknownPrior",
                                     "booked","contradiction","rival","opposite","obscured","missingInk",
                                     "weakLabel","weakContrast","blankTarget","missingFit","poorFit",
                                     "halfway","otherWeak","otherChange","duplicate","overlap","moved",
                                     "matchedEmpty","coveredTarget","wrongBody","changedTarget","exterior",
                                     "disk","diskWeakFit","diskLowConfidence","diskWrongTurn","diskWrongBody",
                                     "diskSplit","diskShadow","diskStrip","diskHalfway","diskSmall","diskMatched",
                                     "diskSecond","diskHand","diskAlias","diskHidden","diskRival","diskOtherWeak",
                                     "diskDominant","diskTie","diskNoAnchor","diskNoChange","diskUnchanged"]
                        for kind in cases {
                            var expected=prior
                            if pending {expected[p]=color.rawValue}
                            var o=frame(expected)
                            let other:Occupancy=color == .white ? .black:.white
                            let bodyCase=kind.hasPrefix("disk")
                            let useHistory=["diskDominant","diskTie","diskNoAnchor","diskNoChange",
                                            "diskUnchanged","diskStrip"].contains(kind)
                            let delta:Double=kind=="weakContrast" ? 0.04:0.22
                            o.readings[p] = .init(row:p/9,col:p%9,occupancy:kind=="wrongColor" ? other:color,
                                confidence:kind=="weakLabel" || kind=="diskLowConfidence" ? 0.88:0.9375,delta:color == .white ? delta : -delta)
                            o.readings[q] = .init(row:y,col:x,occupancy:.uncertain,confidence:0.63,
                                delta:kind=="moved" ? 0.25 : -0.012)
                            let shift=kind=="halfway" ? 0.50:0.32
                            o.footprints=[shape(p,dx:-Double(nx)*shift,dy:-Double(ny)*shift,
                                                quality:kind=="poorFit" ? 0.83:0.91)]
                            var changes=Policy.AppearanceComparison()
                            var occupied:Set<Int>=color == .white && !pending ? [p]:[]
                            var baseline=prior
                            if bodyCase {o.footprints=[]}
                            if useHistory && kind != "diskNoChange" {changes.stoneChanges=[p]}
                            switch kind {
                            case "diskWeakFit":o.footprints=[shape(p,quality:0.81)]
                            case "diskSplit":o.footprints=[shape(p,dx:0.5)]
                            case "diskMatched":changes.matchedEmpty=[p]
                            case "diskSecond":reading(&o,0,color,1)
                            case "diskHand":o.handObstructed=true
                            case "diskAlias":o.trackedAssignments=[p:q]
                            case "diskRival":reading(&o,q,other,1)
                            case "diskOtherWeak":reading(&o,p+1 == q ? p-1:p+1,.uncertain,0)

                            case "hand":o.handObstructed=true
                            case "light":o.lightingBlocked=true
                            case "manual":o.manualPoints=[q]
                            case "alias":o.trackedAssignments=[p:q]
                            case "covered":o.coveredGridPoints=[q]
                            case "coveredTarget":o.coveredGridPoints=[p]
                            case "matchedEmpty":changes.matchedEmpty=[p]
                            case "changedTarget":changes.possibleChanges=[p]
                            case "second":o.footprints.append(shape(q))
                            case "rival":reading(&o,q,color,1)
                            case "opposite":reading(&o,q,other,1)
                            case "changed":changes.possibleChanges=[q]
                            case "otherChange":reading(&o,0,color,1)
                            case "otherWeak":reading(&o,p+1 == q ? p-1:p+1,.uncertain,0)
                            case "contradiction":occupied.insert(q)
                            case "booked":baseline[q]="black"
                            case "missingFit":o.footprints=[]
                            case "duplicate":o.footprints.append(shape(p))
                            case "overlap":o.footprints.append(shape(q,dx:Double(dx),dy:Double(dy)))
                            default:break
                            }
                            var pixels=Array(repeating:UInt8(174),count:401*401)
                            for j in -15...15 {
                                for i in -15...15 {
                                    let ink = i==0 || j==0
                                    let k=((y+1)*40+j)*401+(x+1)*40+i
                                    if ink && kind != "missingInk" && (!edge || i*nx+j*ny>=0) {pixels[k]=132}
                                    if kind=="obscured" || kind=="diskHidden" {pixels[k]=color == .black ? 238:23}
                                    if kind=="exterior" && (!edge || i*nx+j*ny < -6) {pixels[k]=29}
                                    if kind != "blankTarget" && !bodyCase {
                                        pixels[k+dy*40*401+dx*40]=(kind=="wrongBody" ? other:color) == .white ? 240:30
                                    }
                                }
                            }
                            let before=GrayFrame(width:401,height:401,pixels:pixels)
                            if bodyCase {
                                // A complete camera disk with no outline metadata. For
                                // history cases obscure the rim on both sides of one
                                // axis. Only a distinct change can then locate it.
                                let target=(p/9+1)*40*401+(p%9+1)*40
                                let tone:UInt8=(kind=="diskWrongBody" ? other:color) == .white ? 240:30
                                for j in -29...29 {
                                    for i in -29...29 {
                                        let x=i-(kind=="diskHalfway" ? 18:0)
                                        let r2=x*x+j*j
                                        let radius=kind=="diskSmall" ? 10:20
                                        let paint=kind=="diskStrip" ? abs(j)<=10 :
                                            (kind=="diskShadow" || r2<=radius*radius ||
                                             (useHistory && abs(j)<=20 && abs(i)>=14))
                                        if paint {
                                            pixels[target+j*401+i]=tone
                                            if kind=="diskTie" {pixels[40*401+40+j*401+i]=tone}
                                        }
                                    }
                                }
                            }
                            let image=GrayFrame(width:401,height:401,pixels:pixels)
                            let result=Policy.reconcile(observation:o,expected:expected,
                                accepted:kind=="unknownPrior" ? nil:baseline,pendingPoint:pending ? p:nil,
                                expectedPlacementColor:kind=="diskWrongTurn" ? other:color,
                                quarantined:kind=="quarantine" ? [q]:[],
                                independentlyOccupied:occupied,appearance:changes,
                                placementImage:kind=="noImage" ? nil:(image,grid),
                                placementReference:useHistory && kind != "diskNoAnchor"
                                    ? (kind=="diskUnchanged" ? image:before,grid):nil,
                                prisonerPoints:kind=="capture" ? [q]:[])
                            let resolved=result.values[p]==color.rawValue && result.values[q]=="empty" &&
                                result.freshPoints.contains(p) && result.freshEmptyPlacementNeighbors[p]==[q] &&
                                result.uniquelyLocatedPoints.contains(p) && result.unresolvedPlacementNeighbors[p]==nil
                            let positive=["visible","disk","diskWeakFit","diskLowConfidence","diskDominant"].contains(kind)
                            if kind=="diskDominant" {
                                check(result.placementSupport?.dominantChange==true,"Clear localized change at the target")
                            }
                            check(resolved == positive,
                                  "Neighbor \(q), target \(p), \(color), pending \(pending), \(kind)")
                        }
                    }
                }
            }
            for (q,step) in [(40,-9),(40,9),(40,-1),(40,1),(4,9),(76,-9),(36,1),(44,-1),(0,9),(4,1)] {
                let edge=q != 40
                let p=q+step
                let dx=p%9-q%9,dy=p/9-q/9
                let cases = ["visible","noFit","missingImage","wrongPoint","white","noStone","both","centerCovered",
                             "missingArm","blank","shadow","hand","lighting","manual","alias","quarantined",
                             "covered","secondDisk","split","extra","moved","prisoner","weak","darkNeighbor","unknown",
                             "oneGap","fewVotes","fewVotesMissingInk","fewVotesChanged","insufficient","zeroVotes"]
                let edgeCases=["outsideDark","outsideBright","brokenLine","wrongAlignment",
                               "shadowBoundary","missingCenter","halfway","edgeShift","coveredWhite"]
                let excluded=q==0 || (q==4 && step==1)
                for kind in excluded ? ["visible"] : cases + (edge ? edgeCases : []) {
                    var previous=Array(repeating:"empty",count:81)
                    if kind=="unknown" {previous[q]="black"}
                    var expected=previous
                    expected[q]="empty";expected[p]="black"
                    var o=frame(previous)
                    o.readings[p] = .init(row:p/9,col:p%9,occupancy:kind=="white" ? .white:.black,
                                          confidence:kind=="weak" ? 0.90:1,delta:-0.55)
                    let votes=kind.hasPrefix("fewVotes") ? 13.0/28 : 0.64
                    let support=kind=="zeroVotes" ? 0 : (kind=="insufficient" ? 0.39:votes)
                    let delta=kind=="fewVotesChanged" ? -0.04 : (kind=="darkNeighbor" ? -0.3:-0.006)
                    o.readings[q] = .init(row:q/9,col:q%9,occupancy:.uncertain,confidence:support,delta:delta)
                    var image=Array(repeating:UInt8(174),count:401*401)
                    for u in -14...14 {
                        for v in -14...47 {
                            let x=(q%9+1)*40+u*dy+v*dx,y=(q/9+1)*40-u*dx+v*dy
                            var value:UInt8=174
                            let line=kind=="edgeShift" ? 1 : (kind=="wrongAlignment" && u<0 ? -2:0)
                            if kind != "blank" && ((u==0 && (!edge || v>0)) ||
                                (v==line && !(kind=="missingArm" && u<0))) {value=133}
                            if v>=5 && kind != "noStone" {value=kind=="shadow" ? 121:28}
                            if kind=="both" && v<5 {value=23}
                            if kind=="centerCovered" && u==0 && v==0 {value=25}
                            if (kind=="fewVotesMissingInk" || kind=="oneGap") && u>8 && v==0 {value=174}
                            if kind=="outsideDark" && v < -3 {value=30}
                            if kind=="outsideBright" && v < -3 {value=240}
                            if kind=="brokenLine" && u>0 && v==0 && u<9 {value=174}
                            if kind=="shadowBoundary" && v>=0 && v<5 {value=133}
                            if kind=="missingCenter" && u==0 && abs(v)<=2 {value=174}
                            if kind=="halfway" {value=(1...39).contains(v) ? 30:174}
                            if kind=="coveredWhite" && v<5 {value=235}
                            image[y*401+x]=value
                        }
                    }
                    let photo=GrayFrame(width:401,height:401,pixels:image)
                    if edge && !excluded && kind=="visible" {
                        // Keep the same pixels but move the calibrated edge onto
                        // the image boundary. Interior samples remain visible.
                        let originX=dx==1 ? 0 : (dx == -1 ? 80:40)
                        let originY=dy==1 ? 0 : (dy == -1 ? 80:40)
                        let cropped=(0...320).flatMap { y in
                            let start=(y+originY)*401+originX
                            return image[start...start+320]
                        }
                        let crop=GrayFrame(width:321,height:321,pixels:cropped)
                        check(!Policy.exposedBesideBlack(crop,grid:clipped,empty:q,stone:p),"Clipped edge")
                    }
                    let shift=kind=="split" ? 0.5:0.40
                    if kind != "noFit" {
                        o.footprints=[shape(p,dx:-Double(dx)*shift,dy:-Double(dy)*shift,quality:0.79)]
                    }
                    var comparison=Policy.AppearanceComparison()
                    switch kind {
                    case "hand":o.handObstructed=true
                    case "lighting":o.lightingBlocked=true
                    case "manual":o.manualPoints=[q]
                    case "alias":o.trackedAssignments=[p:q]
                    case "covered":o.coveredGridPoints=[q]
                    case "secondDisk":o.footprints.append(shape(q))
                    case "extra":reading(&o,0,.black,1)
                    case "moved":comparison.possibleChanges=[q]
                    default:break
                    }
                    let result=Policy.reconcile(observation:o,expected:expected,accepted:previous,
                        pendingPoint:kind=="wrongPoint" ? 0:p,expectedPlacementColor:.black,
                        quarantined:kind=="quarantined" ? [q]:[],appearance:comparison,
                        placementImage:kind=="missingImage" ? nil:(photo,grid),prisonerPoints:kind=="prisoner" ? [q]:[])
                    let clear=result.freshPoints.contains(p) && result.values[q]=="empty" &&
                        result.freshEmptyPlacementNeighbors[p]==[q] && !result.ambiguousPoints.contains(p)
                    let allowed = !excluded && (["visible","noFit","edgeShift","oneGap"].contains(kind) || (edge && kind=="fewVotes"))
                    check(clear == allowed,"Weak neighbor \(kind), neighbor \(q), direction \(step)")
                }
            }
            for (q,step) in [(4,9),(76,-9),(36,1),(44,-1)] {
                let p=q+step,dx=p%9-q%9,dy=p/9-q/9
                let prior=Array(repeating:"empty",count:81)
                var expected=prior
                expected[p]="black"
                for kind in ["inward","doubleBlack","doubleWhite","mixed","shadow","gap","halfway",
                             "noFit","poorFit","split","hand","light","manual","covered","alias","prior",
                             "quarantine","contradiction","second","extra","prisoner","changed","wrong",
                             "weak","darkHistory","brightHistory","gapHistory","otherNeighbor","missingImage"] {
                    var pixels=Array(repeating:UInt8(172),count:401*401)
                    for v in -16...50 {
                        for u in -20...20 {
                            let x=(q%9+1)*40+u*dy+v*dx,y=(q/9+1)*40-u*dx+v*dy
                            let disk=pow(Double(v-22)/23,2)+pow(Double(u)/19,2)<=1
                            var ink:UInt8=disk ? 30:172
                            if kind=="shadow" && v>=0 {ink=30}
                            if (kind=="gap" || kind=="gapHistory") && (16...24).contains(v) {ink=172}
                            if kind=="halfway" && v>=40 {ink=172}
                            if v < -3 {
                                if ["doubleBlack","darkHistory"].contains(kind) {ink=30}
                                if ["doubleWhite","brightHistory"].contains(kind) {ink=242}
                                if kind=="mixed" && u>0 {ink=240}
                            }
                            pixels[y*401+x]=ink
                        }
                    }
                    let photo=GrayFrame(width:401,height:401,pixels:pixels)
                    var o=frame(prior)
                    o.readings[p] = .init(row:p/9,col:p%9,occupancy:kind=="wrong" ? .white:.black,
                                          confidence:kind=="weak" ? 0.91:1,delta:-0.45)
                    o.readings[q] = .init(row:q/9,col:q%9,occupancy:.uncertain,confidence:0,delta:-0.36)
                    let shift=kind=="split" ? 0.5:0.4
                    o.footprints=[.init(row:p/9,col:p%9,center:.init(x:Double(p%9)-shift*Double(dx),
                        y:Double(p/9)-shift*Double(dy)),radiusCol:0.52,radiusRow:0.52,quality:kind=="poorFit" ? 0.8:0.90)]
                    var changes=Policy.AppearanceComparison()
                    switch kind {
                    case "darkHistory","brightHistory","gapHistory":o.footprints=[shape(p)]
                    case "otherNeighbor":reading(&o,p+step,.uncertain,0)
                    case "noFit":o.footprints=[]
                    case "hand":o.handObstructed=true
                    case "light":o.lightingBlocked=true
                    case "manual":o.manualPoints=[q]
                    case "covered":o.coveredGridPoints=[q]
                    case "alias":o.trackedAssignments=[p:q]
                    case "second":o.footprints.append(shape(q))
                    case "extra":reading(&o,0,.black,1)
                    case "changed":changes.possibleChanges=[q]
                    default:break
                    }
                    let r=Policy.reconcile(observation:o,expected:expected,accepted:kind=="prior" ? nil:prior,
                        pendingPoint:p,expectedPlacementColor:.black,quarantined:kind=="quarantine" ? [q]:[],
                        independentlyOccupied:kind=="contradiction" ? [q]:[],appearance:changes,
                        placementImage:kind=="missingImage" ? nil:(photo,grid),prisonerPoints:kind=="prisoner" ? [q]:[])
                    if kind=="inward" {
                        check(r.projectedEmptyNeighbors==[q] && r.values[q]=="empty" && r.freshPoints.contains(p) &&
                              r.uniquelyLocatedPoints==[p],"Inward outline at \(p)")
                    } else {
                        check(r.values[p] != "black","Projected rival \(kind) at \(p)")
                    }
                }
            }
        }
        do {
            // A2 next to empty A3. B3 projects toward A3, but the edge line
            // and the wood beyond it remain visible. Rotate around all edges.
            let grid=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            for (q,step,inside) in [(2,1,9),(78,1,-9),(18,9,1),(26,9,-1)] {
                let p=q-step,inner=q+inside
                let dx=Double(step%9),dy=Double(step/9)
                let nx=Double(inside%9),ny=Double(inside/9)
                for kind in ["visible","lowEmpty","additional","secondBlack","secondWhite","covered","noLine","blank","darkExterior",
                             "brightExterior","wrong","ambiguous","weak","noFit","vacant","manual","changed",
                             "alias","noHistory","missingInner","quarantine","hand","lighting","prisoner","contradiction"] {
                    var previous=Array(repeating:"empty",count:81)
                    previous[inner]="black"
                    var cells=previous
                    cells[p]="black"
                    var o=frame(previous)
                    o.readings[p] = .init(row:p/9,col:p%9,occupancy:kind=="wrong" ? .white:.black,
                        confidence:kind=="weak" ? 0.84:0.9375,delta:-0.535)
                    o.readings[q] = .init(row:q/9,col:q%9,occupancy:kind=="lowEmpty" ? .empty:.uncertain,
                        confidence:kind=="lowEmpty" ? 0.75:0,delta:-0.417)
                    let along=kind=="ambiguous" ? 0.50:-0.20
                    o.footprints=[.init(row:p/9,col:p%9,
                        center:.init(x:Double(p%9)+dx*along-0.32*nx,y:Double(p/9)+dy*along-0.32*ny),
                        radiusCol:dx==1 ? 0.46:0.4876,radiusRow:dy==1 ? 0.46:0.4876,quality:0.88964)]
                    var changes=Policy.AppearanceComparison()
                    switch kind {
                    case "additional":o.footprints.append(shape(q))
                    case "secondBlack":reading(&o,q,.black,1)
                    case "secondWhite":reading(&o,q,.white,1)
                    case "covered":o.coveredGridPoints=[q]
                    case "manual":o.manualPoints=[q]
                    case "alias":o.trackedAssignments=[p:q]
                    case "changed":changes.possibleChanges=[q]
                    case "hand":o.handObstructed=true
                    case "lighting":o.lightingBlocked=true
                    case "vacant":reading(&o,p,.empty,1)
                    case "noFit":o.footprints=[]
                    case "missingInner":reading(&o,inner,.uncertain,0)
                    default:break
                    }
                    var pixels=Array(repeating:UInt8(173),count:401*401)
                    let x=(q%9+1)*40,y=(q/9+1)*40
                    for a in -48...16 {
                        for b in -20...48 {
                            let i=(y+a*Int(dy)+b*Int(ny))*401+x+a*Int(dx)+b*Int(nx)
                            if abs(b)<2 && kind != "noLine" {pixels[i]=141}
                            if abs(a+40)<7 && abs(b)<7 && kind != "blank" {pixels[i]=36}
                            if abs(a)<10 && b>3 {pixels[i]=42}
                            if abs(a)<12 && b < -3 && kind=="darkExterior" {pixels[i]=35}
                            if abs(a)<12 && b < -3 && kind=="brightExterior" {pixels[i]=240}
                        }
                    }
                    let image=GrayFrame(width:401,height:401,pixels:pixels)
                    let r=Policy.reconcile(observation:o,expected:cells,accepted:kind=="noHistory" ? nil:previous,
                        pendingPoint:p,expectedPlacementColor:.black,quarantined:kind=="quarantine" ? [q]:[],
                        independentlyOccupied:kind=="contradiction" ? [q]:[],appearance:changes,
                        placementImage:(image,grid),prisonerPoints:kind=="prisoner" ? [q]:[])
                    let resolved=r.freshPoints.contains(p) && r.values[p]=="black" && r.values[q]=="empty" &&
                        r.unresolvedPlacementNeighbors[p]==nil && r.uniquelyLocatedPoints.contains(p)
                    if kind=="secondBlack" || kind=="secondWhite" {
                        check(r.values[q] != "empty","Preserve the second stone on the edge")
                    }
                    check(resolved==(kind=="visible" || kind=="lowEmpty"),"Neighbor on same edge \(kind) at \(p)")
                }
            }
        }
        do {
            // Black 67 E3. The crossing is inside the disk despite the
            // 0.36-cell displacement toward an uncertain, previously empty D3.
            var previous=Array(repeating:"empty",count:361)
            previous[97]="white"
            for color:Occupancy in [.black,.white] {
                var expected=previous
                expected[78]=color.rawValue
                for kind in ["single","split","mirror","weak","covered","alias","hand","manual","neighbor","extra","wrong","duplicate"] {
                    var o=frame(previous,size:19)
                    reading(&o,78,kind=="wrong" ? (color == .black ? .white:.black):color,1)
                    reading(&o,59,.uncertain,0.5)
                    let y=kind=="split" ? 3.5:kind=="mirror" ? 3.36:3.64
                    let disk=StoneFootprint(row:4,col:2,center:.init(x:2.04,y:y),radiusCol:0.50,radiusRow:0.53,quality:kind=="weak" ? 0.80:0.881)
                    o.footprints=[disk,shape(97,size:19,dy:-0.36)]
                    switch kind {
                    case "covered":o.coveredGridPoints=[59]
                    case "alias":o.trackedAssignments=[78:59]
                    case "hand":o.handObstructed=true
                    case "manual":o.manualPoints=[78]
                    case "neighbor":o.footprints.append(shape(59,size:19))
                    case "duplicate":o.footprints.append(disk)
                    case "extra":reading(&o,60,color,1)
                    default:break
                    }
                    let result=Policy.reconcile(observation:o,expected:expected,accepted:previous,pendingPoint:78,expectedPlacementColor:color)
                    let clear=result.uniquelyLocatedPoints.contains(78) && !result.ambiguousPoints.contains(78) &&
                        (result.unresolvedPlacementNeighbors[78] ?? []).isEmpty && result.freshPoints.contains(78)
                    check(clear == (kind=="single"),"Displaced \(color) disk, \(kind)")
                }
            }
        }
        do {
            // White 70 E4 had a strong fit on either side of the 0.30
            // offset cutoff. D3 was a weak previously empty diagonal.
            var previous=Array(repeating:"empty",count:361)
            previous[78]="black";previous[97]="white";previous[99]="black"
            for color:Occupancy in [.white,.black] {
                for offset in [0.28,0.32] {
                    for kind in ["observed","wrongSign","noContrast","nonfinite","weak","uncertain","split",
                                 "competing","covered","hand","manual","alias","extra","duplicate","prisoner",
                                 "changedNeighbor","changedTarget","lighting","pending","neighborObject"] {
                        var o=frame(previous,size:19)
                        let contrast=kind=="noContrast" ? 0.10:kind=="nonfinite" ? Double.nan:kind=="wrongSign" ? -0.20:0.20
                        o.readings[79] = .init(row:4,col:3,occupancy:color,confidence:kind=="uncertain" ? 0.79:0.827586,
                            delta:color == .white ? contrast:-contrast)
                        reading(&o,59,.uncertain,0.59)
                        let disk=StoneFootprint(row:4,col:3,center:.init(x:2.92,y:kind=="split" ? 3.5:4-offset),
                            radiusCol:0.44,radiusRow:0.4664,quality:kind=="weak" ? 0.96:0.9915)
                        o.footprints=[disk,shape(78,size:19,dx:-0.04,dy:-0.36),shape(97,size:19,dy:-0.36)]
                        var expected=previous
                        switch kind {
                        case "competing":o.footprints.append(shape(60,size:19,dy:0.70))
                        case "covered":o.coveredGridPoints=[59]
                        case "alias":o.trackedAssignments=[79:60]
                        case "hand":o.handObstructed=true
                        case "manual":o.manualPoints=[79]
                        case "lighting":o.lightingBlocked=true
                        case "neighborObject":o.footprints.append(shape(59,size:19))
                        case "duplicate":o.footprints.append(disk)
                        case "extra":reading(&o,60,color,1)
                        case "pending":expected[79]=color.rawValue
                        default:break
                        }
                        let result=Policy.reconcile(observation:o,expected:expected,accepted:previous,
                            pendingPoint:kind=="pending" ? 79:nil,expectedPlacementColor:color,
                            appearance:.init(possibleChanges:kind=="changedNeighbor" ? [59]:kind=="changedTarget" ? [79]:[]),
                            prisonerPoints:kind=="prisoner" ? [79]:[])
                        let clear=result.uniquelyLocatedPoints.contains(79) && !result.ambiguousPoints.contains(79) &&
                            result.reusedPlacementNeighbors[79]==[59] && result.freshPoints.contains(79)
                        check(clear == (kind=="observed"),"Human \(color) disk, \(offset) offset, \(kind)")
                    }
                }
            }
        }
        do {
            // Retained frame 1142 saw ordinary human White at Q4. Its
            // independent optical body agrees with its classified own fit.
            let point=288, black=72
            var previous=Array(repeating:"empty",count:361)
            previous[black]="black"
            var input=frame(previous,size:19)
            reading(&input,point,.white,1)
            input.footprints=[shape(point,size:19,dx:-0.08,dy:-0.04,quality:0.99405)]
            func whitePlacement(_ observation:BoardObservation,prisoners:Set<Int>=[],
                                possibleChanges:Set<Int>=[],marked:Set<Int>=[]) -> Policy.Result {
                Policy.reconcile(observation:observation,expected:previous,accepted:previous,pendingPoint:nil,
                    expectedPlacementColor:.white,independentlyOccupied:[point],
                    appearance:.init(changedTargets:[point],possibleChanges:possibleChanges),
                    prisonerPoints:prisoners,markedWhiteFits:marked)
            }
            let accepted=whitePlacement(input)
            check(accepted.values[point]=="white" && accepted.uniquelyLocatedPoints.contains(point) &&
                  accepted.freshPoints.contains(point) && accepted.changedPoints.contains(point) &&
                  accepted.challengePoints.contains(point) && accepted.unresolvedPoints.isEmpty,
                  "Independent optical corroboration preserves a unique ordinary White placement and its challenge")
            var unclassified=input
            reading(&unclassified,point,.uncertain,0.6)
            var wrongColor=input
            reading(&wrongColor,point,.black,1)
            var displaced=input
            displaced.footprints=[shape(point,size:19,dx:0.4)]
            var competing=input
            competing.centeringEvidence=[.init(color:.white,shape:shape(point+1,size:19,dx:-0.7))]
            var manual=input;manual.manualPoints.insert(point)
            var alias=input;alias.trackedAssignments[point+1]=point
            var covered=input;covered.coveredGridPoints.insert(point)
            for (name,observation) in [("unclassified",unclassified),("wrong color",wrongColor),
                                       ("displaced",displaced),("competing",competing),("manual",manual),
                                       ("aliased",alias),("covered",covered)] {
                let rejected=whitePlacement(observation)
                check(rejected.unresolvedPoints.contains(point) && !rejected.retainedPoints.contains(point),
                      "Independent object remains unresolved with \(name) placement evidence")
            }
            check(whitePlacement(input,prisoners:[point]).unresolvedPoints.contains(point),
                  "A required removal cannot use the ordinary placement exception")
            check(whitePlacement(input,possibleChanges:[point]).unresolvedPoints.contains(point) &&
                  whitePlacement(input,marked:[point]).unresolvedPoints.contains(point),
                  "A competing appearance change or marked fit cannot supply corroboration")
        }
        let empty=Array(repeating:"empty",count:81), established=30
        var withWhite=empty;withWhite[established]="white"
        let matchedWhite=Policy.AppearanceComparison(matchedWhiteSurface:[established])
        func reconcileWhite(_ observation:BoardObservation,expected:[String],
                            appearance:Policy.AppearanceComparison?)->Policy.Result {
            Policy.reconcile(observation:observation,expected:expected,accepted:withWhite,pendingPoint:nil,
                expectedPlacementColor:.black,quarantined:[established],appearance:appearance)
        }
        var falseEmpty=frame(withWhite);reading(&falseEmpty,established,.empty,0.875)
        let restoredWhite=reconcileWhite(falseEmpty,expected:withWhite,appearance:matchedWhite)
        check(restoredWhite.values[established]=="white" && restoredWhite.retainedWhiteSurfacePoints==[established] &&
              !restoredWhite.freshPoints.contains(established) && !restoredWhite.challengePoints.contains(established),
              "Current matching White pixels restore the verified stone after a contradictory empty reading")
        check(reconcileWhite(falseEmpty,expected:withWhite,appearance:nil).values[established]=="empty",
              "Without matching White pixels, removal remains a discrepancy")
        check(reconcileWhite(falseEmpty,expected:empty,appearance:matchedWhite).values[established]=="empty",
              "Matching White history cannot stand in for fresh removal evidence on a prisoner")
        var exposed=falseEmpty
        let frameID=UUID(),referenceID=UUID()
        exposed.evidenceFrameID=frameID;exposed.evidenceReferenceID=referenceID
        exposed.emptyCrossingEvidence[established] = .init(frameID:frameID,referenceID:referenceID,capturedAt:100,
            reading:exposed.readings[established],support:.init(woodMatches:20,woodSamples:24,
                railMatches:[3,4],railSamples:[4,4],innerMatches:4,innerSamples:4))
        check(exposed.hasFreshEmptyCrossingEvidence(at:established) &&
              reconcileWhite(exposed,expected:withWhite,appearance:matchedWhite).values[established]=="empty",
              "Current exposed-board evidence outranks a matched historical White surface")
        var displacedWhite=falseEmpty;displacedWhite.centeringEvidence=[.init(color:.white,shape:shape(established,dx:0.5))]
        check(reconcileWhite(displacedWhite,expected:withWhite,appearance:matchedWhite).retainedWhiteSurfacePoints.isEmpty,
              "Displaced geometry cannot be reconciled as an unchanged White surface")
        let l6=165,l6Cells=Array(repeating:"empty",count:361).enumerated().map { index,value in index==l6 ? "white":value }
        var warmL6=frame(l6Cells,size:19)
        warmL6.footprints=[.init(row:8,col:13,center:.init(x:13.40,y:8.0),radiusCol:0.42,radiusRow:0.4452,quality:0.94)]
        let l6Appearance=Policy.AppearanceComparison(matchedWhiteSurface:[l6])
        let warmL6Result=Policy.reconcile(observation:warmL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check((warmL6Result.assignmentOffsets[l6] ?? 0)>=0.30,"Fixture starts with an L6 assignment offset of at least 0.30 cells")
        check(warmL6Result.values[l6]=="white" && warmL6Result.retainedWhiteSurfacePoints.contains(l6) &&
              !warmL6Result.challengePoints.contains(l6),
              "Unchanged established White surface survives assignment ambiguity only with its own nearest-crossing fit")
        var displacedL6=warmL6
        displacedL6.footprints=[.init(row:8,col:13,center:.init(x:13.50,y:7.76),radiusCol:0.42,radiusRow:0.4452,quality:0.94)]
        let displacedL6Result=Policy.reconcile(observation:displacedL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(displacedL6Result.retainedWhiteSurfacePoints.isEmpty && displacedL6Result.challengePoints.contains(l6),
              "Displaced L6 fit cannot clear an established-stone challenge")
        var conflictingL6=warmL6
        conflictingL6.placementFits=[shape(l6,size:19,dx:0.52,quality:0.89)]
        let conflictingL6Result=Policy.reconcile(observation:conflictingL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(conflictingL6Result.retainedWhiteSurfacePoints.isEmpty && conflictingL6Result.challengePoints.contains(l6),
              "A credible conflicting fit cannot be dropped in favor of the stronger owned fit")
        var neighboringL6=warmL6
        neighboringL6.centeringEvidence=[.init(color:.white,shape:.init(row:8,col:14,
            center:.init(x:13.48,y:8.0),radiusCol:0.50,radiusRow:0.47,quality:0.95))]
        let neighboringL6Result=Policy.reconcile(observation:neighboringL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(neighboringL6Result.retainedWhiteSurfacePoints.isEmpty && neighboringL6Result.challengePoints.contains(l6),
              "An unresolved neighboring outline that covers L6 defeats the owned fit")
        var centeredL6=warmL6;centeredL6.footprints=[shape(l6,size:19)]
        let centeredL6Result=Policy.reconcile(observation:centeredL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(centeredL6Result.freshPoints.contains(l6) && centeredL6Result.retainedWhiteSurfacePoints.isEmpty,
              "An unambiguous White reading continues to count as fresh evidence")
        let changedL6=warmL6
        let changedL6Appearance=Policy.AppearanceComparison(matchedWhiteSurface:[l6],possibleChanges:[l6])
        let changedL6Result=Policy.reconcile(observation:changedL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:changedL6Appearance)
        check(changedL6Result.retainedWhiteSurfacePoints.isEmpty && changedL6Result.challengePoints.contains(l6),
              "A local pixel change prevents the established-White ambiguity exception")
        var missingL6=warmL6;reading(&missingL6,l6,.empty,1);missingL6.footprints=[]
        let missingID=UUID(),missingReferenceID=UUID()
        missingL6.evidenceFrameID=missingID;missingL6.evidenceReferenceID=missingReferenceID
        missingL6.emptyCrossingEvidence[l6] = .init(frameID:missingID,referenceID:missingReferenceID,capturedAt:100,
            reading:missingL6.readings[l6],support:.init(woodMatches:20,woodSamples:24,
                railMatches:[3,4],railSamples:[4,4],innerMatches:4,innerSamples:4))
        let missingL6Result=Policy.reconcile(observation:missingL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(missingL6Result.retainedWhiteSurfacePoints.isEmpty && missingL6Result.challengePoints.contains(l6),
              "Fresh exposed-wood evidence prevents retention of a missing established White stone")
        var wrongL6=warmL6;reading(&wrongL6,l6,.black,1)
        let wrongL6Result=Policy.reconcile(observation:wrongL6,expected:l6Cells,accepted:l6Cells,pendingPoint:nil,
            expectedPlacementColor:.black,quarantined:[l6],appearance:l6Appearance)
        check(wrongL6Result.retainedWhiteSurfacePoints.isEmpty && wrongL6Result.challengePoints.contains(l6),
              "A wrong-color replacement cannot borrow matching White surface history")
        var wrongColor=falseEmpty;reading(&wrongColor,established,.black,1)
        check(reconcileWhite(wrongColor,expected:withWhite,appearance:matchedWhite).values[established]=="black",
              "Matching White surface evidence cannot hide a positively classified Black replacement")
        for color in [Occupancy.black,.white] {
            let prior=Array(repeating:"empty",count:81),point=40,neighbor=41
            func run(_ o:BoardObservation,expected:[String]?=nil,accepted:[String]?=nil,pending:Int?=nil,quarantine:Set<Int>=[],appearance:Policy.AppearanceComparison?=nil)->Policy.Result {
                Policy.reconcile(observation:o,expected:expected ?? prior,accepted:accepted ?? prior,
                    pendingPoint:pending,expectedPlacementColor:color,quarantined:quarantine,appearance:appearance)
            }
            var placed=frame(prior);reading(&placed,point,color,0.99);placed.footprints=[shape(point)]
            reading(&placed,neighbor,.uncertain,0.7)
            let supported=run(placed)
            check(supported.valid && supported.values[point]==color.rawValue,"Current uniquely located target survives weak accepted-empty neighbor")
            check(supported.uniquelyLocatedPoints==[point] && supported.retainedPoints.contains(neighbor),"Retained neighbor is explicitly distinct from fresh evidence")
            check(supported.reusedPlacementNeighbors[point]==[neighbor] && !supported.freshPoints.contains(neighbor),"Diagnostic names reused neighbor without inventing fresh proof")
            check(supported.candidatePoints==[point] && supported.challengePoints.contains(point),"Fresh candidate challenges old empty label but remains usable")
            var faded=placed;reading(&faded,point,.uncertain,0.7);faded.footprints=[]
            let fade=run(faded,quarantine:supported.challengePoints)
            check(fade.values[point]==nil && fade.challengePoints.contains(point),"Candidate cannot fade into accepted empty or certify no change")
            let fadingAgain=run(faded,quarantine:fade.challengePoints)
            check(fadingAgain.unresolvedPoints.contains(point),"Arbitrarily repeated weak frames do not clear quarantine")
            let restored=run(frame(prior),quarantine:fade.challengePoints)
            check(restored.challengePoints.isEmpty && restored.freshPoints.contains(point),"Positive accepted-label restoration releases quarantine")
            var noFit=placed;noFit.footprints=[]
            check(run(noFit).values[point]==nil && run(noFit).uniquelyLocatedPoints.isEmpty,"Missing offset/fit never means uniquely located")
            var halfway=placed;halfway.footprints=[shape(point,dx:0.5)]
            check(run(halfway).values[point]==nil,"Halfway placement cannot borrow prior empty neighbors")
            var conflicting=placed;conflicting.placementFits=[shape(point,dx:0.5)]
            check(run(conflicting).values[point]==nil,"A conflicting current fit defeats a centered fit")
            for other in [neighbor,70] {
                var extra=placed;reading(&extra,other,.uncertain,0.7);extra.placementFits=[shape(other)]
                let result=run(extra)
                check(result.challengePoints.contains(other) && result.values[other]==nil,"Unclassified separate object cannot borrow accepted empty, near or far")
                if other==neighbor {check(result.unresolvedPlacementNeighbors[point]?.contains(other)==true,"Separate neighboring object blocks unique-target shortcut")}
                extra.placementFits=[];extra.coveredGridPoints=[other]
                check(run(extra).values[other]==nil,"Covered crossing cannot disappear into accepted empty")
            }
            var two=frame(prior);reading(&two,point,color,1);reading(&two,42,color,1)
            let twoResult=run(two)
            check(twoResult.candidatePoints==[point,42] && twoResult.changedPoints==[point,42],"Every substantial addition survives; no reference-delta ranking")
            reading(&two,42,.uncertain,0.3)
            let oneFades=run(two,quarantine:twoResult.challengePoints)
            check(oneFades.values[point]==color.rawValue && oneFades.values[42]==nil,"One of two additions fading cannot authorize the other")
            reading(&two,42,.empty,1)
            let oneRestored=run(two,quarantine:oneFades.challengePoints)
            check(oneRestored.values[point]==color.rawValue && oneRestored.values[42]=="empty" && !oneRestored.challengePoints.contains(42),"Removing extra stone permits remaining fresh legal candidate")
            var wrong=frame(prior);reading(&wrong,point,color == .black ? .white:.black,1)
            let wrongResult=run(wrong)
            check(wrongResult.candidatePoints.isEmpty && wrongResult.changedPoints==[point] && wrongResult.values[point] != "empty","Wrong-color positive reading is retained for legal rejection")
            var expected=prior;expected[point]=color.rawValue
            check(run(faded,expected:expected,pending:point).values[point]==nil,"Expected pending stone cannot be supplied by history")
            check(run(placed,expected:expected,pending:point).values[point]==color.rawValue,"Pending placement accepts current unique evidence")
            var prisoners=prior;prisoners[10]=color.rawValue
            var capture=frame(prior);reading(&capture,10,.uncertain,0.6)
            check(run(capture,accepted:prisoners).values[10]==nil,"Capture removal requires fresh evidence, even without global unknown cap")
            reading(&capture,10,.empty,1)
            check(run(capture,accepted:prisoners).freshPoints.contains(10),"Positive prisoner empty is fresh removal evidence")
            capture.footprints=[shape(10)]
            check(run(capture,accepted:prisoners).values[10]==nil,"Empty label contradicted by visible disk cannot confirm prisoner removal")
            for mode in ["manual","alias-source","alias-destination"] {
                var guarded=placed
                if mode=="manual" {guarded.manualPoints=[neighbor]}
                if mode=="alias-source" {guarded.trackedAssignments=[neighbor:0]}
                if mode=="alias-destination" {guarded.trackedAssignments=[0:neighbor]}
                check(run(guarded).unresolvedPlacementNeighbors[point]?.contains(neighbor)==true,"Manual/tracked ambiguity cannot authorize neighbor reuse: "+mode)
            }
            var unordered=placed;unordered.readings.reverse()
            check(run(unordered).values==supported.values,"Unique valid indices work independently of array ordering")
            var duplicate=placed;duplicate.readings[0]=duplicate.readings[1]
            check(!run(duplicate).valid,"Duplicate intersection invalidates observation")
            var nonfinite=placed;reading(&nonfinite,point,color,.nan)
            check(!run(nonfinite).valid,"Nonfinite confidence invalidates observation")

            // Appearance is a second, independent location witness for either
            // a pending placement or an ordinary move. It can admit a strong
            // .94 reading with a good .86 outline displaced .16 cells, while
            // unchanged empty neighbors remain safe to reuse.
            var appearancePlaced=placed
            appearancePlaced.footprints=[shape(point,dx:0.16,quality:0.86)]
            let appearance=Policy.AppearanceComparison(changedTargets:[point])
            let appearanceMove=run(appearancePlaced,appearance:appearance)
            check(appearanceMove.values[point]==color.rawValue && appearanceMove.uniquelyLocatedPoints.contains(point),
                  "Changed appearance plus .86 centered outline locates either color despite uncertain neighbors")
            let appearancePending=run(appearancePlaced,pending:point,appearance:appearance)
            check(appearancePending.values[point]==color.rawValue && appearancePending.uniquelyLocatedPoints.contains(point),
                  "Changed appearance plus centered outline locates a known pending placement")
            check(run(appearancePlaced).values[point]==nil,
                  "The same .86 outline without verified appearance cannot resolve uncertain neighbors")

            // The stone fitter samples offsets in steps of 0.04. Subtracting
            // a grid coordinate can round the exact sixth step above 0.24.
            var boundary=appearancePlaced
            for direction in [-1.0,1.0] {
                boundary.footprints=[shape(point,dx:direction*0.24,quality:0.89)]
                check(run(boundary,appearance:appearance).values[point]==color.rawValue,
                      "The measured displacement limit includes its exact fit step")
                boundary.footprints=[shape(point,dx:direction*0.28,quality:0.89)]
                check(run(boundary,appearance:appearance).values[point]==nil,
                      "The next fit step still cannot resolve uncertain neighbors")
            }

            var offTurn=frame(prior);reading(&offTurn,point,color == .black ? .white:.black,0.99)
            offTurn.footprints=[shape(point,dx:0.16,quality:0.86)]
            let offTurnResult=run(offTurn,appearance:appearance)
            check(offTurnResult.candidatePoints.isEmpty && offTurnResult.changedPoints.contains(point) &&
                  offTurnResult.values[point] != "empty",
                  "Appearance corroboration preserves an off-turn positive stone for legal rejection")

            // A real changed patch on a known occupied crossing cannot be
            // silently retained as the old stone until fresh removal evidence.
            var captureAppearance=Array(repeating:"empty",count:81);captureAppearance[point]=color.rawValue
            let removalAppearance=Policy.AppearanceComparison(possibleChanges:[point])
            var uncertainCapture=frame(prior);reading(&uncertainCapture,point,.uncertain,0.6)
            check(run(uncertainCapture,expected:prior,accepted:captureAppearance,appearance:removalAppearance).values[point]==nil,
                  "Possible appearance change at a prior stone blocks retained occupancy")
            reading(&uncertainCapture,point,.empty,1)
            let freshRemoval=run(uncertainCapture,expected:prior,accepted:captureAppearance,appearance:removalAppearance)
            check(freshRemoval.values[point]=="empty" && freshRemoval.freshPoints.contains(point),
                  "Capture removal remains dependent on fresh positive empty evidence")

            // A changed neighbor is not reusable proof for locating the new
            // object, even when its own target patch and outline are strong.
            let changedNeighbor=Policy.AppearanceComparison(changedTargets:[point],possibleChanges:[neighbor])
            let blockedByNeighbor=run(appearancePlaced,appearance:changedNeighbor)
            check(blockedByNeighbor.values[point]==nil &&
                  blockedByNeighbor.unresolvedPlacementNeighbors[point]?.contains(neighbor)==true,
                  "Possible appearance change at a prior empty neighbor blocks neighbor reuse")
            let withoutVerifiedPrior=Policy.reconcile(observation:appearancePlaced,expected:prior,accepted:nil,
                pendingPoint:nil,expectedPlacementColor:color,appearance:appearance)
            check(withoutVerifiedPrior.values[point]==nil && !withoutVerifiedPrior.uniquelyLocatedPoints.contains(point),
                  "Appearance changes cannot authorize reuse without an accepted verified prior")

            let otherColor:Occupancy=color == .black ? .white:.black
            var glare=appearancePlaced
            reading(&glare,neighbor,otherColor,0.96)
            let unchangedNeighbor=Policy.AppearanceComparison(changedTargets:[point],supportedEmpty:[neighbor],matchedEmpty:[neighbor])
            let glareResult=run(glare,appearance:unchangedNeighbor)
            check(glareResult.candidatePoints==[point] && glareResult.values[point]==color.rawValue &&
                  glareResult.values[neighbor]=="empty" && glareResult.retainedOffTurnNoisePoints==[neighbor],
                  "The turn and unchanged pixels resolve an unsupported off-turn color near either player's move")
            glare.footprints.append(shape(neighbor))
            let realWrongColor=run(glare,appearance:unchangedNeighbor)
            check(realWrongColor.candidatePoints==[point] && realWrongColor.changedPoints.contains(neighbor) &&
                  !realWrongColor.retainedOffTurnNoisePoints.contains(neighbor),
                  "An independently observed off-turn disk remains a discrepancy")
            var twoAppearance=frame(prior)
            reading(&twoAppearance,point,color,0.99);reading(&twoAppearance,42,color,0.99)
            twoAppearance.footprints=[shape(point,dx:0.16,quality:0.86),shape(42,dx:0.16,quality:0.86)]
            let twoAppearanceResult=run(twoAppearance,appearance:.init(changedTargets:[point,42]))
            check(twoAppearanceResult.candidatePoints==[point,42] && twoAppearanceResult.changedPoints==[point,42],
                  "Appearance evidence does not rank away either of two credible additions")
            var aliasedAppearance=appearancePlaced;aliasedAppearance.trackedAssignments=[point:0]
            check(!run(aliasedAppearance,appearance:appearance).uniquelyLocatedPoints.contains(point),
                  "Appearance cannot resolve a tracked alias at its target")
            var manualAppearance=appearancePlaced;manualAppearance.manualPoints=[point]
            check(!run(manualAppearance,appearance:appearance).uniquelyLocatedPoints.contains(point),
                  "Appearance cannot resolve a manually controlled target")
        }
        // Retain accepted established occupancy without demanding a new outline
        // each frame, but stop a positively displaced stone crossing a cell.
        var accepted=Array(repeating:"empty",count:81);accepted[40]="black"
        var jostle=frame(accepted);reading(&jostle,40,.uncertain,0.7)
        let retained=Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(retained.values[40]=="black" && retained.retainedPoints.contains(40),"Weak unchanged established stone retains occupancy")
        reading(&jostle,40,.black,1);jostle.footprints=[shape(40,dx:0.25)]
        check(Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white).values[40]=="black","Small within-cell jostle preserves accepted intersection")
        jostle.footprints=[shape(40,dx:0.55)]
        check(Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white).values[40]==nil,"Strong across-cell displacement cannot certify unchanged board")
        jostle.footprints=[shape(40,dx:0.49)]
        let noCoverage=Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(noCoverage.values[40]==nil && noCoverage.challengePoints.contains(40),"Strong .49 displacement outside own disk coverage cannot borrow accepted stone")
        check((noCoverage.assignmentOffsets[40] ?? 0)>=0.30,"Returned assignment offsets preserve the current ambiguity")
        jostle.footprints=[.init(row:4,col:4,center:.init(x:4.55,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.99)]
        let competingCoverage=Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(competingCoverage.values[40]==nil,"Strong disk covering competing crossings cannot use old label to resolve current ambiguity")
        reading(&jostle,40,.uncertain,0.5);jostle.footprints=[]
        let displacedFade=Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:noCoverage.challengePoints)
        check(displacedFade.values[40]==nil,"Displaced established stone cannot regain authority by fading to unknown")
        jostle=frame(accepted);jostle.footprints=[shape(40,dx:0.25)]
        let recentered=Policy.reconcile(observation:jostle,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:displacedFade.challengePoints)
        check(recentered.values[40]=="black" && !recentered.challengePoints.contains(40),"Fresh clearly located within-cell jostle restores accepted stone")
        // Exact review counterexample: a weakly fitted established disk covers
        // a neighboring crossing without being assigned to that crossing.
        var covering=frame(accepted);reading(&covering,41,.uncertain,0.6)
        covering.footprints=[.init(row:4,col:4,center:.init(x:4.4,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.80)]
        let coveredUnknown=Policy.reconcile(observation:covering,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(coveredUnknown.values[41]==nil && coveredUnknown.challengePoints.contains(41),"Neighbor-indexed .80-quality disk covering UNKNOWN crossing cannot borrow empty")
        check(covering.coveredGridPoints.isEmpty,"Coverage counterexample does not rely on covered-grid hints")
        covering.footprints=[]
        let coveredFade=Policy.reconcile(observation:covering,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:coveredUnknown.challengePoints)
        check(coveredFade.values[41]==nil,"Disappearing fit does not erase unresolved covering object")
        reading(&covering,41,.empty,1)
        let cleared=Policy.reconcile(observation:covering,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:coveredFade.challengePoints)
        check(cleared.values[41]=="empty" && !cleared.challengePoints.contains(41),"Fresh positive empty restoration releases covered crossing")
        // Existing tracker mappings are associations, not automatic ambiguity:
        // preserve its fresh established label; independent coverage still wins.
        covering=frame(accepted);reading(&covering,41,.uncertain,0);covering.trackedAssignments=[41:40]
        let alias=Policy.reconcile(observation:covering,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(alias.freshPoints.contains(40) && alias.retainedPoints.contains(41),"Valid tracker association alone does not erase established occupancy")
        covering.footprints=[.init(row:4,col:4,center:.init(x:4.4,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.80)]
        let aliasConflict=Policy.reconcile(observation:covering,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(aliasConflict.values[41]==nil,"Tracker alias cannot hide independently covering geometry")
        for weakLabel in [Occupancy.uncertain,.black,.white] {
            var weakCovered=frame(accepted);reading(&weakCovered,41,weakLabel,0.6)
            weakCovered.footprints=[.init(row:4,col:4,center:.init(x:4.4,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.80)]
            let blocked=Policy.reconcile(observation:weakCovered,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
            check(blocked.values[41]==nil,"Low-confidence nonempty labels cannot bypass independently covering geometry")
            var weakMoved=frame(accepted);reading(&weakMoved,40,weakLabel,0.6)
            weakMoved.footprints=[shape(40,dx:0.49)]
            let displaced=Policy.reconcile(observation:weakMoved,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
            check(displaced.values[40]==nil && displaced.challengePoints.contains(40),"Weak color cannot hide strong displaced outline lacking own crossing")
            weakMoved.footprints=[shape(40,dx:0.25)]
            let slight=Policy.reconcile(observation:weakMoved,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
            check(slight.values[40]=="black" && slight.retainedPoints.contains(40),"Centered independent geometry with weak color retains established stone")
            weakMoved.footprints=[.init(row:4,col:4,center:.init(x:4.55,y:4),radiusCol:0.65,radiusRow:0.65,quality:0.99)]
            check(Policy.reconcile(observation:weakMoved,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white).values[40]==nil,"Weak color cannot resolve strong outline spanning competing crossings")
        }
        var halfwayOnly=frame(Array(repeating:"empty",count:81))
        reading(&halfwayOnly,40,.uncertain,0.6);reading(&halfwayOnly,41,.uncertain,0.6)
        halfwayOnly.centeringEvidence=[.init(color:.white,shape:shape(40,dx:0.5))]
        let emptyPrior=Array(repeating:"empty",count:81)
        let unresolvedBody=Policy.reconcile(observation:halfwayOnly,expected:emptyPrior,accepted:emptyPrior,pendingPoint:nil,expectedPlacementColor:.white)
        check(unresolvedBody.values[40]==nil && unresolvedBody.challengePoints.contains(40),"Unassigned centering-only halfway body covering neither crossing cannot disappear into empty prior")
        check(unresolvedBody.candidatePoints.isEmpty && unresolvedBody.uniquelyLocatedPoints.isEmpty,"Centering evidence never promotes candidate or ownership")
        var centeredWeak=frame(accepted);reading(&centeredWeak,40,.uncertain,0.6)
        centeredWeak.centeringEvidence=[.init(color:.black,shape:shape(40,dx:0.25))]
        let smallCenter=Policy.reconcile(observation:centeredWeak,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(smallCenter.values[40]=="black" && smallCenter.retainedPoints.contains(40),"Centering-field geometry uniquely covering old crossing retains weak established color")
        centeredWeak.centeringEvidence=[.init(color:.black,shape:shape(40,dx:0.49))]
        let displacedCenter=Policy.reconcile(observation:centeredWeak,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white)
        check(displacedCenter.values[40]==nil,"Centering-only displaced established body cannot borrow old occupied label")
        centeredWeak.centeringEvidence=[]
        check(Policy.reconcile(observation:centeredWeak,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:displacedCenter.challengePoints).values[40]==nil,"Faded centering-only displacement stays challenged")
        reading(&centeredWeak,40,.black,1)
        check(Policy.reconcile(observation:centeredWeak,expected:accepted,accepted:accepted,pendingPoint:nil,expectedPlacementColor:.white,quarantined:displacedCenter.challengePoints).values[40]=="black","Fresh original color restores prior after unresolved centering body")
        do {
            let pending=40,edge=1,corner=0
            var expected=empty;expected[pending]="white"
            var pair=frame(expected)
            reading(&pair,edge,.black,1)
            reading(&pair,corner,.uncertain,0)
            pair.footprints=[shape(pending),shape(edge,quality:0.87)]
            func reconcileEdge(_ observation:BoardObservation,proof:Int?=edge,quarantined:Set<Int>=[]) -> Policy.Result {
                Policy.reconcile(observation:observation,expected:expected,accepted:empty,pendingPoint:pending,
                    expectedPlacementColor:.white,quarantined:quarantined,earlyReplyColor:.black,
                    opticallyCorroboratedEdgeBlack:proof)
            }
            let acceptedPair=reconcileEdge(pair)
            check(acceptedPair.freshPoints.contains(pending) && acceptedPair.values[edge]=="black" &&
                  acceptedPair.retainedPoints.contains(corner) && acceptedPair.earlyReplyPoints==[edge],
                  "Corroborated edge reply can accompany the currently located White move")
            check(reconcileEdge(pair,proof:nil).unresolvedPlacementNeighbors[edge]==[corner],
                  "A weak corner still blocks an early edge reply without the independent proof")
            var missing=pair;reading(&missing,pending,.empty,1);missing.footprints.removeFirst()
            check(reconcileEdge(missing).values[edge]==nil,
                  "Edge evidence cannot borrow history for an absent pending White stone")
            var wrong=pair;reading(&wrong,pending,.black,1)
            check(reconcileEdge(wrong).values[edge]==nil,
                  "Edge evidence cannot authorize a wrong-color pending stone")
            check(reconcileEdge(pair,quarantined:[corner]).values[edge]==nil,
                  "Edge evidence cannot borrow a challenged corner")
            var occupiedCorner=pair;occupiedCorner.coveredGridPoints.insert(corner)
            check(reconcileEdge(occupiedCorner).values[edge]==nil,
                  "Edge evidence cannot erase separate corner coverage")
            var glare=pair;reading(&glare,edge,.black,0.91)
            check(reconcileEdge(glare).values[edge]=="black",
                  "A complete independent edge proof can corroborate a strong dark reading below the usual fit threshold")
            reading(&glare,edge,.black,0.89)
            check(reconcileEdge(glare).values[edge]==nil,
                  "Independent edge geometry still requires strong current Black classification")
        }
        do {
            let pending=27,prisoner=36
            var prior=empty;prior[prisoner]="black"
            var expected=empty;expected[pending]="white"
            var frameWithCapture=frame(expected)
            reading(&frameWithCapture,prisoner,.uncertain,0.55)
            func reconcileCapture(_ observation:BoardObservation,prisoners:Set<Int>=[prisoner],
                                  candidate:Set<Int>=[prisoner],occupied:Set<Int>=[]) -> Policy.Result {
                Policy.reconcile(observation:observation,expected:expected,accepted:prior,
                    pendingPoint:pending,expectedPlacementColor:.white,independentlyOccupied:occupied,
                    prisonerPoints:prisoners,capturedEdgeEmptyProof:candidate)
            }
            let fresh=reconcileCapture(frameWithCapture)
            check(fresh.values[prisoner]=="empty" && fresh.freshCapturedEdgeEmptyPoints==[prisoner] &&
                  fresh.freshPoints.contains(prisoner) && !fresh.retainedPoints.contains(prisoner),
                  "Visible perimeter and inward arm supply fresh capture removal evidence")
            check(fresh.freshEmptyPlacementNeighbors[pending]==[prisoner] && !fresh.ambiguousPoints.contains(pending),
                  "A freshly exposed prisoner crossing resolves the adjacent placement")
            check(reconcileCapture(frameWithCapture,candidate:[]).values[prisoner]==nil &&
                  reconcileCapture(frameWithCapture,prisoners:[]).values[prisoner]==nil,
                  "Capture history or an unrelated crossing cannot supply removal")
            var present=frameWithCapture;reading(&present,prisoner,.black,0.89)
            check(reconcileCapture(present).values[prisoner]=="black","A positive prisoner defeats an empty proof")
            var replacement=frameWithCapture;reading(&replacement,prisoner,.white,0.95)
            check(reconcileCapture(replacement).values[prisoner]=="white","A wrong-color occupant remains visible")
            var covered=frameWithCapture;covered.coveredGridPoints=[prisoner]
            check(reconcileCapture(covered).freshCapturedEdgeEmptyPoints.isEmpty,
                  "Coverage defeats edge removal evidence")
            var alias=frameWithCapture;alias.trackedAssignments=[prisoner:prisoner+1]
            check(reconcileCapture(alias).freshCapturedEdgeEmptyPoints.isEmpty &&
                  reconcileCapture(frameWithCapture,occupied:[prisoner]).freshCapturedEdgeEmptyPoints.isEmpty,
                  "Alias and independent object evidence defeat edge removal evidence")
            var hand=frameWithCapture;hand.handObstructed=true
            check(reconcileCapture(hand).freshCapturedEdgeEmptyPoints.isEmpty,"Capture removal requires a clear frame")
        }
        do {
            let grid=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            for color:Occupancy in [.white,.black] {
                let opponent:Occupancy=color == .white ? .black:.white
                for (move,captured,retained,otherNeighbors) in [(41,40,31,[39,49]),(31,40,39,[41,49])] {
                    var prior=empty;prior[captured]=opponent.rawValue
                    for p in otherNeighbors+[retained] {prior[p]=color.rawValue}
                    let predicted=PhysicalMoveInference.position(after:move,board:prior,size:9,color:color.rawValue)!
                    var capture=frame(predicted);capture.footprints=[shape(move),shape(retained,dx:0.16)]
                    let comparison=Policy.AppearanceComparison(changedTargets:[move],possibleChanges:[retained,captured])
                    func image(for labels:[String],offset:Double)->GrayFrame {
                        var pixels=Array(repeating:UInt8(167),count:401*401)
                        for (point,value) in labels.enumerated() where value != "empty" {
                            let x=40+40*(point%9)+(point==retained ? Int(40*offset):0)
                            let y=40+40*(point/9)
                            for dy in -20...20 {
                                for dx in -20...20 where dx*dx+dy*dy<=19*19 {
                                    pixels[(y+dy)*401+x+dx]=value=="white" ? 234:39
                                }
                            }
                        }
                        return .init(width:401,height:401,pixels:pixels)
                    }
                    let anchor=image(for:prior,offset:0)
                    let current=image(for:predicted,offset:0.16)
                    func assess(_ observation:BoardObservation,comparison currentAppearance:Policy.AppearanceComparison?=nil,
                                currentFrame:GrayFrame?=nil,reference:Bool=true)->Policy.Result {
                        Policy.reconcile(observation:observation,expected:prior,accepted:prior,pendingPoint:nil,
                            expectedPlacementColor:color,appearance:currentAppearance ?? comparison,
                            placementImage:(currentFrame ?? current,grid),placementReference:reference ? (anchor,grid):nil)
                    }
                    let supported=assess(capture)
                    check(supported.values==predicted.map(Optional.some) &&
                          supported.retainedCaptureNeighborPoints==[retained] && supported.freshPoints.contains(captured),
                          "Unique completed capture with current stone body retains the established neighbor")
                    var weak=capture;reading(&weak,retained,.uncertain,0.43)
                    check(assess(weak).retainedCaptureNeighborPoints==[retained],"Independent pixels can resolve a weak retained label")
                    check(assess(capture,reference:false).retainedCaptureNeighborPoints.isEmpty,"No verified appearance anchor")
                    var removed=predicted;removed[retained]="empty"
                    let removedImage=image(for:removed,offset:0)
                    check(assess(capture,currentFrame:removedImage).unresolvedPoints==[retained],
                          "A stale positive label cannot hide actual removal")
                    check(assess(weak,currentFrame:removedImage).unresolvedPoints==[retained],"An uncertain label cannot hide removal")
                    var contradicted=capture;reading(&contradicted,retained,opponent,1)
                    check(assess(contradicted).retainedCaptureNeighborPoints.isEmpty,"Positive wrong color remains visible")
                    var incomplete=capture;reading(&incomplete,captured,opponent,1)
                    check(assess(incomplete).unresolvedPoints.contains(retained),"Complete removal requires its own evidence")
                    var uncleared=predicted;uncleared[captured]=opponent.rawValue
                    check(assess(capture,currentFrame:image(for:uncleared,offset:0.16)).retainedCaptureNeighborPoints.isEmpty,
                          "A confident empty label cannot hide a prisoner that remains in the image")
                    var unknownRemoval=capture;reading(&unknownRemoval,captured,.uncertain,0.65)
                    check(assess(unknownRemoval).retainedCaptureNeighborPoints.isEmpty,"History cannot supply uncertain removal")
                    var competing=capture;reading(&competing,60,color,1);competing.footprints.append(shape(60))
                    check(assess(competing).retainedCaptureNeighborPoints.isEmpty,"Competing move cannot be ranked away")
                    var opposite=capture;reading(&opposite,60,opponent,1)
                    check(assess(opposite).retainedCaptureNeighborPoints.isEmpty,"A second stone of either color blocks reconciliation")
                    var unrelated=comparison;unrelated.possibleChanges.insert(27)
                    check(assess(capture,comparison:unrelated).retainedCaptureNeighborPoints.isEmpty,
                          "Unrelated possible board change remains unresolved")
                    var alias=weak;alias.trackedAssignments=[retained:retained-1]
                    check(assess(alias).retainedCaptureNeighborPoints.isEmpty,"A tracked alias cannot supply retained location")
                    var displacement=capture;displacement.footprints[1]=shape(retained,dx:0.51)
                    check(assess(displacement).retainedCaptureNeighborPoints.isEmpty,"Displaced outline remains contrary evidence")
                    var hand=capture;hand.handObstructed=true
                    check(assess(hand).retainedCaptureNeighborPoints.isEmpty,"Obstructed image cannot supply retention")
                    var lighting=capture;lighting.lightingBlocked=true
                    check(assess(lighting).retainedCaptureNeighborPoints.isEmpty,"Blocked light cannot supply retention")
                }
            }
        }
        for unknownCount in [72,73,100] {
            let prior=Array(repeating:"empty",count:361)
            var o=frame(prior,size:19)
            for p in 0..<unknownCount {reading(&o,p,.uncertain,0.4)}
            reading(&o,180,.white,1);o.footprints=[shape(180,size:19)]
            let result=Policy.reconcile(observation:o,expected:prior,accepted:prior,pendingPoint:nil,expectedPlacementColor:.white)
            check(result.unresolvedPoints.isEmpty && result.retainedPoints.count==unknownCount,"Unchanged fallback has no arbitrary whole-board unknown count cliff")
            let cold=Policy.reconcile(observation:o,expected:prior,accepted:nil,pendingPoint:nil,expectedPlacementColor:.white)
            check(cold.unresolvedPoints.count==unknownCount,"Missing accepted/context prior cannot bootstrap unknown board")
        }
        print("PASS: \(checks) accepted-board transition evidence checks")
    }
}
