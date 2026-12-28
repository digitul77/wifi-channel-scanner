import AppKit
import SwiftUI

struct NetworkDetailView: View {
    let network: WiFiNetworkItem?
    let locationAuthorized: Bool
    let l10n: L10n

    @State private var copiedBSSID: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(l10n.detailTitle)
                .font(.headline)

            if let network {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        headerSection(network)
                        Divider()
                        signalSection(network)
                        Divider()
                        technicalGrid(network)
                    }
                    .padding(.trailing, 2)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.circle")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.secondary.opacity(0.7))
                    Text(l10n.selectNetworkPrompt)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 24)
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .onChange(of: network?.id) { _, _ in
            copiedBSSID = false
        }
    }

    private func headerSection(_ net: WiFiNetworkItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(net.color)
                    .frame(width: 10, height: 10)

                Text(net.displayName(locationAuthorized: locationAuthorized, l10n: l10n))
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)

                Spacer()

                if net.isCurrentConnection {
                    Text(l10n.activeBadge)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.16), in: Capsule())
                }
            }

            HStack(spacing: 6) {
                Text(net.displayBSSID(locationAuthorized: locationAuthorized, l10n: l10n))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)

                if let bssid = net.bssid, !bssid.isEmpty {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(bssid.uppercased(), forType: .string)
                        copiedBSSID = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedBSSID = false
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: copiedBSSID ? "checkmark" : "doc.on.doc")
                            if copiedBSSID {
                                Text(l10n.copied)
                            }
                        }
                        .font(.caption2)
                    }
                    .buttonStyle(.borderless)
                    .help(l10n.copyBSSID)
                }
            }
        }
    }

    private func signalSection(_ net: WiFiNetworkItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                SignalBarsView(bars: net.signalBars, color: net.signalColor)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(net.rssi) dBm")
                            .font(.title3.monospacedDigit().weight(.bold))
                            .foregroundStyle(net.signalColor)
                        Text("(\(net.signalPercent)%)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(net.qualityLabel(l10n: l10n))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(net.signalColor)
                }

                Spacer()
            }

            HStack(spacing: 12) {
                miniMetric(title: l10n.noiseLabel, value: net.noise < 0 ? "\(net.noise) dBm" : "—")
                miniMetric(title: l10n.snrLabel, value: "\(net.snr) dB")
            }
        }
    }

    private func miniMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
    }

    private func technicalGrid(_ net: WiFiNetworkItem) -> some View {
        VStack(spacing: 8) {
            detailRow(l10n.bandLabel, value: net.band.displayName)
            detailRow(l10n.channelSpanLabel, value: net.channelSpanDescription + (net.isDFS ? " • DFS" : ""))
            if let freq = ChannelGeometry.frequencyMHz(channel: net.channel, band: net.band) {
                detailRow(l10n.frequencyLabel, value: "\(freq) MHz")
            }
            detailRow(l10n.bandwidthLabel, value: net.channelWidth.label)
            detailRow(l10n.standardLabel, value: net.phyMode)
            detailRow(l10n.securityLabel, value: net.security)
            detailRow(l10n.countryCodeLabel, value: net.countryCode ?? "—")
            detailRow(l10n.beaconIntervalLabel, value: "\(net.beaconInterval) ms")
            detailRow(l10n.networkModeLabel, value: net.isIBSS ? l10n.adHocMode : l10n.infrastructureMode)
        }
    }

    private func detailRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}
