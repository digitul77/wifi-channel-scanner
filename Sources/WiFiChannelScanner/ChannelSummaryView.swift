import SwiftUI

struct ChannelSummaryView: View {
    let band: WiFiBand
    let recommendations: [ChannelRecommendation]
    let topPicks: [ChannelRecommendation]
    let l10n: L10n

    @State private var hoveredChannelID: String?

    private var hoveredRec: ChannelRecommendation? {
        guard let hoveredChannelID else { return nil }
        return recommendations.first(where: { $0.id == hoveredChannelID })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n.recommendedChannelsTitle)
                    .font(.headline)
                Spacer()
                Text(band.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.12), in: Capsule())
            }

            if topPicks.isEmpty {
                Text(l10n.noNetworksInBand)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(topPicks.enumerated()), id: \.element.id) { index, rec in
                        recommendationCard(rank: index + 1, rec: rec)
                    }
                }
            }

            Divider()

            congestionChartSection
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .onChange(of: band) { _, _ in
            hoveredChannelID = nil
        }
    }

    // MARK: - Top Recommended Cards

    private func recommendationCard(rank: Int, rec: ChannelRecommendation) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(rec.congestionColor.opacity(0.16))
                    .frame(width: 40, height: 36)
                VStack(spacing: 0) {
                    Text("CH")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(rec.congestionColor)
                    Text("\(rec.channel)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(rec.congestionColor)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("#\(rank)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)

                    Text(rec.statusLabel(l10n: l10n))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(rec.congestionColor)

                    if rec.isDFS {
                        Text("DFS")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.orange.opacity(0.15), in: Capsule())
                    }

                    Spacer()

                    Text("\(rec.score)/100")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.primary)
                }

                HStack(spacing: 6) {
                    Text("\(l10n.directAPs): \(rec.directAPCount)")
                    Text("•")
                    Text("\(l10n.overlappingAPs): \(rec.overlappingAPCount)")
                    if let strongest = rec.strongestInterfererRSSI {
                        Text("(\(strongest) dBm)")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Vertical Bar Chart for Channel Congestion

    private var congestionChartSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(l10n.channelCongestionTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                Spacer()

                if let hovered = hoveredRec {
                    HStack(spacing: 4) {
                        Text("Ch \(hovered.channel)")
                            .fontWeight(.bold)
                        Text("• \(hovered.directAPCount) AP")
                        Text("• \(hovered.score)/100")
                            .foregroundStyle(hovered.congestionColor)
                            .fontWeight(.semibold)
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(hovered.congestionColor.opacity(0.12), in: Capsule())
                } else {
                    HStack(spacing: 6) {
                        legendDot(color: .green)
                        legendDot(color: .orange)
                        legendDot(color: .red)
                    }
                }
            }

            GeometryReader { outerGeo in
                let chartHeight = max(72, outerGeo.size.height - 34)
                let count = max(1, recommendations.count)
                let availableWidth = outerGeo.size.width - 12
                let idealBarSlot = availableWidth / CGFloat(count)
                let needsScroll = idealBarSlot < 22
                let slotWidth: CGFloat = needsScroll ? 24 : idealBarSlot

                ScrollView(.horizontal, showsIndicators: needsScroll) {
                    ZStack(alignment: .bottomLeading) {
                        // Subtle horizontal reference grid lines
                        VStack(spacing: 0) {
                            gridLine
                            Spacer()
                            gridLine
                            Spacer()
                            gridLine
                        }
                        .frame(height: chartHeight)
                        .padding(.top, 14)
                        .padding(.bottom, 18)

                        // Vertical bars
                        HStack(alignment: .bottom, spacing: 0) {
                            ForEach(recommendations) { rec in
                                verticalBarColumn(
                                    rec: rec,
                                    chartHeight: chartHeight,
                                    slotWidth: slotWidth
                                )
                            }
                        }
                        .padding(.horizontal, 6)
                    }
                    .frame(minWidth: outerGeo.size.width, alignment: .leading)
                }
            }
            .frame(minHeight: 112, maxHeight: .infinity)
            .padding(.top, 2)
            .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var gridLine: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.14))
            .frame(height: 0.75)
    }

    private func legendDot(color: Color) -> some View {
        Circle()
            .fill(color.opacity(0.85))
            .frame(width: 6, height: 6)
    }

    private func verticalBarColumn(
        rec: ChannelRecommendation,
        chartHeight: CGFloat,
        slotWidth: CGFloat
    ) -> some View {
        let isHovered = hoveredChannelID == rec.id
        let congestionRatio = CGFloat(max(0, min(100, 100 - rec.score))) / 100.0
        let barHeight = max(5, chartHeight * congestionRatio)
        let barWidth = max(8, min(16, slotWidth - 6))

        return VStack(spacing: 2) {
            // AP count indicator on top of bar
            Text(rec.directAPCount > 0 ? "\(rec.directAPCount)" : "")
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(isHovered ? rec.congestionColor : .secondary)
                .frame(height: 12)

            // Bar area aligned to bottom
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.secondary.opacity(isHovered ? 0.16 : 0.08))
                    .frame(width: barWidth, height: chartHeight)

                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        LinearGradient(
                            colors: [
                                rec.congestionColor.opacity(isHovered ? 1.0 : 0.92),
                                rec.congestionColor.opacity(isHovered ? 0.75 : 0.62)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: barWidth, height: barHeight)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(isHovered ? Color.primary.opacity(0.55) : Color.clear, lineWidth: 1)
                    )
            }
            .frame(height: chartHeight, alignment: .bottom)

            // Channel number label along X-axis
            Text("\(rec.channel)")
                .font(.system(size: 9, weight: isHovered ? .bold : .medium, design: .monospaced))
                .foregroundStyle(rec.isDFS ? .orange : (isHovered ? .primary : .secondary))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(height: 14)
        }
        .frame(width: slotWidth)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                hoveredChannelID = rec.id
            } else if hoveredChannelID == rec.id {
                hoveredChannelID = nil
            }
        }
        .help("Ch \(rec.channel)\(rec.isDFS ? " (DFS)" : "") — \(l10n.directAPs): \(rec.directAPCount), \(l10n.overlappingAPs): \(rec.overlappingAPCount), \(l10n.scoreLabel): \(rec.score)/100")
    }
}
