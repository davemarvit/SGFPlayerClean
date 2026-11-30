import Foundation

/// Requalifies a retained image, never a camera or actuator lease. The caller
/// separately requires current clear-hand, dark, calibrated broker evidence.
struct AppearanceAnchorRecovery {
    struct Agreement {
        let matching:Int
        let compared:Int
        let maximumGridDisplacementCells:Double
        let distributed:Bool
        var qualifies:Bool { compared>=36 && matching*10>=compared*9 && distributed }
    }
    static func gridDisplacement(previousGrid:BoardCalibration,currentGrid:BoardCalibration,width:Int,height:Int)->Double? {
        let size=currentGrid.size
        guard size>=5,previousGrid.size==size,width>0,height>0 else {return nil}
        // A reference-context ID deliberately excludes live tracking adjustment.
        // Independently fence a real shift instead of treating that ID as pose proof.
        var displacement=0.0
        for row in [0,(size-1)/2,size-1] {for col in [0,(size-1)/2,size-1] {
            let a=previousGrid.point(col:Double(col),row:Double(row)),b=currentGrid.point(col:Double(col),row:Double(row))
            let c=currentGrid.point(col:Double(col)+1,row:Double(row)),d=currentGrid.point(col:Double(col),row:Double(row)+1)
            func distance(_ x:ImagePoint,_ y:ImagePoint)->Double {
                hypot((x.x-y.x)*Double(width),(x.y-y.y)*Double(height))
            }
            let spacing=min(distance(b,c),distance(b,d)),shift=distance(a,b)
            guard spacing.isFinite,spacing>0,shift.isFinite else {return nil}
            displacement=max(displacement,shift/spacing)
        }}
        return displacement
    }
    static func compare(previous:GrayFrame,previousGrid:BoardCalibration,previousCells:[String],
                        current:GrayFrame,currentGrid:BoardCalibration,currentCells:[String])->Agreement? {
        let size=currentGrid.size
        guard size>=5,previousGrid.size==size,previousCells.count==size*size,currentCells.count==size*size,
              previous.width==current.width,previous.height==current.height else {return nil}
        guard let displacement=gridDisplacement(previousGrid:previousGrid,currentGrid:currentGrid,
            width:current.width,height:current.height),displacement<=0.20 else {return nil}
        var matching=0,compared=0,zoneMatches=Array(repeating:0,count:9),zoneCounts=zoneMatches
        for point in currentCells.indices where previousCells[point]==currentCells[point] {
            guard let a=HistoryAppearancePatch.sample(previous,previousGrid,point),
                  let b=HistoryAppearancePatch.sample(current,currentGrid,point) else {return nil}
            let zone=min(2,(point/size)*3/size)*3+min(2,(point%size)*3/size)
            let same=a.matches(b)
            // A broad majority cannot hide removal or displacement of a known
            // unchanged stone, even when its new raw reading is UNKNOWN.
            guard currentCells[point]=="empty" || same || !a.hasCoherentChange(to:b) else {return nil}
            compared+=1;zoneCounts[zone]+=1
            if same {matching+=1;zoneMatches[zone]+=1}
        }
        let distributed=(0..<9).allSatisfy {zoneCounts[$0]>=4 && zoneMatches[$0]*5>=zoneCounts[$0]*4}
        return .init(matching:matching,compared:compared,maximumGridDisplacementCells:displacement,distributed:distributed)
    }
}
