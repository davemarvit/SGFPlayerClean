import Foundation

@main struct ChallengeTransitionDiagnosticTests {
    static func main() {
        var checks=0
        func check(_ condition:Bool,_ message:String) {precondition(condition,message);checks+=1}
        var readings=(0..<361).map {IntersectionReading(row:$0/19,col:$0%19,occupancy:.empty,confidence:1,delta:0)}
        readings[0] = .init(row:0,col:0,occupancy:.uncertain,confidence:0,delta:0)
        var observation=BoardObservation(readings:readings,size:19)
        observation.coveredGridPoints=[0]
        observation.trackedAssignments=[1:0]
        observation.footprints=[.init(row:0,col:1,center:.init(x:0.1,y:0.1),radiusCol:0.5,radiusRow:0.5,quality:0.9)]
        let epoch=UUID()
        let added=AIRecognitionTrace.challengeTransition(point:0,operation:"added",observation:observation,
            expected:"empty",accepted:"empty",previousWeak:false,currentWeak:false,
            opticalOccupied:false,opticalMarked:false,reconcileOccupied:false,
            appearanceChanged:false,appearancePossible:false,appearanceExposed:false,
            restorationProposed:false,restorationQualified:false,restored:false,
            weakRetired:false,fresh:false,positiveChanged:false,
            capturedAt:20,frameID:17,streamEpoch:epoch)
        check(added["operation"] as? String == "added" && added["point"] as? Int == 0,"Transition identity lost")
        let frame=added["frame"] as! [String:Any]
        check(frame["frameID"] as? String == "17" && frame["streamEpoch"] as? String == epoch.uuidString
              && frame["capturedAtUptime"] as? Double == 20,"Exact camera identity lost")
        check(added["coveredGridPoint"] as? Bool == true && added["trackedAlias"] as? Bool == true,"Coverage or alias lost")
        let shapes=added["shapes"] as! [[String:Any]]
        check(shapes.count==1 && shapes[0]["owner"] as? Int == 1 && shapes[0]["coversCrossing"] as? Bool == true,"Crossing shape ownership lost")
        check(Set(added["possibleSources"] as! [String]).isSuperset(of:["covered_grid","shape_covers_crossing"]),"Producer facts lost")
        check(JSONSerialization.isValidJSONObject(added),"Diagnostic is not JSON")
        observation.coveredGridPoints=[];observation.footprints=[];observation.trackedAssignments=[:]
        let cleared=AIRecognitionTrace.challengeTransition(point:0,operation:"cleared",observation:observation,
            expected:"empty",accepted:"empty",previousWeak:true,currentWeak:false,
            opticalOccupied:false,opticalMarked:false,reconcileOccupied:false,
            appearanceChanged:false,appearancePossible:false,appearanceExposed:true,
            restorationProposed:true,restorationQualified:true,restored:true,
            weakRetired:false,fresh:true,positiveChanged:false,
            capturedAt:21,frameID:nil,streamEpoch:nil)
        check((cleared["frame"] as! [String:Any])["status"] as? String == "missing","Borrowed camera identity")
        check(cleared["restored"] as? Bool == true && cleared["restorationQualified"] as? Bool == true,
              "Restoration evidence lost")
        check((cleared["possibleSources"] as! [String]).contains("stabilized_empty_restoration"),"Clear source lost")
        print("PASS: \(checks) challenge-transition diagnostic checks")
    }
}
