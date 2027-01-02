import SwiftUI

/// Holds back the swipe to the previous screen, for as long as a swipe means "the previous photo".
struct BackSwipeLock: UIViewControllerRepresentable {
    let isLocked: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isLocked = isLocked
    }

    final class Controller: UIViewController {
        var isLocked = false { didSet { if isLocked != oldValue { apply(isLocked) } } }
        /// Kept, because on the way out this view no longer knows its navigation controller.
        private weak var navigation: UINavigationController?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if isLocked { apply(true) }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if isLocked { apply(false) }
        }

        private func apply(_ locked: Bool) {
            navigation = navigationController ?? navigation
            navigation?.interactivePopGestureRecognizer?.isEnabled = !locked
            if #available(iOS 26, *) {
                navigation?.interactiveContentPopGestureRecognizer?.isEnabled = !locked
            }
        }
    }
}
