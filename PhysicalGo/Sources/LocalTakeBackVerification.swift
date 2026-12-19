import Foundation

/// The saved board is the target. Camera readings are separate and expire.
struct LocalTakeBackVerification {
    let target:[Occupancy]
    private let after:Double
    private(set) var camera:[Occupancy]?
    private var frameTime:Double?
    private var firstMatch:Double?
    private var matches=0

    init(target:[Occupancy],after:Double=ProcessInfo.processInfo.systemUptime) {
        self.target=target;self.after=after
    }
    mutating func invalidate() {
        camera=nil;firstMatch=nil;matches=0
    }
    mutating func observe(_ observation:BoardObservation,now:Double) {
        guard let stamp=observation.capturedAt,stamp.isFinite,stamp<=now,now-stamp<1,
              stamp>after,frameTime.map({stamp>$0}) ?? true else {return}
        if let frameTime,stamp-frameTime>0.5 {invalidate()}
        frameTime=stamp
        let size=observation.size
        guard observation.handObstructed == false,!observation.lightingBlocked,
              [9,13,19].contains(size),observation.readings.count==target.count,observation.readings.count==size*size,
              observation.readings.enumerated().allSatisfy({$0.element.row==$0.offset/size && $0.element.col==$0.offset%size}) else {
            invalidate();return
        }
        camera=observation.signature
        guard camera==target else {firstMatch=nil;matches=0;return}
        if firstMatch==nil {firstMatch=stamp}
        matches+=1
    }
    func differences(now:Double=ProcessInfo.processInfo.systemUptime)->[Int] {
        guard let camera,let frameTime,now>=frameTime,now-frameTime<1 else {return []}
        return target.indices.filter{camera[$0] != target[$0]}
    }
    func status(now:Double=ProcessInfo.processInfo.systemUptime)->ReviewBoardVerification.Status {
        guard let camera,let frameTime,now>=frameTime,now-frameTime<1 else {return .waitingForCamera}
        let differences=differences(now:now)
        let different=differences.filter{camera[$0] != .uncertain}
        if !different.isEmpty {return .different(different)}
        if !differences.isEmpty {return .unclear(differences)}
        guard let firstMatch,matches>=5,frameTime-firstMatch>=0.8 else {return .checking}
        return .ready
    }
}
