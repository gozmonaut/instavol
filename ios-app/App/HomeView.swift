import AuthenticationServices
import SwiftUI

struct HomeView: View {
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var isPaired = TokenStore.read() != nil
    @State private var isBusy = false
    @State private var error: String?
    @State private var confirmsUnpairing = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityHidden(true)
            Text("Instavol")
                .font(.largeTitle.bold())
            if isPaired { paired } else { unpaired }
            Spacer()
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder private var unpaired: some View {
        Text("Koppel dit apparaat aan je account.")
            .foregroundStyle(.secondary)
        if let error {
            Text(error)
                .foregroundStyle(.red)
        }
        Button {
            Task { await pair() }
        } label: {
            Text(isBusy ? "Bezig…" : "Koppel")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isBusy)
    }

    @ViewBuilder private var paired: some View {
        Label("Gekoppeld", systemImage: "checkmark.circle.fill")
            .font(.headline)
            .foregroundStyle(.green)
        Text("Kies in een app Deel → Instavol.")
            .foregroundStyle(.secondary)
        Link(destination: AppConfig.baseURL) {
            Text("Open Instavol")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        // The way out when saving says that the pairing has expired.
        Button("Koppel opnieuw") {
            Task { await pair() }
        }
        .disabled(isBusy)
        if let error {
            Text(error)
                .foregroundStyle(.red)
        }
        Button("Ontkoppel", role: .destructive) { confirmsUnpairing = true }
            .confirmationDialog("Dit apparaat ontkoppelen?", isPresented: $confirmsUnpairing, titleVisibility: .visible) {
                Button("Ontkoppel", role: .destructive) {
                    TokenStore.delete()
                    isPaired = false
                }
                Button("Annuleer", role: .cancel) {}
            }
    }

    private func pair() async {
        isBusy = true
        error = nil
        defer { isBusy = false }

        let secret = PairingSecret()
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let result: PairingResult
        do {
            let callback = try await webAuthenticationSession.authenticate(
                using: pairingURL(baseURL: AppConfig.baseURL, isPad: isPad, challenge: secret.challenge),
                callbackURLScheme: pairingScheme
            )
            result = pairingResult(callback: callback, error: nil)
        } catch {
            result = pairingResult(callback: nil, error: error)
        }

        switch result {
        case .code(let code):
            do {
                let token = try await PairingClient(baseURL: AppConfig.baseURL)
                    .redeem(code: code, verifier: secret.verifier)
                try TokenStore.save(token)
                isPaired = true
            } catch {
                self.error = (error as? PairingError ?? .failed).message
            }
        case .failed: error = PairingError.failed.message
        case .cancelled: break
        }
    }
}
