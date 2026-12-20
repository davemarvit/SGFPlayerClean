import Foundation

let width = Int(CommandLine.arguments[1])!
let height = Int(CommandLine.arguments[2])!
let count = width * height
let input = FileHandle.standardInput
let output = FileHandle.standardOutput

func readPlane() throws -> CameraTileDifference.Plane? {
    var data = Data()
    while data.count < count {
        guard let chunk = try input.read(upToCount: count - data.count), !chunk.isEmpty else { break }
        data.append(chunk)
    }
    if data.isEmpty { return nil }
    guard data.count == count else { fatalError("Short plane") }
    return .init(pixels: Array(data), width: width, height: height)
}

while let baseline = try readPlane() {
    guard let current = try readPlane(),
          let result = CameraTileDifference.compare(current: current, previous: nil, reference: baseline).reference
    else { fatalError("Missing comparison") }
    let row = [result.mean, result.peakTileMean, Double(result.peakPixelDifference)].map { String($0) }
    output.write(Data((row.joined(separator: ",") + "\n").utf8))
    output.write(Data((result.tileSums.map(String.init).joined(separator: ",") + "\n").utf8))
}
