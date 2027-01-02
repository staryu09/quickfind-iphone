import Foundation
import ImageIO
for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path), name = url.deletingPathExtension().lastPathComponent
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(s, 0, nil) else { continue }
    let pieces = TreadmillReader.pieces(in: image)
    let want = name.split(separator: "_").last.flatMap { Int($0) }, got = TreadmillReader.calories(in: image)
    let looks = pieces.filter { $0.text.uppercased().contains("CAL") }.map { TreadmillReader.closeLook(at: $0, among: pieces, in: image) }
    print("::notice::\(got == want ? "ok" : "MISS") \(name) got \(got.map(String.init) ?? "nothing") closer \(looks) from \(pieces.map(\.text).joined(separator: " | "))")
}
