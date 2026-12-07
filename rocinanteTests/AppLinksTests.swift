//
//  AppLinksTests.swift
//  rocinanteTests
//
//  Public links and the feedback email (T20).
//

import XCTest
@testable import rocinante

final class AppLinksTests: XCTestCase {

    func test_feedbackMail_isAddressedToSupportWithVersionsOnly() throws {
        let url = AppLinks.feedbackMail(version: "1.0 (1)", system: "iOS 27.2", device: "iPhone")
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, AppLinks.supportEmail)
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["subject"], "Rocinante 1.0 (1)")
        XCTAssertTrue(items["body"]?.contains("iOS 27.2 · iPhone") == true)
    }

    func test_publicPages_areHTTPSOnTheProjectSite() {
        for url in [AppLinks.support, AppLinks.privacyPolicy] {
            XCTAssertEqual(url.scheme, "https")
            XCTAssertEqual(url.host, "virensdd.github.io")
            XCTAssertTrue(url.absoluteString.hasPrefix("https://virensdd.github.io/rocinante-ios/"), url.absoluteString)
        }
    }
}
