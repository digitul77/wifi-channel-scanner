import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Hashable, Sendable {
    case thai = "th"
    case english = "en"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .thai: return "TH"
        case .english: return "EN"
        }
    }
}

struct L10n: Hashable, Sendable {
    let lang: AppLanguage

    var isThai: Bool { lang == .thai }

    // MARK: - App & Toolbar
    var appTitle: String { "Wi-Fi Channel Scanner" }
    var scanNow: String { isThai ? "สแกนตอนนี้" : "Scan Now" }
    var scanning: String { isThai ? "กำลังสแกน..." : "Scanning..." }
    var autoScan: String { isThai ? "สแกนอัตโนมัติ" : "Auto-Scan" }
    var exportCSV: String { isThai ? "ส่งออก CSV" : "Export CSV" }

    // MARK: - Current Connection Bar
    var connected: String { isThai ? "กำลังเชื่อมต่อ" : "Connected" }
    var notConnected: String { isThai ? "ไม่ได้เชื่อมต่อ Wi-Fi" : "Not Connected" }
    var activeBadge: String { isThai ? "ใช้งานอยู่" : "Active" }
    var signalLabel: String { isThai ? "สัญญาณ" : "Signal" }
    var linkSpeed: String { isThai ? "ความเร็วลิงก์" : "Link Speed" }
    var networksFound: String { isThai ? "พบสัญญาณ" : "Networks" }
    var lastUpdated: String { isThai ? "อัปเดตล่าสุด" : "Last Updated" }

    // MARK: - Location Banner
    var locationBannerTitle: String {
        isThai ? "ยังไม่ได้อนุญาตสิทธิ์ตำแหน่งที่ตั้ง (Location Services)" : "Location Permission Required for SSID & BSSID"
    }
    var locationBannerMessage: String {
        isThai
            ? "macOS ซ่อนชื่อ Wi-Fi (SSID) และ BSSID จนกว่าจะอนุญาตสิทธิ์ตำแหน่งที่ตั้ง แต่ยังสามารถดู Channel และความแรงสัญญาณได้"
            : "macOS redacts Wi-Fi names (SSID) and BSSID until Location Services access is granted. Channels and signal strength are still visible."
    }
    var requestPermission: String { isThai ? "ขออนุญาต" : "Request Access" }
    var openSettings: String { isThai ? "เปิดการตั้งค่า" : "Open Settings" }

    // MARK: - Errors
    var noWiFiInterface: String {
        isThai ? "ไม่พบอุปกรณ์ Wi-Fi บนเครื่องนี้" : "No Wi-Fi interface found on this Mac."
    }
    var wifiPoweredOff: String {
        isThai ? "กรุณาเปิด Wi-Fi บนเครื่อง Mac ของคุณ" : "Please turn on Wi-Fi on your Mac."
    }

    // MARK: - Spectrum & Recommendations
    var channelSpectrumTitle: String {
        isThai ? "กราฟการใช้งาน Channel (Spectrum)" : "Channel Spectrum"
    }
    var noNetworksInBand: String {
        isThai ? "ไม่พบสัญญาณ Wi-Fi ในย่านความถี่นี้" : "No Wi-Fi networks detected in this band"
    }
    var recommendedChannelsTitle: String {
        isThai ? "Channel แนะนำ (รบกวนน้อยสุด)" : "Recommended Channels"
    }
    var channelCongestionTitle: String {
        isThai ? "ความหนาแน่นแต่ละ Channel" : "Channel Congestion"
    }
    var congestionBest: String { isThai ? "แนะนำที่สุด" : "Best" }
    var congestionModerate: String { isThai ? "ปานกลาง" : "Moderate" }
    var congestionCrowded: String { isThai ? "หนาแน่น" : "Crowded" }
    var directAPs: String { isThai ? "ตรงช่อง" : "Direct" }
    var overlappingAPs: String { isThai ? "ทับซ้อน" : "Overlap" }
    var scoreLabel: String { isThai ? "คะแนน" : "Score" }

    // MARK: - Network Table
    var nearbyNetworksTitle: String {
        isThai ? "รายการสัญญาณ Wi-Fi โดยรอบ" : "Nearby Wi-Fi Networks"
    }
    var searchPlaceholder: String {
        isThai ? "ค้นหา SSID, BSSID หรือ Channel..." : "Search SSID, BSSID, or Channel..."
    }
    var allBands: String { isThai ? "ทั้งหมด" : "All" }
    var sortBy: String { isThai ? "เรียงตาม" : "Sort" }
    var sortBySignal: String { isThai ? "ความแรงสัญญาณ" : "Signal Strength" }
    var sortByChannel: String { isThai ? "หมายเลข Channel" : "Channel Number" }
    var sortBySSID: String { isThai ? "ชื่อ Wi-Fi (SSID)" : "Network Name (SSID)" }
    var sortByWidth: String { isThai ? "แบนด์วิดท์ (MHz)" : "Bandwidth (MHz)" }

    // MARK: - Network Fields & Detail View
    var detailTitle: String { isThai ? "รายละเอียดสัญญาณ" : "Network Details" }
    var selectNetworkPrompt: String {
        isThai
            ? "คลิกที่สัญญาณในตารางหรือกราฟเพื่อดูรายละเอียด"
            : "Select a network in the table or chart to inspect details"
    }
    var bandLabel: String { isThai ? "ย่านความถี่" : "Band" }
    var bandwidthLabel: String { isThai ? "แบนด์วิดท์" : "Bandwidth" }
    var channelSpanLabel: String { isThai ? "ช่วง Channel ที่ใช้" : "Channel Span" }
    var standardLabel: String { isThai ? "มาตรฐาน" : "Standard" }
    var securityLabel: String { isThai ? "ความปลอดภัย" : "Security" }
    var countryCodeLabel: String { isThai ? "รหัสประเทศ" : "Country Code" }
    var beaconIntervalLabel: String { isThai ? "Beacon Interval" : "Beacon Interval" }
    var networkModeLabel: String { isThai ? "โหมดเครือข่าย" : "Network Mode" }
    var frequencyLabel: String { isThai ? "ความถี่กลาง" : "Center Freq" }
    var noiseLabel: String { isThai ? "สัญญาณรบกวน (Noise)" : "Noise Floor" }
    var snrLabel: String { "SNR" }
    var copied: String { isThai ? "คัดลอกแล้ว" : "Copied" }
    var copyBSSID: String { isThai ? "คัดลอก BSSID" : "Copy BSSID" }
    var infrastructureMode: String { isThai ? "Infrastructure (AP)" : "Infrastructure (AP)" }
    var adHocMode: String { isThai ? "Ad-Hoc (IBSS)" : "Ad-Hoc (IBSS)" }

    // MARK: - Network Names & Signal Quality
    var hiddenNetwork: String { isThai ? "<เครือข่ายซ่อนชื่อ>" : "<Hidden Network>" }
    var redactedSSID: String {
        isThai ? "(ซ่อนชื่อ — เปิดสิทธิ์ Location เพื่อดู)" : "(Redacted — Enable Location)"
    }
    var locationOffBSSID: String { "•••••• (Location Off)" }

    var signalExcellent: String { isThai ? "ดีเยี่ยม" : "Excellent" }
    var signalGood: String { isThai ? "ดี" : "Good" }
    var signalFair: String { isThai ? "พอใช้" : "Fair" }
    var signalWeak: String { isThai ? "อ่อน" : "Weak" }

    // MARK: - CSV Export
    var exportPanelTitle: String { isThai ? "ส่งออกผลสแกน Wi-Fi เป็น CSV" : "Export Wi-Fi Scan to CSV" }
}
