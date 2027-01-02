import SwiftUI
import WebKit

/// The session and this device's token: either the login window or the list.
struct RootView: View {
    private enum Phase { case loading, signedOut, signedIn }

    @State private var phase = Phase.loading
    @State private var secret = PairingSecret()
    @State private var attempt = 0
    @State private var error: String?
    @State private var showsSignOut = false
    @State private var isOffline = false
    /// The pairing page is out of sight while the app presses its button.
    @State private var coversPairing = false

    private let baseURL = AppConfig.baseURL

    private var cookies: SessionCookies {
        SessionCookies(web: WKWebsiteDataStore.default().httpCookieStore, baseURL: baseURL)
    }

    private var client: APIClient {
        APIClient(baseURL: baseURL, cookies: cookies)
    }

    @AppStorage(Appearance.key) private var appearance = Appearance.auto

    var body: some View {
        content.onAppear { appearance.apply() }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            ProgressView().task { await start() }
        case .signedOut:
            login
        case .signedIn:
            // With a session that is still valid, the login window opens right on the pairing page.
            ItemListView(client: client, onSessionEnded: showLogin,
                         onSignOut: { Task { await signOut() } })
        }
    }

    private var login: some View {
        VStack(spacing: 0) {
            LoginWebView(
                start: pairingURL(baseURL: baseURL, isPad: UIDevice.current.userInterfaceIdiom == .pad,
                                  challenge: secret.challenge),
                baseURL: baseURL,
                // Not after a failed attempt: that would keep trying on its own.
                autoPair: error == nil ? secret.challenge : nil,
                onPaired: { callback in Task { await pair(callback) } },
                onPage: {
                    showsSignOut = $0.path() == "/geen-toegang"
                    coversPairing = coversPairingPage($0, autoPairs: error == nil)
                },
                onFailed: { isOffline = true }
            )
            .id(attempt)
            .overlay {
                if coversPairing {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Theme.paper)
                }
            }
            // Should the press not work after all, the page and its button come back.
            .task(id: coversPairing) {
                guard coversPairing else { return }
                try? await Task.sleep(for: .seconds(10))
                if !Task.isCancelled { coversPairing = false }
            }
            .overlay {
                if isOffline {
                    ContentUnavailableView {
                        Label("Geen verbinding met Instavol.", systemImage: "wifi.slash")
                    } actions: {
                        Button("Opnieuw", action: showLogin).buttonStyle(.borderedProminent)
                    }
                    .background(Color(.systemBackground))
                }
            }
            if let error {
                Text(error).foregroundStyle(.red).padding()
            }
            if showsSignOut {
                Button("Uitloggen") { Task { await signOut() } }
                    .padding()
            }
        }
    }

    private func start() async {
        // Without a token the share menu does not work yet; the pairing page puts that right.
        guard TokenStore.read() != nil else { return showLogin() }
        do {
            _ = try await client.categories()
            phase = .signedIn
        } catch APIError.unauthorized {
            showLogin()
        } catch {
            phase = .signedIn // The list says what is wrong and can be pulled again.
        }
    }

    /// A fresh login window. The token of the share menu stays until a new pairing or signing out.
    private func showLogin() {
        secret = PairingSecret()
        attempt += 1
        showsSignOut = false
        isOffline = false
        coversPairing = false
        phase = .signedOut
    }

    private func pair(_ callback: URL) async {
        error = nil
        guard case .code(let code) = pairingResult(callback: callback, error: nil) else {
            return fail(.failed)
        }
        do {
            let token = try await PairingClient(baseURL: baseURL).redeem(code: code, verifier: secret.verifier)
            try TokenStore.save(token)
            phase = .signedIn
        } catch {
            fail(error as? PairingError ?? .failed)
        }
    }

    private func fail(_ failure: PairingError) {
        error = failure.message
        showLogin()
    }

    private func signOut() async {
        TokenStore.delete()
        await cookies.clear()
        error = nil
        showLogin()
    }
}
