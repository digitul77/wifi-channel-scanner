import SwiftUI

struct ChannelSpectrumView: View {
    let band: WiFiBand
    let networks: [WiFiNetworkItem]
    @Binding var selectedNetworkID: String?
    let locationAuthorized: Bool
    let l10n: L10n

    private let minDBm: Double = -100
    private let maxDBm: Double = -25
    private let padding = EdgeInsets(top: 22, leading: 46, bottom: 32, trailing: 18)

    private var bandNetworks: [WiFiNetworkItem] {
        networks
            .filter { $0.band == band }
            .sorted { lhs, rhs in
                if lhs.id == selectedNetworkID { return false }
                if rhs.id == selectedNetworkID { return true }
                return lhs.rssi < rhs.rssi
            }
    }

    private var sixGHzChannels: [Int] {
        let discovered = Set(bandNetworks.map(\.channel))
        let combined = Set(ChannelGeometry.psc6GHzChannels).union(discovered)
        return combined.sorted()
    }

    var body: some View {
        ZStack {
            if bandNetworks.isEmpty {
                emptySpectrumState
            } else {
                GeometryReader { geo in
                    Canvas { context, size in
                        let plotRect = makePlotRect(size: size)
                        guard plotRect.width > 20, plotRect.height > 20 else { return }
                        drawGrid(context: &context, plotRect: plotRect)
                        drawNetworks(context: &context, plotRect: plotRect)
                        drawLabels(context: &context, plotRect: plotRect)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        handleTap(at: location, size: geo.size)
                    }
                }
            }
        }
        .frame(minHeight: 230)
    }

    private var emptySpectrumState: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(.secondary.opacity(0.7))
            Text(l10n.noNetworksInBand)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Coordinate Mapping

    private func makePlotRect(size: CGSize) -> CGRect {
        CGRect(
            x: padding.leading,
            y: padding.top,
            width: max(0, size.width - padding.leading - padding.trailing),
            height: max(0, size.height - padding.top - padding.bottom)
        )
    }

    private func yForRSSI(_ rssi: Double, plotRect: CGRect) -> CGFloat {
        let clamped = min(max(rssi, minDBm), maxDBm)
        let ratio = (clamped - minDBm) / (maxDBm - minDBm)
        return plotRect.maxY - CGFloat(ratio) * plotRect.height
    }

    private func makeMapper(plotRect: CGRect) -> AxisMapper {
        AxisMapper(band: band, plotRect: plotRect, sixGHzChannels: sixGHzChannels)
    }

    // MARK: - Drawing

    private func drawGrid(context: inout GraphicsContext, plotRect: CGRect) {
        let mapper = makeMapper(plotRect: plotRect)

        // Subtle plot background
        let bgPath = Path(roundedRect: plotRect, cornerRadius: 6)
        context.fill(bgPath, with: .color(Color.primary.opacity(0.025)))

        // Horizontal dBm lines
        let dbmLevels: [Double] = [-30, -40, -50, -60, -70, -80, -90, -100]
        for dbm in dbmLevels {
            let y = yForRSSI(dbm, plotRect: plotRect)
            var line = Path()
            line.move(to: CGPoint(x: plotRect.minX, y: y))
            line.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            context.stroke(
                line,
                with: .color(Color.secondary.opacity(dbm == -100 ? 0.30 : 0.14)),
                style: StrokeStyle(lineWidth: dbm == -100 ? 1 : 0.75, dash: dbm == -100 ? [] : [4, 4])
            )

            let label = Text("\(Int(dbm))")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
            context.draw(
                label,
                at: CGPoint(x: plotRect.minX - 6, y: y),
                anchor: .trailing
            )
        }

        // Y-axis unit
        let unitText = Text("dBm")
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(.secondary)
        context.draw(unitText, at: CGPoint(x: plotRect.minX - 6, y: plotRect.minY - 10), anchor: .trailing)

        // Vertical channel lines & X-axis labels
        for tick in mapper.ticks {
            var vLine = Path()
            vLine.move(to: CGPoint(x: tick.x, y: plotRect.minY))
            vLine.addLine(to: CGPoint(x: tick.x, y: plotRect.maxY))
            context.stroke(
                vLine,
                with: .color(
                    tick.emphasized
                        ? Color.accentColor.opacity(0.22)
                        : Color.secondary.opacity(0.10)
                ),
                lineWidth: tick.emphasized ? 1.0 : 0.6
            )

            let tickColor: Color = tick.isDFS ? .orange : (tick.emphasized ? .primary : .secondary)
            let tickLabel = Text(tick.label)
                .font(.system(size: 10, weight: tick.emphasized ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(tickColor)
            context.draw(
                tickLabel,
                at: CGPoint(x: tick.x, y: plotRect.maxY + 11),
                anchor: .center
            )
        }

        // Axis break separators for 5 GHz non-contiguous blocks
        for breakX in mapper.breakXPositions {
            var sep = Path()
            sep.move(to: CGPoint(x: breakX, y: plotRect.minY))
            sep.addLine(to: CGPoint(x: breakX, y: plotRect.maxY))
            context.stroke(
                sep,
                with: .color(Color.secondary.opacity(0.35)),
                style: StrokeStyle(lineWidth: 1, dash: [2, 3])
            )

            let slash = Text("//")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary.opacity(0.7))
            context.draw(slash, at: CGPoint(x: breakX, y: plotRect.maxY + 11), anchor: .center)
        }

        // Plot border bottom & left
        var axes = Path()
        axes.move(to: CGPoint(x: plotRect.minX, y: plotRect.minY))
        axes.addLine(to: CGPoint(x: plotRect.minX, y: plotRect.maxY))
        axes.addLine(to: CGPoint(x: plotRect.maxX, y: plotRect.maxY))
        context.stroke(axes, with: .color(Color.secondary.opacity(0.35)), lineWidth: 1)
    }

    private func drawNetworks(context: inout GraphicsContext, plotRect: CGRect) {
        let mapper = makeMapper(plotRect: plotRect)
        let hasSelection = selectedNetworkID != nil && bandNetworks.contains(where: { $0.id == selectedNetworkID })

        for net in bandNetworks {
            let span = mapper.spanForNetwork(net)
            let peakY = yForRSSI(Double(net.rssi), plotRect: plotRect)
            let baseY = plotRect.maxY
            let isSelected = net.id == selectedNetworkID

            let curve = makeSpectrumPath(
                leftX: span.leftX,
                rightX: span.rightX,
                peakY: peakY,
                baseY: baseY,
                plotRect: plotRect
            )

            let fillOpacity: Double
            let strokeOpacity: Double
            let lineWidth: CGFloat

            if isSelected {
                fillOpacity = 0.34
                strokeOpacity = 1.0
                lineWidth = 2.6
            } else if hasSelection {
                fillOpacity = 0.08
                strokeOpacity = 0.38
                lineWidth = 1.2
            } else if net.isCurrentConnection {
                fillOpacity = 0.24
                strokeOpacity = 0.95
                lineWidth = 2.2
            } else {
                fillOpacity = 0.16
                strokeOpacity = 0.85
                lineWidth = 1.6
            }

            let gradient = Gradient(colors: [
                net.color.opacity(fillOpacity),
                net.color.opacity(fillOpacity * 0.15)
            ])
            context.fill(
                curve,
                with: .linearGradient(
                    gradient,
                    startPoint: CGPoint(x: span.centerX, y: peakY),
                    endPoint: CGPoint(x: span.centerX, y: baseY)
                )
            )
            context.stroke(
                curve,
                with: .color(net.color.opacity(strokeOpacity)),
                style: StrokeStyle(
                    lineWidth: lineWidth,
                    lineCap: .round,
                    lineJoin: .round,
                    dash: net.isCurrentConnection && !isSelected ? [6, 3] : []
                )
            )
        }
    }

    private func drawLabels(context: inout GraphicsContext, plotRect: CGRect) {
        let mapper = makeMapper(plotRect: plotRect)
        var occupiedRects: [CGRect] = []

        // Draw strongest / selected network labels first so important labels win space
        let ordered = bandNetworks.sorted { lhs, rhs in
            if lhs.id == selectedNetworkID { return true }
            if rhs.id == selectedNetworkID { return false }
            if lhs.isCurrentConnection != rhs.isCurrentConnection { return lhs.isCurrentConnection }
            return lhs.rssi > rhs.rssi
        }

        for net in ordered {
            let span = mapper.spanForNetwork(net)
            let peakY = yForRSSI(Double(net.rssi), plotRect: plotRect)
            let isSelected = net.id == selectedNetworkID

            let rawName = net.displayName(locationAuthorized: locationAuthorized, l10n: l10n)
            let shortName = rawName.count > 18 ? String(rawName.prefix(17)) + "…" : rawName
            let labelText = net.isCurrentConnection ? "★ \(shortName)" : shortName

            let estimatedWidth = CGFloat(max(44, min(140, labelText.count * 7 + 12)))
            let labelHeight: CGFloat = 15
            let clampedX = min(max(span.centerX, plotRect.minX + estimatedWidth / 2), plotRect.maxX - estimatedWidth / 2)
            let labelY = max(plotRect.minY + 8, peakY - 10)

            let candidateRect = CGRect(
                x: clampedX - estimatedWidth / 2,
                y: labelY - labelHeight / 2,
                width: estimatedWidth,
                height: labelHeight
            )

            if !isSelected && occupiedRects.contains(where: { $0.intersects(candidateRect) }) {
                continue
            }
            occupiedRects.append(candidateRect)

            if isSelected {
                let pill = Path(roundedRect: candidateRect.insetBy(dx: -3, dy: -1.5), cornerRadius: 4)
                context.fill(pill, with: .color(net.color.opacity(0.9)))
                let styled = Text(labelText)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                context.draw(styled, at: CGPoint(x: clampedX, y: labelY), anchor: .center)
            } else {
                let styled = Text(labelText)
                    .font(.system(size: 10, weight: net.isCurrentConnection ? .semibold : .medium))
                    .foregroundStyle(net.color)
                context.draw(styled, at: CGPoint(x: clampedX, y: labelY), anchor: .center)
            }
        }
    }

    private func makeSpectrumPath(
        leftX: CGFloat,
        rightX: CGFloat,
        peakY: CGFloat,
        baseY: CGFloat,
        plotRect: CGRect
    ) -> Path {
        let clampedLeft = max(plotRect.minX, leftX)
        let clampedRight = min(plotRect.maxX, rightX)
        let width = max(8, clampedRight - clampedLeft)
        let shoulderInset = min(width * 0.24, 24)
        let leftShoulder = clampedLeft + shoulderInset
        let rightShoulder = clampedRight - shoulderInset

        var path = Path()
        path.move(to: CGPoint(x: clampedLeft, y: baseY))
        path.addCurve(
            to: CGPoint(x: leftShoulder, y: peakY),
            control1: CGPoint(x: clampedLeft + shoulderInset * 0.35, y: baseY),
            control2: CGPoint(x: clampedLeft + shoulderInset * 0.5, y: peakY)
        )
        path.addLine(to: CGPoint(x: rightShoulder, y: peakY))
        path.addCurve(
            to: CGPoint(x: clampedRight, y: baseY),
            control1: CGPoint(x: clampedRight - shoulderInset * 0.5, y: peakY),
            control2: CGPoint(x: clampedRight - shoulderInset * 0.35, y: baseY)
        )
        path.closeSubpath()
        return path
    }

    // MARK: - Interaction

    private func handleTap(at point: CGPoint, size: CGSize) {
        let plotRect = makePlotRect(size: size)
        guard plotRect.contains(point) else {
            selectedNetworkID = nil
            return
        }

        let mapper = makeMapper(plotRect: plotRect)
        var bestMatch: (id: String, score: CGFloat)?

        for net in bandNetworks {
            let span = mapper.spanForNetwork(net)
            let peakY = yForRSSI(Double(net.rssi), plotRect: plotRect)
            guard point.x >= span.leftX - 6 && point.x <= span.rightX + 6 else { continue }
            guard point.y >= peakY - 16 && point.y <= plotRect.maxY else { continue }

            let dx = abs(point.x - span.centerX)
            let dy = abs(point.y - peakY)
            let distanceScore = dx * 0.7 + dy
            if bestMatch == nil || distanceScore < bestMatch!.score {
                bestMatch = (net.id, distanceScore)
            }
        }

        if let matched = bestMatch {
            selectedNetworkID = (selectedNetworkID == matched.id) ? nil : matched.id
        } else {
            selectedNetworkID = nil
        }
    }

    // MARK: - Axis Mapper

    private struct AxisMapper {
        let band: WiFiBand
        let plotRect: CGRect
        let sixGHzChannels: [Int]

        static let slots5GHz: [(channel: Int, slot: Double)] = [
            // UNII-1 & UNII-2A
            (36, 0), (40, 1), (44, 2), (48, 3),
            (52, 4), (56, 5), (60, 6), (64, 7),
            // Gap of 1.2 slots for axis break
            // UNII-2C (DFS)
            (100, 9.2), (104, 10.2), (108, 11.2), (112, 12.2),
            (116, 13.2), (120, 14.2), (124, 15.2), (128, 16.2),
            (132, 17.2), (136, 18.2), (140, 19.2), (144, 20.2),
            // Gap of 1.2 slots for axis break
            // UNII-3
            (149, 22.4), (153, 23.4), (157, 24.4), (161, 25.4), (165, 26.4)
        ]

        static let maxSlot5GHz: Double = 26.4

        func slotFor5GHz(_ channel: Double) -> Double {
            if let exact = Self.slots5GHz.first(where: { Double($0.channel) == channel }) {
                return exact.slot
            }
            if channel <= 68 {
                return (channel - 36.0) / 4.0
            }
            if channel >= 96 && channel <= 148 {
                return 9.2 + (channel - 100.0) / 4.0
            }
            if channel >= 145 {
                return 22.4 + (channel - 149.0) / 4.0
            }
            return 8.1
        }

        func xForChannel(_ channel: Double) -> CGFloat {
            switch band {
            case .band24GHz:
                // Range -1 to 15 gives margin for 20/40MHz shoulders on ch 1 and 13
                let minCh = -1.0
                let maxCh = 15.0
                let ratio = (channel - minCh) / (maxCh - minCh)
                return plotRect.minX + CGFloat(ratio) * plotRect.width
            case .band5GHz:
                let minSlot = -0.8
                let maxSlot = Self.maxSlot5GHz + 0.8
                let slot = slotFor5GHz(channel)
                let ratio = (slot - minSlot) / (maxSlot - minSlot)
                return plotRect.minX + CGFloat(ratio) * plotRect.width
            case .band6GHz:
                let minCh = Double((sixGHzChannels.first ?? 1) - 8)
                let maxCh = Double((sixGHzChannels.last ?? 233) + 8)
                let span = max(1.0, maxCh - minCh)
                let ratio = (channel - minCh) / span
                return plotRect.minX + CGFloat(ratio) * plotRect.width
            case .unknown:
                return plotRect.midX
            }
        }

        func spanForNetwork(_ network: WiFiNetworkItem) -> (leftX: CGFloat, rightX: CGFloat, centerX: CGFloat) {
            switch band {
            case .band24GHz:
                let range = network.channelRange
                let lx = xForChannel(range.lowerBound)
                let rx = xForChannel(range.upperBound)
                return (lx, rx, (lx + rx) / 2)
            case .band5GHz:
                let bonded = ChannelGeometry.bonded5GHzChannels(primary: network.channel, width: network.channelWidth)
                let first = Double(bonded.first ?? network.channel)
                let last = Double(bonded.last ?? network.channel)
                let firstSlot = slotFor5GHz(first) - 0.48
                let lastSlot = slotFor5GHz(last) + 0.48
                let minSlot = -0.8
                let maxSlot = Self.maxSlot5GHz + 0.8
                let lx = plotRect.minX + CGFloat((firstSlot - minSlot) / (maxSlot - minSlot)) * plotRect.width
                let rx = plotRect.minX + CGFloat((lastSlot - minSlot) / (maxSlot - minSlot)) * plotRect.width
                return (lx, rx, (lx + rx) / 2)
            case .band6GHz, .unknown:
                let range = network.channelRange
                let lx = xForChannel(range.lowerBound)
                let rx = xForChannel(range.upperBound)
                return (lx, rx, (lx + rx) / 2)
            }
        }

        var breakXPositions: [CGFloat] {
            guard band == .band5GHz else { return [] }
            let minSlot = -0.8
            let maxSlot = Self.maxSlot5GHz + 0.8
            let breaks: [Double] = [8.1, 21.3]
            return breaks.map { slot in
                plotRect.minX + CGFloat((slot - minSlot) / (maxSlot - minSlot)) * plotRect.width
            }
        }

        var ticks: [(label: String, x: CGFloat, emphasized: Bool, isDFS: Bool)] {
            switch band {
            case .band24GHz:
                return ChannelGeometry.standard24GHzChannels.map { ch in
                    let isPrimary = ChannelGeometry.nonOverlapping24GHzChannels.contains(ch)
                    return ("\(ch)", xForChannel(Double(ch)), isPrimary, false)
                }
            case .band5GHz:
                return Self.slots5GHz.map { entry in
                    let isDFS = ChannelGeometry.dfs5GHzChannels.contains(entry.channel)
                    let emphasized = [36, 48, 100, 149, 165].contains(entry.channel)
                    return ("\(entry.channel)", xForChannel(Double(entry.channel)), emphasized, isDFS)
                }
            case .band6GHz:
                return sixGHzChannels.map { ch in
                    let isPSC = ChannelGeometry.psc6GHzChannels.contains(ch)
                    return ("\(ch)", xForChannel(Double(ch)), isPSC, false)
                }
            case .unknown:
                return []
            }
        }
    }
}
