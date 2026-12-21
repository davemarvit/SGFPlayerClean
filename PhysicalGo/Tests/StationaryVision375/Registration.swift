@testable import PhysicalGoTestRuntime
import Vision
import Foundation
import CoreGraphics
func output(_ d:[String:Any]){
    let data=try! JSONSerialization.data(withJSONObject:d)
    print(String(decoding:data,as:UTF8.self))
}
struct Registration {
    let anchor:CGImage
    let grid:BoardCalibration
    func drift(_ image:CGImage,projective:Bool)->Double? {
        let handler=VNImageRequestHandler(cgImage:image,options:[:])
        do {
            if !projective {
                let request=VNTranslationalImageRegistrationRequest(targetedCGImage:anchor,options:[:])
                try handler.perform([request])
                guard let v=request.results?.first?.alignmentTransform else {return nil}
                return hypot(v.tx,v.ty)
            }
            let request=VNHomographicImageRegistrationRequest(targetedCGImage:anchor,options:[:])
            try handler.perform([request])
            guard let m=request.results?.first?.warpTransform else {return nil}
            var worst=0.0
            for x in [0,9,18] {for y in [0,9,18] {
                let p=grid.point(col:Double(x),row:Double(y))
                let u=Float(p.x*Double(image.width)),v=Float((1-p.y)*Double(image.height))
                let q=m*SIMD3<Float>(u,v,1)
                guard q.z>0,q.z.isFinite else {return nil}
                let delta=Double(hypot(q.x/q.z-u,q.y/q.z-v))
                guard delta.isFinite else {return nil}
                worst=max(worst,delta)
            }}
            return worst
        } catch {return nil}
    }
}
