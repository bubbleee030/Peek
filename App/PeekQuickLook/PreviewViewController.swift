import AppKit
@preconcurrency import QuickLookUI
import SwiftUI

/// Quick Look creates this when the user previews a folder or archive. macOS
/// owns the panel, keys and animation; Peek only fills in the contents.
@objc(PreviewViewController)
final class PreviewViewController: NSViewController, QLPreviewingController {
    private var model: PreviewViewModel?

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
        preferredContentSize = view.frame.size
    }

    func preparePreviewOfFile(at url: URL) async throws {
        model?.cancel()
        let model = PreviewViewModel(url: url)
        self.model = model
        // Quick Look shows its own spinner until this returns.
        await model.load()
        guard self.model === model else { return }

        let hosting = NSHostingView(rootView: PreviewView(model: model))
        hosting.frame = view.bounds
        hosting.autoresizingMask = [.width, .height]
        view.subviews.forEach { $0.removeFromSuperview() }
        view.addSubview(hosting)
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        model?.cancel()
    }
}
