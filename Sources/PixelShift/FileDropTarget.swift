import AppKit
import SwiftUI

/// Accepts files and folders dropped anywhere on the window.
///
/// Done in AppKit rather than with SwiftUI's drop modifiers: SwiftUI hands over
/// the dropped files while macOS is still delivering the drop, and PixelShift
/// then opens its save panel. AppKit refuses to run a modal panel at that point
/// (the panel silently never appears) or the drag freezes on screen. Here the
/// file list is read straight from the drag pasteboard, the drop finishes, and
/// only then does the work start.
struct FileDropTarget: NSViewRepresentable {
    @Binding var isTargeted: Bool
    var onDrop: ([URL]) -> Void

    func makeNSView(context: Context) -> DropView {
        let view = DropView()
        view.registerForDraggedTypes([.fileURL])
        return view
    }

    func updateNSView(_ view: DropView, context: Context) {
        view.onDrop = onDrop
        view.onTargetChange = { targeted in
            if isTargeted != targeted { isTargeted = targeted }
        }
    }

    final class DropView: NSView {
        var onDrop: ([URL]) -> Void = { _ in }
        var onTargetChange: (Bool) -> Void = { _ in }
        private var dropped: [URL] = []

        // Transparent to clicks: only drags land here.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private func fileURLs(_ info: NSDraggingInfo) -> [URL] {
            let urls = info.draggingPasteboard.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
            return urls.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            guard !fileURLs(sender).isEmpty else { return [] }
            onTargetChange(true)
            return .copy
        }

        override func draggingExited(_ sender: NSDraggingInfo?) { onTargetChange(false) }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            dropped = fileURLs(sender)
            return !dropped.isEmpty
        }

        override func concludeDragOperation(_ sender: NSDraggingInfo?) {
            onTargetChange(false)
            let urls = dropped
            dropped = []
            guard !urls.isEmpty else { return }
            // macOS keeps the drop open briefly after this returns, running the
            // main run loop meanwhile, so start a moment later rather than on the
            // next turn of the loop.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [onDrop] in onDrop(urls) }
        }
    }
}
