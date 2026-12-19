//
//  CurtainBackdrop.swift
//  rocinante
//
//  The rehearsal stage (T2): a dark floor framed by velvet curtains on the
//  left and right and a valance across the top, with gold trim. Drawn with
//  shapes and gradients only, so it scales to any size with no bitmaps.
//
//  The backdrop is static: it draws once per size change and never animates,
//  so it costs nothing while a rehearsal runs. Content goes in the stage
//  opening given by `StageMetrics`, never under the curtains.
//

import SwiftUI

/// Where the curtains are for a given stage size. The backdrop draws from
/// these numbers and the rehearsal screen pads its content by them, so the
/// two can never disagree.
struct StageMetrics: Equatable {

    /// Width of each side curtain: a thin frame on a narrow iPhone, more
    /// generous on an unfolded iPhone Duo or an iPad.
    let curtainWidth: CGFloat
    /// Height of the valance across the top, including its swags.
    let valanceHeight: CGFloat

    init(width: CGFloat) {
        curtainWidth = Self.clamp(width * 0.06, 12, 80)
        valanceHeight = Self.clamp(width * 0.05, 16, 52)
    }

    private static func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        guard value.isFinite else { return low }
        return min(max(value, low), high)
    }
}

struct CurtainBackdrop: View {

    let metrics: StageMetrics

    var body: some View {
        ZStack(alignment: .top) {
            // Floor and side curtains run to the screen edges and the floor;
            // the valance hangs from the top of the content area, just below
            // the navigation bar.
            StageFloor()
                .ignoresSafeArea()

            HStack(spacing: 0) {
                SideCurtain(edge: .leading)
                    .frame(width: metrics.curtainWidth)
                Spacer(minLength: 0)
                SideCurtain(edge: .trailing)
                    .frame(width: metrics.curtainWidth)
            }
            .ignoresSafeArea()

            Valance()
                .frame(height: metrics.valanceHeight)
                .ignoresSafeArea(edges: .horizontal)
        }
        // Purely decorative: nothing here for VoiceOver or the audit.
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

// MARK: - Floor

/// The near-black stage with a faint warm glow rising from the footlights.
private struct StageFloor: View {
    var body: some View {
        Theme.stageBackground
            .overlay(alignment: .bottom) {
                EllipticalGradient(
                    colors: [Theme.spotlight.opacity(0.07), .clear],
                    center: .bottom,
                    startRadiusFraction: 0,
                    endRadiusFraction: 0.6
                )
            }
    }
}

// MARK: - Side curtains

/// One side curtain: vertical velvet folds, a gold trim along the inner edge
/// and a gently waved hem at the floor.
private struct SideCurtain: View {

    let edge: HorizontalEdge

    var body: some View {
        GeometryReader { proxy in
            let folds = max(2, Int((proxy.size.width / 14).rounded()))
            ZStack {
                WavyHem(waves: folds)
                    .fill(FoldShading.gradient(folds: folds))
                // Trim on the edge that faces the stage.
                Rectangle()
                    .fill(Theme.curtainTrim)
                    .frame(width: max(1.5, proxy.size.width * 0.04))
                    .frame(maxWidth: .infinity,
                           alignment: edge == .leading ? .trailing : .leading)
                    .mask(WavyHem(waves: folds))
            }
        }
    }
}

/// A rectangle whose bottom edge is a shallow sine wave, one crest per fold.
private struct WavyHem: Shape {

    let waves: Int

    func path(in rect: CGRect) -> Path {
        let depth = min(6, rect.width / CGFloat(waves) * 0.35)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
        let step = rect.width / CGFloat(waves)
        for index in (0..<waves).reversed() {
            let start = rect.minX + step * CGFloat(index + 1)
            let end = start - step
            path.addQuadCurve(
                to: CGPoint(x: end, y: rect.maxY - depth),
                control: CGPoint(x: (start + end) / 2, y: rect.maxY + depth)
            )
        }
        path.closeSubpath()
        return path
    }
}

/// Velvet folds as alternating light and deep bands across the width.
private enum FoldShading {
    static func gradient(folds: Int, vertical: Bool = false) -> LinearGradient {
        var stops: [Gradient.Stop] = []
        for fold in 0..<folds {
            let start = CGFloat(fold) / CGFloat(folds)
            let width = 1 / CGFloat(folds)
            stops.append(.init(color: Theme.curtainDeep, location: start))
            stops.append(.init(color: Theme.curtain, location: start + width * 0.45))
            stops.append(.init(color: Theme.curtainDeep, location: start + width))
        }
        return LinearGradient(
            stops: stops,
            startPoint: vertical ? .top : .leading,
            endPoint: vertical ? .bottom : .trailing
        )
    }
}

// MARK: - Valance

/// The pelmet across the top: a velvet band whose lower edge hangs in swags,
/// with a gold trim following the swags.
private struct Valance: View {
    var body: some View {
        GeometryReader { proxy in
            let swags = max(3, Int((proxy.size.width / 120).rounded()))
            ZStack {
                Swags(count: swags)
                    .fill(
                        LinearGradient(
                            colors: [Theme.curtainDeep, Theme.curtain, Theme.curtainDeep],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Swags(count: swags)
                    .stroke(Theme.curtainTrim, lineWidth: max(1.5, proxy.size.height * 0.06))
                    .mask(Swags(count: swags))
            }
        }
    }
}

/// A band whose bottom edge is a row of hanging swags.
private struct Swags: Shape {

    let count: Int

    func path(in rect: CGRect) -> Path {
        let sag = rect.height * 0.35
        let base = rect.maxY - sag
        let step = rect.width / CGFloat(count)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: base))
        for index in (0..<count).reversed() {
            let start = rect.minX + step * CGFloat(index + 1)
            let end = start - step
            path.addQuadCurve(
                to: CGPoint(x: end, y: base),
                control: CGPoint(x: (start + end) / 2, y: rect.maxY + sag)
            )
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Previews

#Preview("iPhone") {
    CurtainBackdrop(metrics: StageMetrics(width: 402))
        .ignoresSafeArea()
}

#Preview("Narrow 320") {
    CurtainBackdrop(metrics: StageMetrics(width: 320))
        .frame(width: 320, height: 568)
}

#Preview("iPad landscape") {
    CurtainBackdrop(metrics: StageMetrics(width: 1366))
        .frame(width: 1366, height: 1024)
}
