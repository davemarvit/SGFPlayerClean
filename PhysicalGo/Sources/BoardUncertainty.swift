import Foundation

/// Detects broad visibility loss from current classifications only. Historical
/// labels may explain isolated UNKNOWN points, but cannot explain a large
/// contiguous occlusion or a mostly unreadable frame.
enum BoardUncertainty {
    static func blocks(_ unknown:Set<Int>,size:Int)->Bool {
        guard size>0 else {return true}
        if unknown.count>size*size/3 {return true}
        var remaining=unknown
        var largest=0
        while let seed=remaining.first {
            remaining.remove(seed)
            var component=[seed],count=0
            while let point=component.popLast() {
                count+=1
                let row=point/size,col=point%size
                for neighbor in [col>0 ? point-1:nil,col+1<size ? point+1:nil,
                                 row>0 ? point-size:nil,row+1<size ? point+size:nil].compactMap({$0}) {
                    if remaining.remove(neighbor) != nil {component.append(neighbor)}
                }
            }
            largest=max(largest,count)
        }
        return largest>max(12,size*2)
    }
}
