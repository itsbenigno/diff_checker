import AppKit
import SwiftUI

/// Scroll view that keeps its document NSTextView width strictly synchronized during layout,
/// preventing any visible text reflow when switching modes or resizing the window.
final class SyncedTextScrollView: NSScrollView {
    override func layout() {
        super.layout()
        guard let textView = documentView as? NSTextView else { return }
        let targetWidth = contentSize.width
        if targetWidth > 0, abs(textView.frame.width - targetWidth) > 0.5 {
            var frame = textView.frame
            frame.size.width = targetWidth
            textView.frame = frame
            textView.textContainer?.containerSize = NSSize(
                width: targetWidth,
                height: CGFloat.greatestFiniteMagnitude
            )
            if let container = textView.textContainer {
                textView.layoutManager?.ensureLayout(for: container)
            }
        }
    }
}

/// Native AppKit NSTextView wrapper for smooth, responsive plain-text editing on macOS.
struct MacPlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    var isActive: Bool
    var findMatches: [FindMatch]
    var activeFindMatch: FindMatch?
    var isFindPresented: Bool
    var onUserTyping: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let initialSize = NSSize(width: 460, height: 500)
        let scrollView = SyncedTextScrollView(frame: NSRect(origin: .zero, size: initialSize))
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        let contentSize = scrollView.contentSize
        let textView = NSTextView(frame: NSRect(origin: .zero, size: contentSize))
        textView.delegate = context.coordinator
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.textColor = NSColor.labelColor
        textView.backgroundColor = NSColor.clear
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(
            width: contentSize.width,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.textContainer?.widthTracksTextView = true
        textView.string = text
        textView.isEditable = isActive
        textView.isSelectable = isActive

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }

        if textView.isEditable != isActive {
            textView.isEditable = isActive
            textView.isSelectable = isActive
        }

        if textView.string != text {
            let selectedRanges = textView.selectedRanges
            textView.string = text
            let maxLen = (text as NSString).length
            let clamped = selectedRanges.compactMap { val -> NSValue? in
                let r = val.rangeValue
                let loc = min(r.location, maxLen)
                let len = min(r.length, maxLen - loc)
                return NSValue(range: NSRange(location: loc, length: len))
            }
            if !clamped.isEmpty {
                textView.selectedRanges = clamped
            }
            if let container = textView.textContainer {
                textView.layoutManager?.ensureLayout(for: container)
            }
        }

        // Apply temporary Find highlights without touching document content or undo stack
        if let layoutManager = textView.layoutManager {
            let fullLength = (textView.string as NSString).length
            if fullLength > 0 {
                layoutManager.removeTemporaryAttribute(
                    .backgroundColor,
                    forCharacterRange: NSRange(location: 0, length: fullLength)
                )
                if isFindPresented && !findMatches.isEmpty {
                    let activeID = activeFindMatch?.id
                    for match in findMatches {
                        let r = match.documentRange
                        if r.location >= 0 && r.location + r.length <= fullLength {
                            let color: NSColor = (match.id == activeID)
                                ? NSColor.systemOrange.withAlphaComponent(0.72)
                                : NSColor.systemYellow.withAlphaComponent(0.38)
                            layoutManager.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: r)
                        }
                    }
                }
            }
        }

        if isActive, isFindPresented, let active = activeFindMatch {
            if context.coordinator.lastScrolledMatchID != active.id {
                context.coordinator.lastScrolledMatchID = active.id
                let fullLength = (textView.string as NSString).length
                let r = active.documentRange
                if r.location >= 0 && r.location + r.length <= fullLength {
                    textView.scrollRangeToVisible(r)
                }
            }
        } else if !isFindPresented {
            context.coordinator.lastScrolledMatchID = nil
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MacPlainTextEditor
        var lastScrolledMatchID: Int?

        init(_ parent: MacPlainTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if parent.text != textView.string {
                parent.onUserTyping()
                parent.text = textView.string
            }
        }
    }
}

struct SideBySideEditorView: View {
    @ObservedObject var viewModel: DiffViewModel
    let isActive: Bool

    var body: some View {
        HStack(spacing: 0) {
            editorPane(
                text: $viewModel.leftText,
                side: .left,
                placeholder: "Paste or drop Original text here…"
            )

            Divider()

            editorPane(
                text: $viewModel.rightText,
                side: .right,
                placeholder: "Paste or drop Modified text here…"
            )
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func editorPane(text: Binding<String>, side: PaneSide, placeholder: String) -> some View {
        let sideMatches = viewModel.findMatches.filter { $0.side == side }
        let sideActive = viewModel.activeFindMatch?.side == side ? viewModel.activeFindMatch : nil

        return ZStack(alignment: .topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 17)
                    .padding(.vertical, 12)
                    .allowsHitTesting(false)
            }
            MacPlainTextEditor(
                text: text,
                isActive: isActive,
                findMatches: sideMatches,
                activeFindMatch: sideActive,
                isFindPresented: viewModel.isFindPresented,
                onUserTyping: { viewModel.recordTypingSnapshotIfNeeded() }
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
