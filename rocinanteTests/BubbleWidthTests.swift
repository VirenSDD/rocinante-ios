//
//  BubbleWidthTests.swift
//  rocinanteTests
//
//  Bubble width follows the screen, capped by a reading measure (T9).
//

import XCTest
@testable import rocinante

final class BubbleWidthTests: XCTestCase {

    private let measure: CGFloat = 500

    private func textWidth(screen: CGFloat, measure: CGFloat = 500) -> CGFloat {
        BubbleWidth.maxTextWidth(contentWidth: screen - 32, readingMeasure: measure)
    }

    func test_smallPhone_fillsUpToTheOppositeSideGap() {
        // 320 pt: 288 column − 44 gap − 28 padding.
        XCTAssertEqual(textWidth(screen: 320), 216)
    }

    func test_largePhone_keepsTheOldLineLength() {
        // 440 pt (Pro Max): 75 % of the 408 pt column = 306 − 28 = 278,
        // close to the old fixed 280 pt cap.
        XCTAssertEqual(textWidth(screen: 440), 278, accuracy: 0.5)
    }

    func test_wideScreen_isCappedByTheReadingMeasure() {
        XCTAssertEqual(textWidth(screen: 820), measure)   // unfolded Duo / iPad portrait
        XCTAssertEqual(textWidth(screen: 1366), measure)  // 13" iPad landscape
    }

    func test_mediumWidth_usesThreeQuartersOfTheColumn() {
        // 600 pt (iPad split view): 568 × 0.75 = 426 − 28.
        XCTAssertEqual(textWidth(screen: 600), 398)
    }

    func test_largerDynamicType_raisesTheCapButNotPastTheScreen() {
        XCTAssertEqual(textWidth(screen: 1366, measure: 900), 900)
        XCTAssertEqual(textWidth(screen: 820, measure: 900), 788 * 0.75 - 28)
    }

    func test_beforeLayout_fallsBackToTheMeasure() {
        XCTAssertEqual(BubbleWidth.maxTextWidth(contentWidth: 0, readingMeasure: measure), measure)
        XCTAssertEqual(BubbleWidth.maxTextWidth(contentWidth: -32, readingMeasure: measure), measure)
    }

    func test_neverNegative() {
        XCTAssertEqual(BubbleWidth.maxTextWidth(contentWidth: 10, readingMeasure: measure), 0)
    }
}
