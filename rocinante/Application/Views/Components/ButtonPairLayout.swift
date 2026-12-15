//
//  ButtonPairLayout.swift
//  rocinante
//
//  Lays buttons out side by side with equal widths, or stacked at full
//  width when any label would have to wrap, as happens at large text sizes.
//  A single layout, rather than `ViewThatFits`, keeps the same buttons on
//  screen (and VoiceOver's focus on them) when the arrangement changes.
//

import SwiftUI

struct ButtonPairLayout: Layout {

    var horizontalSpacing: CGFloat = 12
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(
            by: CGSize(width: idealRowWidth(of: subviews), height: 0)
        ).width
        let heights = frames(of: subviews, width: width)
        return CGSize(width: width, height: heights.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(of: subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    /// Width of a row where every button is as wide as the widest label.
    private func idealRowWidth(of subviews: Subviews) -> CGFloat {
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return widest * CGFloat(subviews.count) + horizontalSpacing * CGFloat(max(subviews.count - 1, 0))
    }

    private func frames(of subviews: Subviews, width: CGFloat) -> [CGRect] {
        guard !subviews.isEmpty else { return [] }

        if idealRowWidth(of: subviews) <= width {
            let count = CGFloat(subviews.count)
            let column = (width - horizontalSpacing * (count - 1)) / count
            let height = subviews.map { $0.sizeThatFits(.init(width: column, height: nil)).height }.max() ?? 0
            return subviews.indices.map { index in
                CGRect(x: CGFloat(index) * (column + horizontalSpacing), y: 0, width: column, height: height)
            }
        }

        var y: CGFloat = 0
        return subviews.map { subview in
            let height = subview.sizeThatFits(.init(width: width, height: nil)).height
            defer { y += height + verticalSpacing }
            return CGRect(x: 0, y: y, width: width, height: height)
        }
    }
}
