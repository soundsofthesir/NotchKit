import SwiftUI

/// Custom SwiftUI Layout that arranges widgets in a horizontal cell-based grid.
/// Each widget occupies a number of cells (defined by its WidgetSize.preferredCells).
/// Cells are equal-width, filling the available horizontal space proportionally.
struct NookGridLayout: Layout {

    let spacing: CGFloat
    let cellCounts: [Int]

    init(spacing: CGFloat = 8, cellCounts: [Int]) {
        self.spacing = spacing
        self.cellCounts = cellCounts
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 400
        let height = proposal.height ?? 200
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let totalCells = cellCounts.reduce(0, +)
        guard totalCells > 0 else { return }

        let totalSpacing = spacing * CGFloat(max(0, subviews.count - 1))
        let availableWidth = bounds.width - totalSpacing
        let cellWidth = availableWidth / CGFloat(totalCells)

        var x = bounds.minX

        for (index, subview) in subviews.enumerated() {
            guard index < cellCounts.count else { break }
            let cells = cellCounts[index]
            let width = cellWidth * CGFloat(cells)

            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )

            x += width + spacing
        }
    }
}
