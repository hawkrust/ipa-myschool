import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @Environment(ThemeStore.self) private var theme
    @Environment(AuthStore.self) private var auth

    @State private var web = WebLogin()
    @State private var busy = false
    @State private var message: String?
    @State private var steps: [String] = []
    @State private var showToken = false
    @State private var tokenText = ""

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppBackground()

            VStack(spacing: 0) {
                Spacer()
                hero
                Spacer()
                VStack(spacing: 12) {
                    primaryButton
                    if showToken { tokenCard }
                    secondaryButton("Войти по логину Моей школы", icon: "person.text.rectangle") {
                        Task { await login(.school) }
                    }
                    secondaryButton("Войти по токену", icon: "key.fill") {
                        withAnimation(.snappy) { showToken.toggle() }
                    }
                    secondaryButton("Демо-режим", icon: "sparkles") { auth.signInDemo() }

                    if !steps.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(steps, id: \.self) { Text($0).font(.system(size: 11, design: .monospaced)) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(.secondary).padding(.top, 4)
                    }
                    if let message {
                        Text(message)
                            .font(.footnote).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.top, 4)
                    }
                    Text("Логин и пароль вводятся на странице Госуслуг. Приложение их не видит и не хранит.")
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).padding(.top, 6)
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }

            styleMenu.padding(.trailing, 20).padding(.top, 8)
        }
    }

    private var hero: some View {
        VStack(spacing: 16) {
            Image(systemName: "graduationcap.fill")
                .font(.system(size: 44))
                .frame(width: 104, height: 104)
                .surface(radius: 34, emphasized: true)
            Text("Моя школа").font(.system(size: 34, weight: .bold))
            Text("Расписание, оценки и задания\nв одном месте")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private var primaryButton: some View {
        Button { Task { await login(.esia) } } label: {
            HStack(spacing: 10) {
                if busy { ProgressView() } else { Image(systemName: "person.badge.shield.checkmark.fill") }
                Text("Войти через Госуслуги").fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            .surface(radius: 24, emphasized: true)
        }
        .buttonStyle(.plain).disabled(busy)
    }

    private func secondaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) { Image(systemName: icon); Text(title) }
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .surface(radius: 24)
        }
        .buttonStyle(.plain)
    }

    private var tokenCard: some View {
        VStack(spacing: 10) {
            SecureField("Токен доступа", text: $tokenText)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .padding(12)
            Button("Продолжить") { auth.signIn(token: tokenText) }
                .fontWeight(.semibold).padding(.bottom, 10)
                .disabled(tokenText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .surface(radius: 20)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private var styleMenu: some View {
        @Bindable var theme = theme
        return Menu {
            Picker("Дизайн", selection: $theme.style) {
                ForEach(DesignStyle.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            Image(systemName: "paintpalette.fill")
                .font(.system(size: 17)).frame(width: 44, height: 44)
                .surface(radius: 16)
        }
    }

    private func login(_ method: LoginMethod) async {
        busy = true
        message = nil
        steps = []
        defer { busy = false }
        do {
            let token = try await web.start(method) { steps.append($0) }
            auth.signIn(token: token)
        } catch let e as ASWebAuthenticationSessionError where e.code == .canceledLogin {
            message = "Окно входа закрылось, а страница не вернула в приложение. Если вы успели войти, пришлите шаги выше."
        } catch {
            message = error.localizedDescription
        }
    }
}
