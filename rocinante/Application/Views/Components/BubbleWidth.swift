//
//  BubbleWidth.swift
//  rocinante
//
//  How wide a dialogue bubble may grow (T9). The width follows the
//  conversation's width instead of a fixed cap, so bubbles use the space on
//  an unfolded iPhone Duo or an iPad, while the text never runs past a
//  comfortable reading measure (~60–70 characters per line).
//

import CoreGraphics

nonisolated enum BubbleWidth {

    /// Space kept free on the opposite side of every bubble, so the user's
    /// lines (right) and everyone else's (left) stay easy to tell apart.
    static let oppositeSideGap: CGFloat = 44

    /// Horizontal padding inside the bubble (14 pt on each side).
    static let horizontalPadding: CGFloat = 28

    /// Share of the conversation width a bubble may take on wide screens.
    static let wideScreenShare: CGFloat = 0.75

    /// Narrow screens let a bubble grow to this width even past the share
    /// above, so short phones keep the line length they had before T9.
    static let minimumBubbleWidth: CGFloat = 280

    /// Maximum width of the text inside a bubble.
    /// - Parameters:
    ///   - contentWidth: width of the conversation column, without its
    ///     outer padding.
    ///   - readingMeasure: longest comfortable line, already scaled for
    ///     the current Dynamic Type size.
    static func maxTextWidth(contentWidth: CGFloat, readingMeasure: CGFloat) -> CGFloat {
        guard contentWidth > 0 else { return readingMeasure }
        let bubble = min(contentWidth - oppositeSideGap,
                         max(contentWidth * wideScreenShare, minimumBubbleWidth))
        return max(0, min(bubble - horizontalPadding, readingMeasure))
    }
}
