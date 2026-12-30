import SwiftUI
import UIKit

/// The window that "Bewaar in Instavol" opens in the share sheet.
final class ShareViewController: UIViewController {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let host = UIHostingController(rootView: ShareView(
            prepare: { [weak self] in await self?.prepare() ?? .unsupported },
            close: { [weak self] in self?.close() }
        ))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    private func prepare() async -> ShareScreen {
        guard let token = TokenStore.read() else { return .notPaired }
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        guard let payload = choosePayload(await loadShareInput(from: items, copyingImagesTo: folder)) else {
            return .unsupported
        }
        return .job(SaveJob(payload: payload, client: ShareClient(baseURL: AppConfig.baseURL, token: token)))
    }

    private func close() {
        extensionContext?.completeRequest(returningItems: nil)
    }

    // Also when the window is swiped away.
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        try? FileManager.default.removeItem(at: folder)
    }
}
