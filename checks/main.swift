import Foundation
import FoundationModels
import ImageIO
print("::notice title=model::\(SystemLanguageModel.default.availability)")
for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path), name = url.deletingPathExtension().lastPathComponent
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(s, 0, nil) else { continue }
    let pieces = TreadmillReader.pieces(in: image)
    let want = name.split(separator: "_").last.flatMap { Int($0) }, got = TreadmillReader.calories(in: pieces)
    print("\(got == want ? "ok" : "MISS") \(name) got \(got.map(String.init) ?? "nothing") from \(pieces.map(\.text).joined(separator: " | "))")
}
