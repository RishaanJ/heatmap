import SwiftUI

/// A 3×3 grid of squares used as the menu bar icon.
/// `filled` (0–1) controls how many cells are accent-colored.
struct GridIcon: View {
    var color: Color = .white
    var filled: Double = 0.5

    private let cellCount = 9
    private let columns = 3

    var body: some View {
        Canvas { ctx, size in
            let gap: CGFloat = 1.5
            let cell = (size.width - gap * CGFloat(columns - 1)) / CGFloat(columns)

            for i in 0..<cellCount {
                let col = i % columns
                let row = i / columns
                let x = CGFloat(col) * (cell + gap)
                let y = CGFloat(row) * (cell + gap)
                let rect = CGRect(x: x, y: y, width: cell, height: cell)

                let fraction = Double(i + 1) / Double(cellCount)
                let alpha: Double = fraction <= filled ? 1.0 : 0.25
                ctx.fill(
                    Path(roundedRect: rect, cornerRadius: 1.5),
                    with: .color(color.opacity(alpha))
                )
            }
        }
    }
}
