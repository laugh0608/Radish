import Foundation
import XCTest

class RunnerTests: XCTestCase {
  func testAuthCallbackPayloadParsesLoginCode() throws {
    let payload = RadishNativeAuthCallbackPayloads.payload(
      for: try XCTUnwrap(
        URL(string: "radish://oidc/callback?code=native-code-1&state=native-state-1&iss=https%3A%2F%2Fcommunity.radishx.com%2F")
      )
    )

    XCTAssertEqual(
      try decode(payload),
      [
        "type": "login",
        "code": "native-code-1",
        "state": "native-state-1",
        "iss": "https://community.radishx.com/",
      ]
    )
  }

  func testAuthCallbackPayloadParsesBrowserCancellation() throws {
    let payload = RadishNativeAuthCallbackPayloads.payload(
      for: try XCTUnwrap(
        URL(
          string: "radish://oidc/callback?error=access_denied&error_description=User%20canceled&state=native-state-2&iss=https%3A%2F%2Fcommunity.radishx.com%2F"
        )
      )
    )

    XCTAssertEqual(
      try decode(payload),
      [
        "type": "login",
        "state": "native-state-2",
        "iss": "https://community.radishx.com/",
        "error": "access_denied",
        "errorDescription": "User canceled",
      ]
    )
  }

  func testAuthCallbackPayloadParsesLogoutCompletion() throws {
    let payload = RadishNativeAuthCallbackPayloads.payload(
      for: try XCTUnwrap(URL(string: "radish://oidc/logout-complete?state=logout-state"))
    )

    XCTAssertEqual(try decode(payload), ["type": "logout", "state": "logout-state"])
  }

  func testLoginRequiresUnambiguousStateIssuerAndOutcome() throws {
    for query in [
      "state=a&code=c", "state=a&error=access_denied",
      "iss=i&code=c", "state=&iss=i&code=c", "state=a&iss=&code=c",
      "state=a&state=a&iss=i&code=c", "state=a&iss=i&%69ss=i&error=denied",
      "state=%20a&iss=i&code=c", "state=a&iss=i%20&code=c",
      "state=a&iss=i&code=c&code=c", "state=a&iss=i&code=c&error=denied",
      "state=a&iss=i&error=denied&error=denied", "state=a&iss=i",
    ] {
      let url = try XCTUnwrap(URL(string: "radish://oidc/callback?" + query))
      XCTAssertNil(RadishNativeAuthCallbackPayloads.payload(for: url), query)
    }
  }

  func testAuthCallbackPayloadRejectsUntrustedUris() throws {
    let urls = [
      "https://localhost/callback?code=1&state=a&iss=i",
      "radish://user@oidc/callback?code=c&state=a&iss=i",
      "radish://oidc:443/callback?code=c&state=a&iss=i",
      "radish://oidc/callback?code=c&state=a&iss=i#fragment",
      "radish://oidc/logout-complete",
      "radish://oidc/logout-complete?state=a&state=b",
      "radish://other/callback?code=1",
      "radish://oidc/unknown?code=1",
    ]

    for rawURL in urls {
      XCTAssertNil(
        RadishNativeAuthCallbackPayloads.payload(
          for: try XCTUnwrap(URL(string: rawURL))
        )
      )
    }
  }

  func testPendingAuthCallbackIsConsumedOnce() throws {
    let callbackStore = RadishNativeAuthCallbackStore()

    XCTAssertTrue(
      callbackStore.receive(
        try XCTUnwrap(
          URL(string: "radish://oidc/callback?code=native-code&state=native-state&iss=https%3A%2F%2Fcommunity.radishx.com%2F")
        )
      )
    )
    XCTAssertEqual(
      try decode(callbackStore.take()),
      [
        "type": "login",
        "code": "native-code",
        "state": "native-state",
        "iss": "https://community.radishx.com/",
      ]
    )
    XCTAssertNil(callbackStore.take())
  }

  func testRejectedCallbackDoesNotReplaceAnUnreadCallback() throws {
    let store = RadishNativeAuthCallbackStore()
    let logout = try XCTUnwrap(URL(string: "radish://oidc/logout-complete?state=logout-state"))
    let ambiguous = try XCTUnwrap(
      URL(string: "radish://oidc/callback?state=a&state=b&iss=i&code=c")
    )
    XCTAssertTrue(store.receive(logout))
    XCTAssertFalse(store.receive(ambiguous))
    XCTAssertEqual(try decode(store.take()), ["type": "logout", "state": "logout-state"])
    XCTAssertNil(store.take())
  }

  private func decode(_ payload: String?) throws -> [String: String] {
    let data = try XCTUnwrap(payload?.data(using: .utf8))
    return try XCTUnwrap(
      JSONSerialization.jsonObject(with: data) as? [String: String]
    )
  }
}
