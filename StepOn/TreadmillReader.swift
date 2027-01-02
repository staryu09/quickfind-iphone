#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
#if canImport(Vision)
import CoreImage.CIFilterBuiltins
import Vision
#endif

/// Finds the calories on a photo of a treadmill screen.
enum TreadmillReader {
    /// A piece of text and where it sits, in pixels. Only distances matter, so either corner can be the origin.
    struct Piece {
        let text: String
        let box: CGRect
    }

    /// The number belonging to the word "calories": on the same line if possible, else the closest one
    /// directly beside, above or below it. Nil when there is nothing that clearly fits.
    static func calories(in pieces: [Piece]) -> Int? {
        let labels = labels(in: pieces)
        for label in labels {
            if let n = numbers(in: label.text).first { return n }
        }

        var best: (gap: CGFloat, value: Int)?
        for label in labels {
            for piece in pieces {
                guard let value = loneNumber(piece.text) else { continue }
                let across = gap(label.box.minX, label.box.maxX, piece.box.minX, piece.box.maxX)
                let down = gap(label.box.minY, label.box.maxY, piece.box.minY, piece.box.maxY)
                guard across == 0 || down == 0 else { continue }
                let distance = max(across, down)
                // A list can put the number at the far edge of the line. Above or below it is always close.
                let reach: CGFloat = down == 0 ? 20 : 4
                guard distance < max(label.box.height, piece.box.height) * reach else { continue }
                if best == nil || distance < best!.gap { best = (distance, value) }
            }
        }
        return best?.value
    }

    private static func labels(in pieces: [Piece]) -> [Piece] {
        // "Calories per hour" is a rate, not a total.
        let labels = pieces.filter { isLabel($0.text) && !isRate($0.text) }
        // A screen with both active and total calories should give the total.
        let totals = labels.filter { $0.text.lowercased().contains("total") }
        return totals.isEmpty ? labels : totals
    }

    private static func isLabel(_ text: String) -> Bool {
        text.range(of: #"(?i)(calor|k?cals?\b)"#, options: .regularExpression) != nil
    }

    private static func isRate(_ text: String) -> Bool {
        text.range(of: #"(?i)(/\s*h|per\s*h|\bhr\b|hour)"#, options: .regularExpression) != nil
    }

    /// Whole numbers, leaving out times such as 25:30 and distances such as 3.2.
    private static func numbers(in text: String) -> [Int] {
        text.replacingOccurrences(of: #"(?<=\d),(?=\d{3}\b)"#, with: "", options: .regularExpression)
            .split(whereSeparator: { !($0.isNumber || $0 == ":" || $0 == "." || $0 == "%") })
            .compactMap { Int($0.trimmingCharacters(in: CharacterSet(charactersIn: ".:"))) }
            .filter { (1...3000).contains($0) }
    }

    private static func loneNumber(_ text: String) -> Int? {
        // A number with words beside it, such as "Speed 8", belongs to those words. "418 kcal" is fine.
        let bare = text.replacingOccurrences(of: #"(?i)\s*k?cals?\b"#, with: "", options: .regularExpression)
        let found = numbers(in: bare)
        return found.count == 1 && !bare.contains(where: \.isLetter) ? found[0] : nil
    }

    private static func gap(_ a0: CGFloat, _ a1: CGFloat, _ b0: CGFloat, _ b1: CGFloat) -> CGFloat {
        max(0, max(a0, b0) - min(a1, b1))
    }

    #if canImport(Vision)
    static func calories(in image: CGImage) -> Int? {
        let pieces = pieces(in: image)
        if let found = calories(in: pieces) { return found }
        // Glowing segment digits often run together or get missed, so look again right beside the word.
        for label in labels(in: pieces) {
            if let found = closeLook(at: label, among: pieces, in: image).first { return found }
        }
        return nil
    }

    /// Reads just the space above and below a label, several ways, most agreed answer first.
    static func closeLook(at label: Piece, among pieces: [Piece], in image: CGImage) -> [Int] {
        // Stop halfway to the next label on the same row, so the neighbouring number stays out.
        let row = pieces.filter { $0.text.contains(where: \.isLetter) && abs($0.box.midY - label.box.midY) < label.box.height * 1.5 }
        let before = row.map(\.box.midX).filter { $0 < label.box.minX }.max()
        let after = row.map(\.box.midX).filter { $0 > label.box.maxX }.min()
        let left = before.map { ($0 + label.box.midX) / 2 } ?? label.box.minX - label.box.width
        let right = after.map { ($0 + label.box.midX) / 2 } ?? label.box.maxX + label.box.width
        let tall = label.box.height * 6

        let whole = CIImage(cgImage: image)
        let context = CIContext()
        var votes: [Int: Int] = [:]
        for bottom in [label.box.minY - tall, label.box.maxY] {
            let area = CGRect(x: left, y: bottom, width: right - left, height: tall).intersection(whole.extent)
            guard area.width > 20, area.height > 20 else { continue }
            let crop = whole.cropped(to: area)
            for thickness in [0, 0.15, 0.3, 0.45] as [CGFloat] {
                var look = crop
                if thickness > 0 {
                    // Spreads the lit segments until the gaps between them close.
                    let spread = CIFilter.morphologyMaximum()
                    spread.inputImage = crop.applyingFilter("CIMaximumComponent")
                    spread.radius = Float(label.box.height * thickness)
                    look = (spread.outputImage ?? crop).applyingGaussianBlur(sigma: label.box.height * 0.08).cropped(to: area)
                }
                guard let picture = context.createCGImage(look, from: area) else { continue }
                for piece in self.pieces(in: picture) {
                    let text = piece.text.replacingOccurrences(of: " ", with: "")
                    if text.allSatisfy(\.isNumber), let value = Int(text), (1...3000).contains(value) { votes[value, default: 0] += 1 }
                }
            }
        }
        return votes.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.map(\.key)
    }

    static func pieces(in image: CGImage) -> [Piece] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { found in
            guard let text = found.topCandidates(1).first?.string else { return nil }
            return Piece(text: text, box: VNImageRectForNormalizedRect(found.boundingBox, image.width, image.height))
        }
    }
    #endif
}
