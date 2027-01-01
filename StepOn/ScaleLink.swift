import CoreBluetooth
import Foundation
import Observation

/// Finds the scale once, then leaves a connection request open with iOS for good.
/// Stepping on wakes the scale, iOS connects, and the app is woken to take the reading.
@Observable
final class ScaleLink: NSObject {
    enum Phase: Equatable {
        case idle, bluetoothOff, notAllowed
        case searching, waiting, connected
        case weighing(Double)
    }

    struct Candidate: Identifiable, Equatable {
        let id: UUID
        let name: String
    }

    private(set) var phase: Phase = .idle
    private(set) var scaleID: UUID?
    private(set) var scaleName: String
    /// Devices that speak the right service but are not named like a scale.
    private(set) var candidates: [Candidate] = []
    private(set) var log: [String] = []

    @ObservationIgnored var onWeight: (Double) -> Void = { _ in }

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var scale: CBPeripheral?
    @ObservationIgnored private var seen: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var session: QNSession?
    @ObservationIgnored private var channels: [QNSession.Channel: CBCharacteristic] = [:]
    @ObservationIgnored private var wantsSearch = false
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let logFile: URL

    private static let services = [CBUUID(string: "FFE0"), CBUUID(string: "FFF0")]
    private static let names = ["qn-scale", "renpho", "es-26m"]

    init(defaults: UserDefaults = .standard, folder: URL = .applicationSupportDirectory) {
        self.defaults = defaults
        scaleID = defaults.string(forKey: "scaleID").flatMap(UUID.init(uuidString:))
        scaleName = defaults.string(forKey: "scaleName") ?? "Scale"
        logFile = folder.appending(path: "scale-log.txt")
        super.init()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let text = try? String(contentsOf: logFile, encoding: .utf8) {
            log = text.split(separator: "\n").map(String.init)
        }
    }

    /// Call at every launch, including when iOS starts the app in the background.
    func start() {
        guard scaleID != nil else { return }
        note("App started")
        openCentral()
    }

    func search() {
        wantsSearch = true
        candidates = []
        phase = .searching
        if central == nil { openCentral() } else { beginSearch() }
    }

    func stopSearch() {
        wantsSearch = false
        central?.stopScan()
        if phase == .searching { phase = .idle }
    }

    func choose(_ candidate: Candidate) {
        guard let p = seen[candidate.id] else { return }
        adopt(p, name: candidate.name)
    }

    func forget() {
        if let scale { central?.cancelPeripheralConnection(scale) }
        central?.stopScan()
        scale = nil
        scaleID = nil
        session = nil
        defaults.removeObject(forKey: "scaleID")
        defaults.removeObject(forKey: "scaleFactor")
        phase = .idle
        note("Scale forgotten")
    }

    // MARK: Connecting

    private func openCentral() {
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: nil,
                                   options: [CBCentralManagerOptionRestoreIdentifierKey: "step-on.scale"])
    }

    private func beginSearch() {
        guard let central, central.state == .poweredOn else { return }
        phase = .searching
        note("Searching")
        central.scanForPeripherals(withServices: nil, options: nil)
    }

    private func adopt(_ p: CBPeripheral, name: String) {
        wantsSearch = false
        central?.stopScan()
        scale = p
        scaleID = p.identifier
        scaleName = name
        candidates = []
        defaults.set(p.identifier.uuidString, forKey: "scaleID")
        defaults.set(name, forKey: "scaleName")
        note("Using \(name)")
        listen()
    }

    /// Asks iOS to connect whenever the scale next wakes. The request has no time limit.
    private func listen() {
        guard let central, central.state == .poweredOn, let scaleID else { return }
        if scale?.identifier != scaleID {
            scale = central.retrievePeripherals(withIdentifiers: [scaleID]).first
        }
        guard let scale else {
            // iOS has forgotten it, which can follow a reset of network settings.
            note("iOS no longer knows this scale, searching again")
            wantsSearch = true
            beginSearch()
            return
        }
        scale.delegate = self
        if scale.state == .connected {
            phase = .connected
            scale.discoverServices(Self.services)
        } else {
            phase = .waiting
            central.connect(scale, options: nil)
        }
    }

    private func perform(_ actions: [QNSession.Action]) {
        for action in actions {
            switch action {
            case .write(let bytes, let channel):
                guard let scale, let c = channels[channel] ?? channels[.config] else {
                    note("No channel to write to")
                    continue
                }
                note("> \(Self.hex(bytes))")
                let type: CBCharacteristicWriteType =
                    c.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
                scale.writeValue(Data(bytes), for: c, type: type)
            case .live(let kg):
                phase = .weighing(kg)
            case .final(let kg):
                note("Final weight \(String(format: "%.2f", kg)) kg")
                phase = .connected
                onWeight(kg)
            case .unknown(let code):
                note("Unknown message \(Self.hex([code]))")
            }
        }
    }

    // MARK: Log

    /// Kept on disk so that what happened in the background can be read later.
    private func note(_ text: String) {
        log.append("\(Self.clock.string(from: .now)) \(text)")
        if log.count > 500 { log.removeFirst(log.count - 400) }
        try? log.joined(separator: "\n").write(to: logFile, atomically: true, encoding: .utf8)
    }

    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static func hex(_ b: [UInt8]) -> String {
        b.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

// MARK: - Finding and connecting

extension ScaleLink: CBCentralManagerDelegate {
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        note("Woken by iOS")
        let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] ?? []
        scale = restored.first { $0.identifier == scaleID }
        scale?.delegate = self
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if wantsSearch { beginSearch() } else { listen() }
        case .unauthorized:
            phase = .notAllowed
        case .poweredOff, .unsupported:
            phase = .bluetoothOff
            session = nil
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        if let name, Self.names.contains(where: name.lowercased().contains) {
            adopt(peripheral, name: name)
        } else if services.contains(where: Self.services.contains),
                  !candidates.contains(where: { $0.id == peripheral.identifier }) {
            seen[peripheral.identifier] = peripheral
            candidates.append(Candidate(id: peripheral.identifier, name: name ?? "Unnamed device"))
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        note("Connected")
        phase = .connected
        session = nil
        channels = [:]
        peripheral.delegate = self
        peripheral.discoverServices(Self.services)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        note("Could not connect: \(error?.localizedDescription ?? "no reason given")")
        if peripheral.identifier == scaleID { listen() }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        note("Disconnected")
        session = nil
        if peripheral.identifier == scaleID { listen() }
    }
}

// MARK: - Talking to the scale

extension ScaleLink: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let found = peripheral.services ?? []
        if found.isEmpty { note("No scale service found") }
        for service in found { peripheral.discoverCharacteristics(nil, for: service) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        let list = service.characteristics ?? []
        note("Service \(service.uuid.uuidString): \(list.map(\.uuid.uuidString).joined(separator: " "))")
        guard session == nil else { return }

        func find(_ id: String) -> CBCharacteristic? { list.first { $0.uuid == CBUUID(string: id) } }
        let saved = defaults.double(forKey: "scaleFactor")
        let factor = saved > 0 ? saved : 100

        if let weight = find("FFE1") {
            session = QNSession(layout: .ffe0, factor: factor)
            channels[.config] = find("FFE3")
            channels[.time] = find("FFE4")
            peripheral.setNotifyValue(true, for: weight)
        } else if let weight = find("FFF1") {
            session = QNSession(layout: .fff0, factor: factor)
            channels[.config] = find("FFF2")
            peripheral.setNotifyValue(true, for: weight)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error { note("Could not listen for weights: \(error.localizedDescription)") }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value, session != nil else { return }
        let bytes = [UInt8](data)
        // Live frames arrive several times a second, so only the others are logged in full.
        if bytes.first != 0x10 { note("< \(Self.hex(bytes))") }

        let actions = session?.receive(bytes, now: .now) ?? []
        if actions.contains(where: { if case .final = $0 { true } else { false } }) { note("< \(Self.hex(bytes))") }
        perform(actions)

        if bytes.first == 0x12, let factor = session?.factor {
            defaults.set(factor, forKey: "scaleFactor")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self else { return }
                self.perform(self.session?.timeIfStillNeeded(now: .now) ?? [])
            }
        }
    }
}
