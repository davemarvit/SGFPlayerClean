import Foundation
// Only unrelated containing types are stubbed; the real wire contract is compiled.
struct ImagePoint: Codable, Equatable { let x: Double; let y: Double }
struct FileReadProvenance: Codable {}
@main struct TimingStatusContractTests {
    static func main() throws {
        let saved=try JSONDecoder().decode(PhysicalGuidanceContract.FirstHealthSnapshot.self,
            from:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1])))
        let status=try JSONDecoder().decode(PhysicalGuidanceContract.DriverStatus.self,from:saved.statusBytes!)
        var thermal=status.thermal!
        let consumedAge=saved.observedAtUnix-status.updatedAtUnix
        precondition(saved.thermalRejection=="expiredCausalAge")
        precondition(thermal.sampleAgeUpperMs!+consumedAge*1000>750)
        precondition(thermal.admissible(statusAge:consumedAge,updatedAtUnix:status.updatedAtUnix))
        precondition(PhysicalGuidanceContract.driverStatusMaxAgeSeconds==5)
        thermal.receivedAtUnix=1000;thermal.sampleAgeUpperMs=0
        precondition(thermal.admissible(statusAge:5,updatedAtUnix:1000))
        precondition(!thermal.admissible(statusAge:5.001,updatedAtUnix:1000))
        precondition(!thermal.admissible(statusAge:-0.001,updatedAtUnix:1000))
        precondition(!thermal.admissible(statusAge:.nan,updatedAtUnix:1000))
        thermal.unavailableReason="stale"
        precondition(!thermal.admissible(statusAge:0,updatedAtUnix:1000))
        thermal.unavailableReason=nil;thermal.baseC=50
        precondition(!thermal.admissible(statusAge:0,updatedAtUnix:1000))
        thermal.baseC=18;thermal.receivedAtUnix=1001
        precondition(!thermal.admissible(statusAge:0,updatedAtUnix:1000))
        var admission=PhysicalMotorAdmission()
        admission.reduce(.motorRequest(at:0))
        let first=PhysicalMotorAdmission.Monitor(session:"ABCDEF01",generation:1,epoch:1,sequence:1,acquiredAfter:10)
        let next=PhysicalMotorAdmission.Monitor(session:"ABCDEF01",generation:1,epoch:1,sequence:2,acquiredAfter:10.2)
        admission.observeMonitor(first,now:11)
        admission.observeMonitor(next,now:11.2)
        precondition(!admission.armingTimedOut(now:12.1,transientRecovery:false,currentMonitor:next))
        precondition(admission.armingTimedOut(now:15.3,transientRecovery:false,currentMonitor:next))
        precondition(admission.armingTimedOut(now:16,transientRecovery:false,currentMonitor:next))
        print("R50 consumed-status replay, native timing boundaries and cold-admission status delay passed")
    }
}
