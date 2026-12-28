@testable import PhysicalGoTestRuntime
import Foundation

// Test instrumentation only. Count missing samples independently of visible changes.
// Model the unlearned foreground test for an inactive tracker with no stone masks.
struct Delta {
    var missing=0, joint=0, interior=0, changed=0, insideCore=0, outsideCore=0
    var core:Int {insideCore+outsideCore}
    var text:String {"\(joint)/\(interior) missing=\(missing) changed=\(changed) cores=\(insideCore)+\(outsideCore)"}
    init(_ a:HandOutlineFrame,_ b:HandOutlineFrame) {
        let n=a.width,wood=b.boundary!
        precondition(a.boundary==wood && n==b.width && a.pixels.count==b.pixels.count)
        var diff=[Bool](repeating:false,count:n*n)
        for i in diff.indices {
            let p=b.pixels[i],q=a.pixels[i],(x,y)=b.grid(i)
            let depth=wood.minimumDepth(x:x,y:y)
            if depth>=0 {
                interior+=1
                if p.valid != q.valid {missing+=1}
                if p.valid && q.valid {joint+=1}
            }
            guard p.valid && q.valid else {continue}
            let r=Double(p.red-q.red),g=Double(p.green-q.green)
            let chroma=sqrt(r*r+g*g+(r+g)*(r+g))
            diff[i]=abs(p.light-q.light)>0.10 || (min(p.light,q.light)>0.08 &&
                (chroma>0.035 || (abs(depth)<=0.45 && chroma>0.020)))
            if depth>=0 && diff[i] {changed+=1}
        }
        for y in 1..<n-1 {for x in 1..<n-1 {
            let i=y*n+x
            guard diff[i] && diff[i+1] && diff[i-1] && diff[i+n] && diff[i-n] else {continue}
            let corners=[i+n+1,i+n-1,i-n+1,i-n-1].filter{diff[$0]}.count
            let p=b.grid(i),depth=wood.minimumDepth(x:p.0,y:p.1)
            if corners==4 || (corners==3 && abs(depth)<=0.35) {
                if depth>=0 {insideCore+=1} else {outsideCore+=1}
            }
        }}
    }
}
