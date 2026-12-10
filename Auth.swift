import SwiftUI
import Observation
import Security
import AuthenticationServices

// MARK: - Keychain

enum Keychain {
    private static let service = "com.hawkrust.moyashkola"

    private static func base(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }
    static func save(_ value: String, account: String) {
        SecItemDelete(base(account) as CFDictionary)
        var q = base(account)
        q[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(q as CFDictionary, nil)
    }
    static func read(account: String) -> String? {
        var q = base(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func delete(account: String) {
        SecItemDelete(base(account) as CFDictionary)
    }
}

// MARK: - Состояние входа

@Observable
final class AuthStore {
    enum State { case loggedOut, demo, loggedIn }

    var state: State
    private(set) var token: String?

    init() {
        let saved = Keychain.read(account: "token")
        let hasToken = !(saved ?? "").isEmpty
        let demo = UserDefaults.standard.bool(forKey: "demoMode")
        self.token = hasToken ? saved : nil
        self.state = hasToken ? .loggedIn : (demo ? .demo : .loggedOut)
    }

    func signInDemo() {
        UserDefaults.standard.set(true, forKey: "demoMode")
        state = .demo
    }

    func signIn(token: String) {
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        Keychain.save(t, account: "token")
        UserDefaults.standard.set(false, forKey: "demoMode")
        self.token = t
        state = .loggedIn
    }

    func signOut() {
        Keychain.delete(account: "token")
        UserDefaults.standard.set(false, forKey: "demoMode")
        token = nil
        state = .loggedOut
    }
}

// MARK: - Вход через Госуслуги (веб-страница, пароль приложение не видит)

enum LoginMethod { case esia, school }

/// Адреса и схема возврата из OctoDiary-kt (NetworkService.MySchoolAPIConfig и BaseUrl).
enum AuthConfig {
    static let base = "https://authedu.mosreg.ru/"
    static let redirectURI = "dnevnik-mes://authRegionRedirect"
    static let callbackScheme = "dnevnik-mes"

    static func loginURL(_ method: LoginMethod, state: String) -> URL? {
        let path = method == .esia ? "v3/auth/esia/login" : "v3/auth/kauth/login"
        return URL(string: "\(base)\(path)?redirect_url=\(redirectURI)&state=\(state)")
    }

    static func exchangeURL(code: String, state: String) -> URL? {
        var c = URLComponents(string: base + "v3/auth/token")
        c?.queryItems = [URLQueryItem(name: "code", value: code),
                         URLQueryItem(name: "state", value: state)]
        return c?.url
    }
}

enum LoginError: LocalizedError {
    case badURL, noCode
    case exchange(String)
    var errorDescription: String? {
        switch self {
        case .badURL: "Не удалось составить адрес входа."
        case .noCode: "Страница входа не вернула код авторизации."
        case .exchange(let m): "Не удалось получить токен: \(m)"
        }
    }
}

private struct ExchangeResponse: Decodable { let token: String }

@MainActor
final class WebLogin: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    /// 1) открывает страницу входа, 2) ловит code, 3) меняет его на токен.
    /// log получает короткие шаги для экрана входа (значения кода и токена не выводятся).
    func start(_ method: LoginMethod, log: @escaping (String) -> Void = { _ in }) async throws -> String {
        let state = UUID().uuidString
        guard let url = AuthConfig.loginURL(method, state: state) else { throw LoginError.badURL }
        log("1. Открываю страницу входа (authedu.mosreg.ru)")

        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let s = ASWebAuthenticationSession(url: url, callbackURLScheme: AuthConfig.callbackScheme) { callback, error in
                if let error { cont.resume(throwing: error) }
                else if let callback { cont.resume(returning: callback) }
                else { cont.resume(throwing: LoginError.noCode) }
            }
            s.presentationContextProvider = self
            s.prefersEphemeralWebBrowserSession = true
            session = s
            s.start()
        }

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let names = items.map(\.name).joined(separator: ", ")
        log("2. Вернулись в приложение, параметры: " + (names.isEmpty ? "нет" : names))
        guard let code = items.first(where: { $0.name == "code" })?.value else { throw LoginError.noCode }
        guard let exchange = AuthConfig.exchangeURL(code: code, state: state) else { throw LoginError.badURL }

        log("3. Меняю код на токен")
        let (data, resp) = try await URLSession.shared.data(from: exchange)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        log("4. Ответ сервера: HTTP \(status), \(data.count) байт")
        if !(200..<300).contains(status) { throw LoginError.exchange("HTTP \(status)") }

        if let token = try? JSONDecoder().decode(ExchangeResponse.self, from: data).token, !token.isEmpty {
            log("5. Токен получен")
            return token
        }
        var keys = "ответ не JSON-объект"
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            keys = "поля ответа: " + obj.keys.sorted().joined(separator: ", ")
        }
        throw LoginError.exchange("нет поля token (\(keys))")
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first ?? ASPresentationAnchor()
    }
}
