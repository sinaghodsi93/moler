import SwiftUI
import AppKit

/// MenuBarExtra may retain the popover content after the user dismisses it.
/// Track the actual window, including minimization and switching Spaces.
struct WindowVisibility: NSViewRepresentable {
    let changed: (Bool) -> Void

    func makeNSView(context: Context) -> Observer {
        let observer = Observer()
        observer.changed = changed
        return observer
    }

    func updateNSView(_ view: Observer, context: Context) {
        view.changed = changed
    }

    final class Observer: NSView {
        var changed: ((Bool) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                NotificationCenter.default.addObserver(
                    self, selector: #selector(report), name: NSWindow.didChangeOcclusionStateNotification, object: window
                )
            }
            report()
        }

        @objc private func report() {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.changed?(self.window?.occlusionState.contains(.visible) == true)
            }
        }
    }
}
