import Foundation

final class RadishNativeAuthCallbackStore {
  private var pendingPayload: String?

  @discardableResult
  func receive(_ url: URL) -> Bool {
    guard let payload = RadishNativeAuthCallbackPayloads.payload(for: url) else {
      return false
    }

    pendingPayload = payload
    return true
  }

  func take() -> String? {
    let payload = pendingPayload
    pendingPayload = nil
    return payload
  }
}

enum RadishNativeAuthCallbackPayloads {
  static func payload(for url: URL) -> String? {
    guard
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      components.scheme?.lowercased() == "radish",
      components.percentEncodedHost?.lowercased() == "oidc",
      components.user == nil, components.password == nil, components.port == nil,
      components.fragment == nil
    else {
      return nil
    }

    // URLComponents 已解码参数名。重复参数不能用字典的首值或末值消除歧义。
    var values: [String: String] = [:]
    for item in components.queryItems ?? [] {
      guard values[item.name] == nil else { return nil }
      values[item.name] = item.value ?? ""
    }
    guard let state = values["state"], isExactValue(state) else { return nil }

    var payload = ["state": state]
    switch components.percentEncodedPath {
    case "/callback":
      guard let issuer = values["iss"], isExactValue(issuer) else { return nil }
      payload["type"] = "login"
      payload["iss"] = issuer
      switch (values["code"], values["error"]) {
      case (let code?, nil) where isExactValue(code):
        payload["code"] = code
      case (nil, let error?) where isExactValue(error):
        payload["error"] = error
        payload["errorDescription"] = values["error_description"]
      default:
        return nil
      }
    case "/logout-complete":
      guard values["code"] == nil, values["error"] == nil else { return nil }
      payload["type"] = "logout"
    default:
      return nil
    }

    guard let data = try? JSONSerialization.data(
      withJSONObject: payload,
      options: [.sortedKeys]
    ) else {
      return nil
    }
    return String(data: data, encoding: .utf8)
  }

  private static func isExactValue(_ value: String) -> Bool {
    !value.isEmpty && value == value.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
