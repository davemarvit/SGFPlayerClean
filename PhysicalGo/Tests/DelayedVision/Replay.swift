@testable import PhysicalGoTestRuntime
import Foundation

@main struct Replay {
    typealias Outline = HandOutlineTracker
    typealias Fixture = HandOutlineRecordedTests
    static let root=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures",isDirectory:true)
    // Measured November 25 wood, reused for prior grid-space samples as a sensitivity case.
    static let measured=HandBoardBoundary(size:19,vertices:[.init(x:-0.6642,y:-0.5702),.init(x:18.595,y:-0.5964),
        .init(x:18.6244,y:18.5844),.init(x:-0.6348,y:18.5637)])!
    static func main() throws {
        setbuf(stdout,nil)
        try compare()
        try photos()
        for name in ["HandOutline","A18HandOutline","A19RemovalHandOutline","ClockCatchUpLoss/Outline"] {
            let (manifest,frames)=try Fixture.samples(folder:root.appendingPathComponent(name),boundary:measured)
            let obs=Dictionary(uniqueKeysWithValues:manifest.frames.map{($0.index,$0)})
            for group in manifest.groups {
                var tracker=Outline()
                for i in group.indices {
                    let f=frames[i]!,o=obs[i]!
                    let quiet=tracker.quietForPoseWait(f,at:o.time,source:o.source)
                    var stalled=tracker
                    let withheld=stalled.interruptWithdrawal()
                    precondition(withheld.obstructed==nil && withheld.estimate==nil)
                    let active=tracker.checkpoint.active
                    let delta=tracker.checkpoint.background.map{Delta($0,f)}
                    let result=tracker.observe(f,pose:o.pose,at:o.time,source:o.source,requireResolvedPose:true)
                    func code(_ b:Bool?) -> String {b==nil ? "?":b==true ? "H":"-"}
                    print("row",group.name,i,Int(((o.time-group.lower)*1000).rounded()),
                          code(o.pose?.obstructed(size:19,boundary:measured)),active ? 1:0,quiet ? 1:0,
                          code(result.obstructed),delta?.text ?? "none",result.reason,separator:"\t")
                }
            }
        }
    }
}
