import SwiftUI

struct HelpGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 42, height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.accentColor.opacity(0.12))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text("DiffChecker Guide")
                        .font(.title3.weight(.semibold))
                    Text("Minimal side-by-side text diff & merge for macOS")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .help("Close guide (Esc)")
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    guideRow(
                        icon: "highlighter",
                        tint: .green,
                        title: "Smart Word-Level Highlights",
                        description: "Modified lines are aligned side-by-side. Single removed words stand out in red on Original (left), and added words stand out in green on Modified (right)."
                    )

                    guideRow(
                        icon: "arrow.left.arrow.right",
                        tint: .blue,
                        title: "Merge Single Blocks or Everything",
                        description: "Click → or ← in the center gutter to merge an individual change block, or use Merge All → / ← Merge All in the top toolbar. Undo (⌘Z) and Redo (⇧⌘Z) work on every action."
                    )

                    guideRow(
                        icon: "pencil.line",
                        tint: .purple,
                        title: "Inline Editing & Animated Mode Switcher (⌘E)",
                        description: "Click any line directly in Diff & Merge to edit it in place (Return to save, ⌥Return to insert a new line below, Esc to cancel). Use the top-left slider or press ⌘E to switch to full plain-text Edit Text mode."
                    )

                    guideRow(
                        icon: "slider.horizontal.3",
                        tint: .teal,
                        title: "Toolbar Controls & Comparison Filters",
                        description: "Jump between changes with ⌥↑ / ⌥↓, Swap panes (⇧⌘X), or Clear both panes directly from the toolbar. Secondary tweaks (Show Only Changes, Ignore Whitespace, Ignore Case) are tucked inside the sliders menu."
                    )

                    guideRow(
                        icon: "magnifyingglass",
                        tint: .yellow,
                        title: "Find Across Both Panes (⌘F)",
                        description: "Press ⌘F in either Diff & Merge or Edit Text to search both Original and Modified at once. Step through matches with ⌘G / ⇧⌘G (or Return / ⇧Return), toggle case sensitivity (Aa), and press Esc to close."
                    )

                    guideRow(
                        icon: "doc.badge.plus",
                        tint: .orange,
                        title: "Files, Clipboard & Live Counters",
                        description: "Drag & drop text files onto either pane header, or use Paste, Open (⌘O / ⇧⌘O), Copy, Save (⌘S / ⇧⌘S), and Clear. Hover any button for instant explanations in the bottom bar alongside live word (w) and character (c) counts."
                    )
                }
                .padding(.vertical, 2)
            }

            Divider()

            HStack {
                Text("Built natively with SwiftUI & AppKit • MIT Licensed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(20)
        .frame(width: 530, height: 480)
    }

    private func guideRow(icon: String, tint: Color, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(tint.opacity(0.14))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(description)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
