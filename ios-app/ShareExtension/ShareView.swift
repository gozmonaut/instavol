import SwiftUI

enum ShareScreen {
    case preparing, notPaired, unsupported, job(SaveJob)
}

struct ShareView: View {
    let prepare: () async -> ShareScreen
    let close: () -> Void
    @State private var screen = ShareScreen.preparing

    var body: some View {
        Group {
            switch screen {
            case .preparing: SavingView()
            case .notPaired: ProblemView(message: "Open eerst de Instavol-app om te koppelen", close: close)
            case .unsupported: ProblemView(message: ShareError.rejected.message, close: close)
            case .job(let job): JobView(job: job, close: close)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { screen = await prepare() }
    }
}

private struct JobView: View {
    @ObservedObject var job: SaveJob
    let close: () -> Void

    var body: some View {
        Group {
            switch job.state {
            case .saving: SavingView()
            case .saved:
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    Text("Bewaard")
                        .font(.headline)
                }
            case .failed(let message, let canRetry):
                ProblemView(message: message, retry: canRetry ? { Task { await job.run() } } : nil, close: close)
            }
        }
        .task { await job.run() }
        .task(id: job.state) {
            guard job.state == .saved else { return }
            UIAccessibility.post(notification: .announcement, argument: "Bewaard")
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { close() }
        }
    }
}

private struct SavingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Bewaren…")
                .font(.headline)
        }
    }
}

private struct ProblemView: View {
    let message: String
    var retry: (() -> Void)?
    let close: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button("Sluit", action: close)
                    .buttonStyle(.bordered)
                if let retry {
                    Button("Opnieuw", action: retry)
                        .buttonStyle(.borderedProminent)
                }
            }
            .controlSize(.large)
        }
    }
}
