import AppKit
import SwiftUI

struct FindBarView: View {
    @ObservedObject var viewModel: DiffViewModel

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                FindSearchField(
                    text: $viewModel.findQuery,
                    focusTrigger: viewModel.findFocusTrigger,
                    onNext: { viewModel.findNext() },
                    onPrevious: { viewModel.findPrevious() },
                    onClose: { viewModel.closeFind() }
                )
                .frame(minWidth: 200, maxWidth: 320, minHeight: 20, maxHeight: 20)

                if !viewModel.findQuery.isEmpty {
                    Button {
                        viewModel.findQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search query")
                    .onHover { viewModel.setHoverHint("Clear search text", isHovering: $0) }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color(nsColor: .separatorColor).opacity(0.75), lineWidth: 0.75)
                    )
            )

            Button {
                viewModel.findCaseSensitive.toggle()
            } label: {
                Text("Aa")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(viewModel.findCaseSensitive ? Color.white : Color.secondary)
                    .padding(.horizontal, 6)
                    .frame(height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(viewModel.findCaseSensitive ? Color.accentColor : Color.secondary.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
            .help("Toggle Case-Sensitive Search")
            .onHover { viewModel.setHoverHint("Match uppercase and lowercase letters exactly", isHovering: $0) }

            matchCounter

            HStack(spacing: 2) {
                Button {
                    viewModel.findPrevious()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.findMatches.isEmpty)
                .help("Previous Match (⇧⌘G or ⇧↩)")
                .onHover { viewModel.setHoverHint("Jump to previous search match (⇧⌘G)", isHovering: $0) }

                Button {
                    viewModel.findNext()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.findMatches.isEmpty)
                .help("Next Match (⌘G or ↩)")
                .onHover { viewModel.setHoverHint("Jump to next search match (⌘G)", isHovering: $0) }
            }

            Spacer()

            Button {
                viewModel.closeFind()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.borderless)
            .help("Close Find Bar (Esc)")
            .onHover { viewModel.setHoverHint("Close Find bar (Esc)", isHovering: $0) }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private var matchCounter: some View {
        if viewModel.findQuery.isEmpty {
            EmptyView()
        } else if viewModel.findMatches.isEmpty {
            Text("No matches")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        } else {
            Text("\(viewModel.activeFindMatchIndex + 1) of \(viewModel.findMatches.count)")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }
}

private struct FindSearchField: NSViewRepresentable {
    @Binding var text: String
    let focusTrigger: Int
    let onNext: () -> Void
    let onPrevious: () -> Void
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 12.5)
        field.placeholderString = "Find in Original & Modified…"
        field.stringValue = text
        field.lineBreakMode = .byTruncatingTail
        field.isAutomaticTextCompletionEnabled = false
        context.coordinator.lastFocusTrigger = focusTrigger

        DispatchQueue.main.async {
            field.window?.makeFirstResponder(field)
            field.currentEditor()?.selectAll(nil)
        }
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
                nsView.currentEditor()?.selectAll(nil)
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: FindSearchField
        var lastFocusTrigger: Int = -1

        init(_ parent: FindSearchField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                let flags = NSApp.currentEvent?.modifierFlags ?? []
                if flags.contains(.shift) {
                    parent.onPrevious()
                } else {
                    parent.onNext()
                }
                return true
            }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                parent.onClose()
                return true
            }
            return false
        }
    }
}
