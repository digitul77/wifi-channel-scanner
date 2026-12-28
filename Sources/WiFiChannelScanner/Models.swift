import Foundation
import SwiftUI

enum WiFiBand: String, CaseIterable, Identifiable, Hashable, Sendable {
    case band24GHz = "2.4 GHz"
    case band5GHz = "5 GHz"
    case band6GHz = "6 GHz"
    case unknown = "Unknown"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var shortName: String {
        switch self {
        case .band24GHz: return "2.4 GHz"
        case .band5GHz: return "5 GHz"
        case .band6GHz: return "6 GHz"
        case .unknown: return "Unknown"
        }
    }

    var sortOrder: Int {
        switch self {
        case .band24GHz: return 0
        case .band5GHz: return 1
        case .band6GHz: return 2
        case .unknown: return 3
        }
    }
}

enum WiFiChannelWidth: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case width20MHz = 20
    case width40MHz = 40
    case width80MHz = 80
    case width160MHz = 160

    var id: Int { rawValue }

    var label: String {
        "\(rawValue) MHz"
    }
}

enum BandFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all = "All"
    case band24 = "2.4 GHz"
    case band5 = "5 GHz"
    case band6 = "6 GHz"

    var id: String { rawValue }

    func matches(_ band: WiFiBand) -> Bool {
        switch self {
        case .all: return true
        case .band24: return band == .band24GHz
        case .band5: return band == .band5GHz
        case .band6: return band == .band6GHz
        }
    }

    func label(l10n: L10n) -> String {
        switch self {
        case .all: return l10n.allBands
        case .band24: return "2.4 GHz"
        case .band5: return "5 GHz"
        case .band6: return "6 GHz"
        }
    }
}

enum SortOption: String, CaseIterable, Identifiable, Hashable, Sendable {
    case signal
    case channel
    case ssid
    case width

    var id: String { rawValue }

    func label(l10n: L10n) -> String {
        switch self {
        case .signal: return l10n.sortBySignal
        case .channel: return l10n.sortByChannel
        case .ssid: return l10n.sortBySSID
        case .width: return l10n.sortByWidth
        }
    }
}

enum ChannelGeometry {
    static let standard24GHzChannels: [Int] = Array(1...13)

    static let nonOverlapping24GHzChannels: [Int] = [1, 6, 11]

    static let standard5GHzChannels: [Int] = [
        36, 40, 44, 48,
        52, 56, 60, 64,
        100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 144,
        149, 153, 157, 161, 165
    ]

    static let psc6GHzChannels: [Int] = [
        5, 21, 37, 53, 69, 85, 101, 117, 133, 149, 165, 181, 197, 213, 229
    ]

    static let dfs5GHzChannels: Set<Int> = [
        52, 56, 60, 64,
        100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 144
    ]

    static let groups5GHz40: [[Int]] = [
        [36, 40], [44, 48],
        [52, 56], [60, 64],
        [100, 104], [108, 112], [116, 120], [124, 128], [132, 136], [140, 144],
        [149, 153], [157, 161]
    ]

    static let groups5GHz80: [[Int]] = [
        [36, 40, 44, 48],
        [52, 56, 60, 64],
        [100, 104, 108, 112],
        [116, 120, 124, 128],
        [132, 136, 140, 144],
        [149, 153, 157, 161]
    ]

    static let groups5GHz160: [[Int]] = [
        [36, 40, 44, 48, 52, 56, 60, 64],
        [100, 104, 108, 112, 116, 120, 124, 128]
    ]

    static func bonded5GHzChannels(primary: Int, width: WiFiChannelWidth) -> [Int] {
        switch width {
        case .width20MHz:
            return [primary]
        case .width40MHz:
            if let group = groups5GHz40.first(where: { $0.contains(primary) }) {
                return group
            }
            return [primary]
        case .width80MHz:
            if let group = groups5GHz80.first(where: { $0.contains(primary) }) {
                return group
            }
            return [primary]
        case .width160MHz:
            if let group = groups5GHz160.first(where: { $0.contains(primary) }) {
                return group
            }
            return [primary]
        }
    }

    static func isDFS(channel: Int, band: WiFiBand) -> Bool {
        band == .band5GHz && dfs5GHzChannels.contains(channel)
    }

    static func frequencyMHz(channel: Int, band: WiFiBand) -> Int? {
        switch band {
        case .band24GHz:
            if channel == 14 { return 2484 }
            if (1...13).contains(channel) { return 2407 + channel * 5 }
            return nil
        case .band5GHz:
            guard channel > 0 else { return nil }
            return 5000 + channel * 5
        case .band6GHz:
            guard channel > 0 else { return nil }
            return 5950 + channel * 5
        case .unknown:
            return nil
        }
    }
}

struct WiFiNetworkItem: Identifiable, Hashable, Sendable {
    let id: String
    let ssid: String?
    let bssid: String?
    let channel: Int
    let band: WiFiBand
    let channelWidth: WiFiChannelWidth
    let rssi: Int
    let noise: Int
    let security: String
    let phyMode: String
    let countryCode: String?
    let beaconInterval: Int
    let isIBSS: Bool
    let isCurrentConnection: Bool
    let colorIndex: Int

    static let palette: [Color] = [
        Color(red: 0.20, green: 0.58, blue: 0.96), // Blue
        Color(red: 0.16, green: 0.74, blue: 0.56), // Mint / Emerald
        Color(red: 0.96, green: 0.56, blue: 0.18), // Orange
        Color(red: 0.68, green: 0.42, blue: 0.95), // Purple
        Color(red: 0.93, green: 0.32, blue: 0.46), // Rose
        Color(red: 0.12, green: 0.72, blue: 0.82), // Cyan
        Color(red: 0.88, green: 0.72, blue: 0.14), // Amber
        Color(red: 0.42, green: 0.78, blue: 0.28), // Lime
        Color(red: 0.90, green: 0.36, blue: 0.74), // Pink
        Color(red: 0.38, green: 0.48, blue: 0.94), // Indigo
        Color(red: 0.95, green: 0.42, blue: 0.28), // Coral
        Color(red: 0.24, green: 0.66, blue: 0.64)  // Teal
    ]

    var color: Color {
        Self.palette[abs(colorIndex) % Self.palette.count]
    }

    var snr: Int {
        guard noise < 0 else { return max(0, rssi + 95) }
        return max(0, rssi - noise)
    }

    var signalPercent: Int {
        // Map typical Wi-Fi RSSI range (-95 dBm -> 0%, -35 dBm -> 100%)
        let clamped = min(max(rssi, -95), -35)
        return Int(round(Double(clamped + 95) / 60.0 * 100.0))
    }

    var signalBars: Int {
        switch rssi {
        case (-55)...0: return 4
        case (-67)..<(-55): return 3
        case (-78)..<(-67): return 2
        case (-88)..<(-78): return 1
        default: return 0
        }
    }

    var signalColor: Color {
        switch rssi {
        case (-55)...0: return .green
        case (-68)..<(-55): return .mint
        case (-78)..<(-68): return .orange
        default: return .red
        }
    }

    var isDFS: Bool {
        ChannelGeometry.isDFS(channel: channel, band: band)
    }

    func qualityLabel(l10n: L10n) -> String {
        switch rssi {
        case (-55)...0: return l10n.signalExcellent
        case (-67)..<(-55): return l10n.signalGood
        case (-78)..<(-67): return l10n.signalFair
        default: return l10n.signalWeak
        }
    }

    func displayName(locationAuthorized: Bool, l10n: L10n) -> String {
        if let ssid, !ssid.isEmpty {
            return ssid
        }
        return locationAuthorized ? l10n.hiddenNetwork : l10n.redactedSSID
    }

    func displayBSSID(locationAuthorized: Bool, l10n: L10n) -> String {
        if let bssid, !bssid.isEmpty {
            return bssid.uppercased()
        }
        return locationAuthorized ? "—" : l10n.locationOffBSSID
    }

    var channelRange: ClosedRange<Double> {
        switch band {
        case .band24GHz:
            let halfSpan: Double = channelWidth == .width40MHz ? 4.0 : 2.0
            return (Double(channel) - halfSpan)...(Double(channel) + halfSpan)
        case .band5GHz:
            let bonded = ChannelGeometry.bonded5GHzChannels(primary: channel, width: channelWidth)
            let minCh = Double(bonded.min() ?? channel) - 2.0
            let maxCh = Double(bonded.max() ?? channel) + 2.0
            return minCh...maxCh
        case .band6GHz:
            let halfSpan: Double
            switch channelWidth {
            case .width20MHz: halfSpan = 2.0
            case .width40MHz: halfSpan = 4.0
            case .width80MHz: halfSpan = 8.0
            case .width160MHz: halfSpan = 16.0
            }
            return (Double(channel) - halfSpan)...(Double(channel) + halfSpan)
        case .unknown:
            return (Double(channel) - 2.0)...(Double(channel) + 2.0)
        }
    }

    var channelSpanDescription: String {
        switch band {
        case .band24GHz:
            let lower = max(1, Int(ceil(channelRange.lowerBound)))
            let upper = min(14, Int(floor(channelRange.upperBound)))
            return "Ch \(channel) (\(lower)–\(upper), \(channelWidth.label))"
        case .band5GHz:
            let bonded = ChannelGeometry.bonded5GHzChannels(primary: channel, width: channelWidth)
            if bonded.count > 1, let first = bonded.first, let last = bonded.last {
                return "Ch \(channel) (\(first)–\(last), \(channelWidth.label))"
            }
            return "Ch \(channel) (\(channelWidth.label))"
        case .band6GHz:
            return "Ch \(channel) (\(channelWidth.label))"
        case .unknown:
            return "Ch \(channel)"
        }
    }
}

struct CurrentConnectionInfo: Hashable, Sendable {
    let ssid: String?
    let bssid: String?
    let channel: Int?
    let band: WiFiBand
    let channelWidth: WiFiChannelWidth?
    let rssi: Int?
    let noise: Int?
    let interfaceName: String
    let transmitRateMbps: Double?
    let powerOn: Bool
    let security: String?
    let phyMode: String?

    /// Concise display label such as "Wi-Fi 7", "Wi-Fi 6E", "Wi-Fi 6", "Wi-Fi 5", "Wi-Fi 4", or IEEE mode.
    var shortStandardLabel: String? {
        guard let phyMode, !phyMode.isEmpty, phyMode != "Unknown" else { return nil }
        if let parenIndex = phyMode.firstIndex(of: "(") {
            return phyMode[..<parenIndex].trimmingCharacters(in: .whitespaces)
        }
        return phyMode
    }
}

struct ChannelRecommendation: Identifiable, Hashable, Sendable {
    let id: String
    let channel: Int
    let band: WiFiBand
    let score: Int
    let directAPCount: Int
    let overlappingAPCount: Int
    let strongestInterfererRSSI: Int?
    let isDFS: Bool

    var totalAPImpact: Int {
        directAPCount + overlappingAPCount
    }

    var congestionColor: Color {
        if score >= 80 { return .green }
        if score >= 50 { return .orange }
        return .red
    }

    func statusLabel(l10n: L10n) -> String {
        if score >= 80 { return l10n.congestionBest }
        if score >= 50 { return l10n.congestionModerate }
        return l10n.congestionCrowded
    }
}
