import AVFoundation

struct CameraFrameTimestamp:Codable {
    static let safetyMaximumAge:Double = 0.250
    let capturedAt:Double
    let arrivedAt:Double
    let source:String
    let presentationSeconds:Double?
    let capturedAtUnix:Double?
    init(capturedAt:Double,arrivedAt:Double,source:String,presentationSeconds:Double?,capturedAtUnix:Double?=nil) {
        self.capturedAt=capturedAt;self.arrivedAt=arrivedAt;self.source=source
        self.presentationSeconds=presentationSeconds;self.capturedAtUnix=capturedAtUnix
    }
    static func make(_ sample:CMSampleBuffer,clock:CMClock?,arrival:Double,
                     arrivalWall:Double?=nil)->Self {
        let pts=CMSampleBufferGetPresentationTimeStamp(sample)
        if let clock,pts.isNumeric {
            let host=CMClockGetHostTimeClock()
            let converted=CMSyncConvertTime(pts,from:clock,to:host)
            // Sample uptime before reading the host clock. A preemption
            // between the reads can make this exposure older, never newer.
            let uptime=ProcessInfo.processInfo.systemUptime
            let hostNow=CMClockGetTime(host)
            let age=CMTimeGetSeconds(CMTimeSubtract(hostNow,converted))
            // A delayed frame remains old. Replacing a valid stale capture
            // time with callback arrival would defeat downstream freshness gates.
            if age.isFinite,age>=0 {
                let captured=uptime-age
                return .init(capturedAt:captured,arrivedAt:arrival,source:"cameraPresentation",
                    presentationSeconds:CMTimeGetSeconds(pts),capturedAtUnix:arrivalWall.map {$0-(arrival-captured)})
            }
        }
        return .init(capturedAt:arrival,arrivedAt:arrival,source:"callback",presentationSeconds:pts.isNumeric ? CMTimeGetSeconds(pts):nil,capturedAtUnix:arrivalWall)
    }
}
