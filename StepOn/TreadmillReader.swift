#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
#if canImport(Vision)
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
    static func calories(in image: CGImage) -> Int? { calories(in: pieces(in: image)) }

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
