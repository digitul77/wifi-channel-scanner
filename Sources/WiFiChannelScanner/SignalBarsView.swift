import SwiftUI

struct SignalBarsView: View {
    let bars: Int
    let color: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(index <= bars ? color : Color.secondary.opacity(0.22))
                    .frame(width: 3.5, height: CGFloat(4 + index * 3))
            }
        }
        .frame(height: 16, alignment: .bottom)
        .accessibilityLabel("\(bars) of 4 signal bars")
    }
}
