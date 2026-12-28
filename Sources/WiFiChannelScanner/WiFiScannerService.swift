import AppKit
import Combine
import CoreLocation
import CoreWLAN
import Foundation
import UniformTypeIdentifiers

@MainActor
final class WiFiScannerService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private enum ScanOutcome: Sendable {
        case success(networks: [WiFiNetworkItem], current: CurrentConnectionInfo?)
        case failure(ErrorKind, String?)
    }

    private enum ErrorKind: Sendable {
        case noInterface
        case poweredOff
        case scanFailed
    }

    @Published var networks: [WiFiNetworkItem] = []
    @Published var currentConnection: CurrentConnectionInfo?
    @Published var isScanning: Bool = false
    @Published var lastUpdated: Date?
    @Published var errorMessage: String?
    @Published var locationStatus: CLAuthorizationStatus
    @Published var autoScanEnabled: Bool = false {
        didSet { configureAutoScan() }
    }
    @Published var autoScanInterval: Double = 5.0 {
        didSet { configureAutoScan() }
    }

    private let locationManager = CLLocationManager()
    private var scanTimer: Timer?
    private var activeScanTask: Task<Void, Never>?
    private var lastErrorKind: ErrorKind?
    private var lastErrorDetail: String?

    var isLocationAuthorized: Bool {
        locationStatus == .authorizedAlways || locationStatus == .authorized
    }

    override init() {
        self.locationStatus = locationManager.authorizationStatus
        super.init()
        locationManager.delegate = self
    }

    deinit {
        scanTimer?.invalidate()
        activeScanTask?.cancel()
    }

    func startInitialScan() {
        if locationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
        scanNow()
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.locationManager.stopUpdatingLocation()
        }
    }

    func openLocationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func localizedErrorMessage(l10n: L10n) -> String? {
        guard let kind = lastErrorKind else { return errorMessage }
        switch kind {
        case .noInterface:
            return l10n.noWiFiInterface
        case .poweredOff:
            return l10n.wifiPoweredOff
        case .scanFailed:
            return lastErrorDetail ?? errorMessage
        }
    }

    private func configureAutoScan() {
        scanTimer?.invalidate()
        scanTimer = nil
        guard autoScanEnabled else { return }
        let interval = max(2.0, autoScanInterval)
        scanTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scanNow()
            }
        }
    }

    func scanNow() {
        guard !isScanning else { return }
        isScanning = true
        activeScanTask?.cancel()

        activeScanTask = Task { [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) {
                Self.performCoreWLANScan()
            }.value

            guard let self, !Task.isCancelled else { return }

            switch outcome {
            case let .success(scannedNetworks, current):
                self.networks = scannedNetworks
                self.currentConnection = current
                self.lastUpdated = Date()
                self.lastErrorKind = nil
                self.lastErrorDetail = nil
                self.errorMessage = nil
            case let .failure(kind, detail):
                self.lastErrorKind = kind
                self.lastErrorDetail = detail
                let fallback = L10n(lang: .english)
                switch kind {
                case .noInterface:
                    self.errorMessage = fallback.noWiFiInterface
                    self.networks = []
                    self.currentConnection = nil
                case .poweredOff:
                    self.errorMessage = fallback.wifiPoweredOff
                    self.networks = []
                case .scanFailed:
                    self.errorMessage = detail
                }
            }
            self.isScanning = false
        }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.locationStatus = newStatus
            if self.isLocationAuthorized {
                self.scanNow()
            }
        }
    }

    // MARK: - CoreWLAN Scanning

    private nonisolated static func performCoreWLANScan() -> ScanOutcome {
        guard let interface = CWWiFiClient.shared().interface() else {
            return .failure(.noInterface, nil)
        }

        let ifaceName = interface.interfaceName ?? "en0"
        let powerOn = interface.powerOn()

        let currentChannelObj = interface.wlanChannel()
        let currentBand = mapBand(currentChannelObj?.channelBand)
        let currentWidth = currentChannelObj.map { mapWidth($0.channelWidth) }
        let currentSSID = interface.ssid()
        let currentBSSID = interface.bssid()
        let currentChNum = currentChannelObj?.channelNumber
        let currentRSSI = powerOn && currentChNum != nil ? interface.rssiValue() : nil
        let currentNoise = powerOn && currentChNum != nil ? interface.noiseMeasurement() : nil
        let txRate = interface.transmitRate()
        let activePhyMode = mapActivePHYMode(interface.activePHYMode(), band: currentBand)
        var currentInfo = CurrentConnectionInfo(
            ssid: currentSSID,
            bssid: currentBSSID,
            channel: currentChNum,
            band: currentBand,
            channelWidth: currentWidth,
            rssi: currentRSSI,
            noise: currentNoise,
            interfaceName: ifaceName,
            transmitRateMbps: txRate > 0 ? txRate : nil,
            powerOn: powerOn,
            security: mapSecurity(interface.security()),
            phyMode: activePhyMode
        )

        guard powerOn else {
            return .failure(.poweredOff, nil)
        }

        do {
            let cwNetworks = try interface.scanForNetworks(withName: nil)
            let sortedCW = cwNetworks.sorted { lhs, rhs in
                if lhs.rssiValue != rhs.rssiValue {
                    return lhs.rssiValue > rhs.rssiValue
                }
                let lCh = lhs.wlanChannel?.channelNumber ?? 0
                let rCh = rhs.wlanChannel?.channelNumber ?? 0
                if lCh != rCh {
                    return lCh < rCh
                }
                return (lhs.bssid ?? "") < (rhs.bssid ?? "")
            }

            var items: [WiFiNetworkItem] = []
            items.reserveCapacity(sortedCW.count)

            for (index, net) in sortedCW.enumerated() {
                let chObj = net.wlanChannel
                let channelNum = chObj?.channelNumber ?? 0
                let band = mapBand(chObj?.channelBand)
                let width = mapWidth(chObj?.channelWidth ?? .width20MHz)
                let bssid = net.bssid
                let ssid = net.ssid

                let isConnected: Bool
                if let cb = currentBSSID, let nb = bssid, !cb.isEmpty, !nb.isEmpty {
                    isConnected = cb.caseInsensitiveCompare(nb) == .orderedSame
                } else if let cs = currentSSID, let ns = ssid, !cs.isEmpty, cs == ns, currentChNum == channelNum {
                    isConnected = true
                } else {
                    isConnected = false
                }

                let stableID: String
                if let bssid, !bssid.isEmpty {
                    stableID = "\(bssid.lowercased())-\(band.rawValue)-\(channelNum)"
                } else {
                    stableID = "anon-\(band.rawValue)-\(channelNum)-\(width.rawValue)-\(net.rssiValue)-\(index)"
                }

                let colorSeed = stableHash(bssid ?? ssid ?? stableID)

                items.append(
                    WiFiNetworkItem(
                        id: stableID,
                        ssid: ssid,
                        bssid: bssid,
                        channel: channelNum,
                        band: band,
                        channelWidth: width,
                        rssi: net.rssiValue,
                        noise: net.noiseMeasurement,
                        security: detectSecurity(for: net),
                        phyMode: detectPHYMode(for: net, band: band),
                        countryCode: net.countryCode,
                        beaconInterval: net.beaconInterval,
                        isIBSS: net.ibss,
                        isCurrentConnection: isConnected,
                        colorIndex: colorSeed
                    )
                )
            }

            // Fallback to matched AP's PHY mode if activePHYMode() returned Unknown
            if (currentInfo.phyMode == nil || currentInfo.phyMode == "Unknown"),
               let matchedConnected = items.first(where: { $0.isCurrentConnection }),
               matchedConnected.phyMode != "Unknown" {
                currentInfo = CurrentConnectionInfo(
                    ssid: currentInfo.ssid,
                    bssid: currentInfo.bssid,
                    channel: currentInfo.channel,
                    band: currentInfo.band,
                    channelWidth: currentInfo.channelWidth,
                    rssi: currentInfo.rssi,
                    noise: currentInfo.noise,
                    interfaceName: currentInfo.interfaceName,
                    transmitRateMbps: currentInfo.transmitRateMbps,
                    powerOn: currentInfo.powerOn,
                    security: currentInfo.security,
                    phyMode: matchedConnected.phyMode
                )
            }

            return .success(networks: items, current: currentInfo)
        } catch {
            return .failure(.scanFailed, error.localizedDescription)
        }
    }

    private nonisolated static func stableHash(_ text: String) -> Int {
        var hash = 5381
        for byte in text.utf8 {
            hash = ((hash << 5) &+ hash) &+ Int(byte)
        }
        return abs(hash)
    }

    private nonisolated static func mapBand(_ band: CWChannelBand?) -> WiFiBand {
        guard let band else { return .unknown }
        switch band {
        case .band2GHz: return .band24GHz
        case .band5GHz: return .band5GHz
        case .band6GHz: return .band6GHz
        default: return .unknown
        }
    }

    private nonisolated static func mapWidth(_ width: CWChannelWidth) -> WiFiChannelWidth {
        switch width {
        case .width20MHz: return .width20MHz
        case .width40MHz: return .width40MHz
        case .width80MHz: return .width80MHz
        case .width160MHz: return .width160MHz
        default: return .width20MHz
        }
    }

    private nonisolated static func mapSecurity(_ security: CWSecurity) -> String {
        switch security {
        case .none: return "Open"
        case .WEP: return "WEP"
        case .wpaPersonal: return "WPA Personal"
        case .wpaPersonalMixed: return "WPA/WPA2 Personal"
        case .wpa2Personal: return "WPA2 Personal"
        case .personal: return "WPA/WPA2/WPA3"
        case .dynamicWEP: return "Dynamic WEP"
        case .wpaEnterprise: return "WPA Enterprise"
        case .wpaEnterpriseMixed: return "WPA/WPA2 Enterprise"
        case .wpa2Enterprise: return "WPA2 Enterprise"
        case .enterprise: return "Enterprise"
        case .wpa3Personal: return "WPA3 Personal"
        case .wpa3Enterprise: return "WPA3 Enterprise"
        case .wpa3Transition: return "WPA2/WPA3"
        case .OWE: return "OWE"
        case .oweTransition: return "OWE Transition"
        default: return "Unknown"
        }
    }

    private nonisolated static func detectSecurity(for network: CWNetwork) -> String {
        let checks: [(CWSecurity, String)] = [
            (.wpa3Enterprise, "WPA3 Enterprise"),
            (.wpa3Personal, "WPA3 Personal"),
            (.wpa3Transition, "WPA2/WPA3"),
            (.wpa2Enterprise, "WPA2 Enterprise"),
            (.wpa2Personal, "WPA2 Personal"),
            (.wpaEnterpriseMixed, "WPA/WPA2 Enterprise"),
            (.wpaPersonalMixed, "WPA/WPA2 Personal"),
            (.wpaEnterprise, "WPA Enterprise"),
            (.wpaPersonal, "WPA Personal"),
            (.OWE, "OWE"),
            (.oweTransition, "OWE Transition"),
            (.dynamicWEP, "Dynamic WEP"),
            (.WEP, "WEP"),
            (.none, "Open")
        ]
        for (sec, label) in checks {
            if network.supportsSecurity(sec) {
                return label
            }
        }
        return "Unknown"
    }

    private nonisolated static func detectPHYMode(for network: CWNetwork, band: WiFiBand) -> String {
        if network.supportsPHYMode(.mode11be) { return "Wi-Fi 7 (802.11be)" }
        if network.supportsPHYMode(.mode11ax) {
            return band == .band6GHz ? "Wi-Fi 6E (802.11ax)" : "Wi-Fi 6 (802.11ax)"
        }
        if network.supportsPHYMode(.mode11ac) { return "Wi-Fi 5 (802.11ac)" }
        if network.supportsPHYMode(.mode11n) { return "Wi-Fi 4 (802.11n)" }
        if network.supportsPHYMode(.mode11a) { return "802.11a" }
        if network.supportsPHYMode(.mode11g) { return "802.11g" }
        if network.supportsPHYMode(.mode11b) { return "802.11b" }
        return "Unknown"
    }

    private nonisolated static func mapActivePHYMode(_ mode: CWPHYMode, band: WiFiBand) -> String {
        switch mode {
        case .mode11be: return "Wi-Fi 7 (802.11be)"
        case .mode11ax: return band == .band6GHz ? "Wi-Fi 6E (802.11ax)" : "Wi-Fi 6 (802.11ax)"
        case .mode11ac: return "Wi-Fi 5 (802.11ac)"
        case .mode11n: return "Wi-Fi 4 (802.11n)"
        case .mode11a: return "802.11a"
        case .mode11g: return "802.11g"
        case .mode11b: return "802.11b"
        default: return "Unknown"
        }
    }

    // MARK: - Channel Scoring & Recommendations

    func recommendations(for band: WiFiBand) -> [ChannelRecommendation] {
        let bandNetworks = networks.filter { $0.band == band }
        switch band {
        case .band24GHz:
            return ChannelGeometry.standard24GHzChannels.map {
                score24GHzChannel($0, networks: bandNetworks)
            }
        case .band5GHz:
            return ChannelGeometry.standard5GHzChannels.map {
                score5GHzChannel($0, networks: bandNetworks)
            }
        case .band6GHz:
            let discovered = Set(bandNetworks.map(\.channel))
            let channels = Set(ChannelGeometry.psc6GHzChannels).union(discovered).sorted()
            return channels.map {
                score6GHzChannel($0, networks: bandNetworks)
            }
        case .unknown:
            return []
        }
    }

    func topRecommendedChannels(for band: WiFiBand, limit: Int = 3) -> [ChannelRecommendation] {
        var candidates = recommendations(for: band)
        if band == .band24GHz {
            // Prefer standard non-overlapping channels (1, 6, 11) for top picks
            let preferred = candidates.filter { ChannelGeometry.nonOverlapping24GHzChannels.contains($0.channel) }
            if !preferred.isEmpty {
                candidates = preferred
            }
        }
        return Array(
            candidates
                .sorted { lhs, rhs in
                    if lhs.score != rhs.score { return lhs.score > rhs.score }
                    if lhs.isDFS != rhs.isDFS { return !lhs.isDFS }
                    if lhs.directAPCount != rhs.directAPCount { return lhs.directAPCount < rhs.directAPCount }
                    if lhs.overlappingAPCount != rhs.overlappingAPCount { return lhs.overlappingAPCount < rhs.overlappingAPCount }
                    return lhs.channel < rhs.channel
                }
                .prefix(limit)
        )
    }

    private func signalPenaltyWeight(rssi: Int) -> Double {
        // Stronger interferers cause greater penalty (0.25 at -95 dBm -> 1.0 at -35 dBm)
        let normalized = Double(min(max(rssi, -95), -35) + 95) / 60.0
        return 0.25 + 0.75 * normalized
    }

    private func score24GHzChannel(_ channel: Int, networks: [WiFiNetworkItem]) -> ChannelRecommendation {
        var penalty: Double = 0
        var directCount = 0
        var overlapCount = 0
        var strongestRSSI: Int?

        for net in networks {
            let distance = abs(net.channel - channel)
            let overlapSpan = net.channelWidth == .width40MHz ? 6 : 4
            guard distance <= overlapSpan else { continue }

            let weight = signalPenaltyWeight(rssi: net.rssi)
            if distance == 0 {
                directCount += 1
                penalty += 22.0 * weight
            } else {
                overlapCount += 1
                let proximity = max(0.2, 1.0 - Double(distance) / Double(overlapSpan + 1))
                // Adjacent-channel interference is often worse than co-channel contention in 2.4 GHz
                penalty += 18.0 * proximity * weight
            }

            if let currentMax = strongestRSSI {
                strongestRSSI = max(currentMax, net.rssi)
            } else {
                strongestRSSI = net.rssi
            }
        }

        let score = max(0, min(100, Int(round(100.0 - penalty))))
        return ChannelRecommendation(
            id: "2.4-\(channel)",
            channel: channel,
            band: .band24GHz,
            score: score,
            directAPCount: directCount,
            overlappingAPCount: overlapCount,
            strongestInterfererRSSI: strongestRSSI,
            isDFS: false
        )
    }

    private func score5GHzChannel(_ channel: Int, networks: [WiFiNetworkItem]) -> ChannelRecommendation {
        var penalty: Double = 0
        var directCount = 0
        var overlapCount = 0
        var strongestRSSI: Int?

        for net in networks {
            let bonded = ChannelGeometry.bonded5GHzChannels(primary: net.channel, width: net.channelWidth)
            guard bonded.contains(channel) else { continue }

            let weight = signalPenaltyWeight(rssi: net.rssi)
            if net.channel == channel {
                directCount += 1
                penalty += 24.0 * weight
            } else {
                overlapCount += 1
                penalty += 16.0 * weight
            }

            if let currentMax = strongestRSSI {
                strongestRSSI = max(currentMax, net.rssi)
            } else {
                strongestRSSI = net.rssi
            }
        }

        let isDFS = ChannelGeometry.isDFS(channel: channel, band: .band5GHz)
        if isDFS {
            // Mild preference for non-DFS channels when interference is otherwise equal
            penalty += 5.0
        }

        let score = max(0, min(100, Int(round(100.0 - penalty))))
        return ChannelRecommendation(
            id: "5-\(channel)",
            channel: channel,
            band: .band5GHz,
            score: score,
            directAPCount: directCount,
            overlappingAPCount: overlapCount,
            strongestInterfererRSSI: strongestRSSI,
            isDFS: isDFS
        )
    }

    private func score6GHzChannel(_ channel: Int, networks: [WiFiNetworkItem]) -> ChannelRecommendation {
        var penalty: Double = 0
        var directCount = 0
        var overlapCount = 0
        var strongestRSSI: Int?

        for net in networks {
            let range = net.channelRange
            guard range.contains(Double(channel)) else { continue }

            let weight = signalPenaltyWeight(rssi: net.rssi)
            if net.channel == channel {
                directCount += 1
                penalty += 22.0 * weight
            } else {
                overlapCount += 1
                penalty += 14.0 * weight
            }

            if let currentMax = strongestRSSI {
                strongestRSSI = max(currentMax, net.rssi)
            } else {
                strongestRSSI = net.rssi
            }
        }

        let score = max(0, min(100, Int(round(100.0 - penalty))))
        return ChannelRecommendation(
            id: "6-\(channel)",
            channel: channel,
            band: .band6GHz,
            score: score,
            directAPCount: directCount,
            overlappingAPCount: overlapCount,
            strongestInterfererRSSI: strongestRSSI,
            isDFS: false
        )
    }

    // MARK: - Export CSV

    func exportCSV(l10n: L10n) {
        let panel = NSSavePanel()
        panel.title = l10n.exportPanelTitle
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.canCreateDirectories = true

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        panel.nameFieldStringValue = "wifi-scan-\(formatter.string(from: Date())).csv"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        var lines: [String] = [
            "SSID,BSSID,Band,Channel,WidthMHz,RSSI_dBm,Noise_dBm,SNR_dB,Security,Standard,Connected"
        ]

        for net in networks {
            let ssidStr = csvEscape(net.displayName(locationAuthorized: isLocationAuthorized, l10n: l10n))
            let bssidStr = csvEscape(net.bssid ?? "")
            let bandStr = csvEscape(net.band.displayName)
            let secStr = csvEscape(net.security)
            let phyStr = csvEscape(net.phyMode)
            let connStr = net.isCurrentConnection ? "Yes" : "No"

            lines.append(
                "\(ssidStr),\(bssidStr),\(bandStr),\(net.channel),\(net.channelWidth.rawValue),\(net.rssi),\(net.noise),\(net.snr),\(secStr),\(phyStr),\(connStr)"
            )
        }

        let csvContent = lines.joined(separator: "\n") + "\n"
        do {
            try csvContent.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            self.lastErrorKind = .scanFailed
            self.lastErrorDetail = error.localizedDescription
            self.errorMessage = error.localizedDescription
        }
    }

    private func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }
}
