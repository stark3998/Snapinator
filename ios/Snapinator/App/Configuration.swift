import Foundation

enum Configuration {
    static let apiBaseURL: URL = {
        guard let raw = Bundle.main.infoDictionary?["API_BASE_URL"] as? String,
              let url = URL(string: raw) else {
            fatalError("API_BASE_URL not set in xcconfig")
        }
        return url
    }()

    static let wsBaseURL: URL = {
        guard let raw = Bundle.main.infoDictionary?["WS_BASE_URL"] as? String,
              let url = URL(string: raw) else {
            fatalError("WS_BASE_URL not set in xcconfig")
        }
        return url
    }()

    static let b2cTenantName: String = Bundle.main.infoDictionary?["B2C_TENANT_NAME"] as? String ?? ""
    static let b2cClientID: String = Bundle.main.infoDictionary?["B2C_CLIENT_ID"] as? String ?? ""
    static let b2cUserFlow: String = "B2C_1_signupsignin"
    static let googleClientID: String = Bundle.main.infoDictionary?["GOOGLE_CLIENT_ID"] as? String ?? ""

    static var b2cAuthorizeURL: URL {
        URL(string: "https://\(b2cTenantName).b2clogin.com/\(b2cTenantName).onmicrosoft.com/\(b2cUserFlow)/oauth2/v2.0/authorize")!
    }

    static var b2cTokenURL: URL {
        URL(string: "https://\(b2cTenantName).b2clogin.com/\(b2cTenantName).onmicrosoft.com/\(b2cUserFlow)/oauth2/v2.0/token")!
    }

    static let redirectURI = "snapinator://auth"
    static let scopes = "openid profile offline_access"
}
