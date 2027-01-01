import Foundation

/// The conversation an ES-26M (a "QN-Scale") has with a phone, as plain bytes in and actions out.
/// Nothing here touches Bluetooth, so it can be tested on any computer.
///
/// 1. The scale says hello with a 0x12 frame, which also says how weights are scaled.
/// 2. The phone answers with 0x13 (use kilograms) and the scale confirms with 0x14.
/// 3. The phone sends the time, then the scale streams 0x10 weight frames until one is final.
struct QNSession {
    /// Which of the two Bluetooth layouts the scale uses. The ES-26M has been seen with FFE0.
    enum Layout { case ffe0, fff0 }

    /// FFE0 scales take settings and the time on separate channels. FFF0 scales share one.
    enum Channel { case config, time }

    enum Action: Equatable {
        case write([UInt8], Channel)
        case live(Double)
        case final(Double)
        case unknown(UInt8)
    }

    /// The scale counts seconds from here rather than from 1970.
    private static let epoch: TimeInterval = 946_702_800

    let layout: Layout
    /// Raw weight divided by this is kilograms: 100 or 10.
    private(set) var factor: Double
    private(set) var timeSent = false
    private var type: UInt8?
    private var configured = false
    private var lastFinal: Double?

    init(layout: Layout, factor: Double) {
        self.layout = layout
        self.factor = factor
    }

    mutating func receive(_ b: [UInt8], now: Date) -> [Action] {
        guard b.count >= 3 else { return [] }
        if type == nil { type = b[2] }

        switch b[0] {
        case 0x12:
            guard b.count > 10 else { return [] }
            factor = b[10] == 1 ? 100 : 10
            guard !configured else { return [] }
            configured = true
            return [.write(Self.sealed([0x13, 0x09, type ?? 0, 0x01, 0x10, 0, 0, 0]), .config)]
        case 0x14:
            timeSent = true
            if layout == .ffe0 { return [.write(shortTime(now), .time)] }
            return [.write(Self.sealed([0x20, 0x08, type ?? 0] + seconds(now)), .config)]
        case 0x10:
            return weight(b)
        default:
            return [.unknown(b[0])]
        }
    }

    /// Some versions may never confirm the settings. Send the time anyway so the weighing carries on.
    mutating func timeIfStillNeeded(now: Date) -> [Action] {
        guard configured, !timeSent else { return [] }
        timeSent = true
        return [.write(shortTime(now), .time)]
    }

    private mutating func weight(_ b: [UInt8]) -> [Action] {
        let raw: Int
        let isFinal: Bool
        if b.count >= 12, factor == 10, b[4] <= 2 {
            // Newer layout: unit, state, weight.
            raw = Int(b[5]) << 8 | Int(b[6])
            isFinal = type == 0xFF ? b[4] == 2 : b[4] >= 1
        } else {
            // ES-26M layout: weight, state.
            guard b.count >= 6 else { return [] }
            raw = Int(b[3]) << 8 | Int(b[4])
            isFinal = b[5] == 1
        }

        var kg = Double(raw) / factor
        if kg >= 250 { kg /= 10 }

        guard isFinal else {
            // Someone stepped off or swapped over, so the next final weight is a new one.
            if let last = lastFinal, abs(kg - last) > 2 { lastFinal = nil }
            return [.live(kg)]
        }

        var actions: [Action] = []
        if type == 0xFF { actions.append(.write(Self.sealed([0x1F, 0x05, 0xFF, 0x10]), .config)) }
        // The scale repeats its final frame many times. Report it once.
        if lastFinal == nil, kg > 5 {
            lastFinal = kg
            actions.append(.final(kg))
        }
        return actions
    }

    private func seconds(_ now: Date) -> [UInt8] {
        let t = UInt32(max(0, now.timeIntervalSince1970 - Self.epoch))
        return (0..<4).map { UInt8(truncatingIfNeeded: t >> (8 * UInt32($0))) }
    }

    private func shortTime(_ now: Date) -> [UInt8] { [0x02] + seconds(now) }

    /// Adds the checksum: every byte summed, lowest eight bits kept.
    private static func sealed(_ b: [UInt8]) -> [UInt8] { b + [b.reduce(0, &+)] }
}
