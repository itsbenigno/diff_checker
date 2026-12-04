import DiffEngine
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var viewModel: DiffViewModel

    var body: some View {
        VStack(spacing: 0) {
            paneHeaders
            Divider()

            if viewModel.isFindPresented {
                FindBarView(viewModel: viewModel)
                Divider()
            }

            ZStack {
                SideBySideEditorView(
                    viewModel: viewModel,
                    isActive: viewModel.mode == .edit
                )
                .opacity(viewModel.mode == .edit ? 1 : 0)
                .allowsHitTesting(viewModel.mode == .edit)

                DiffCompareView(viewModel: viewModel)
                    .opacity(viewModel.mode == .compare ? 1 : 0)
                    .allowsHitTesting(viewModel.mode == .compare)
            }
            .animation(.easeInOut(duration: 0.14), value: viewModel.mode)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            statusBar
        }
        .frame(minWidth: 940, minHeight: 540)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                AnimatedModeSlider(viewModel: viewModel)
            }

            ToolbarItemGroup(placement: .principal) {
                summaryBadge
            }

            ToolbarItemGroup(placement: .primaryAction) {
                HStack(spacing: 4) {
                    ToolbarIconButton(
                        systemName: "chevron.up",
                        label: nil,
                        tooltip: "Previous Difference (⌥↑)",
                        isDisabled: viewModel.diffResult.summary.isIdentical,
                        onHoverChange: { viewModel.setHoverHint("Jump to previous difference (⌥↑)", isHovering: $0) }
                    ) {
                        viewModel.selectPreviousChange()
                    }

                    ToolbarIconButton(
                        systemName: "chevron.down",
                        label: nil,
                        tooltip: "Next Difference (⌥↓)",
                        isDisabled: viewModel.diffResult.summary.isIdentical,
                        onHoverChange: { viewModel.setHoverHint("Jump to next difference (⌥↓)", isHovering: $0) }
                    ) {
                        viewModel.selectNextChange()
                    }

                    ToolbarDivider()

                    ToolbarIconButton(
                        systemName: "arrow.right.to.line",
                        label: "Merge All →",
                        tooltip: "Merge All Left → Right: overwrite Modified with Original",
                        isDisabled: viewModel.diffResult.summary.isIdentical,
                        onHoverChange: { viewModel.setHoverHint("Apply all changes from Original (left) to Modified (right)", isHovering: $0) }
                    ) {
                        viewModel.mergeAll(direction: .leftToRight)
                    }

                    ToolbarIconButton(
                        systemName: "arrow.left.to.line",
                        label: "← Merge All",
                        tooltip: "Merge All Right → Left: overwrite Original with Modified",
                        isDisabled: viewModel.diffResult.summary.isIdentical,
                        onHoverChange: { viewModel.setHoverHint("Apply all changes from Modified (right) to Original (left)", isHovering: $0) }
                    ) {
                        viewModel.mergeAll(direction: .rightToLeft)
                    }

                    ToolbarDivider()

                    ToolbarIconButton(
                        systemName: "arrow.left.arrow.right",
                        label: "Swap",
                        tooltip: "Swap Sides: exchange Original and Modified texts (⇧⌘X)",
                        isDisabled: !viewModel.hasAnyText && viewModel.leftTitle == "Original" && viewModel.rightTitle == "Modified",
                        onHoverChange: { viewModel.setHoverHint("Swap Original and Modified panes (⇧⌘X)", isHovering: $0) }
                    ) {
                        viewModel.swapSides()
                    }

                    ToolbarIconButton(
                        systemName: "trash",
                        label: "Clear",
                        tooltip: "Clear All: empty both Original and Modified panes",
                        isDisabled: !viewModel.hasAnyText,
                        onHoverChange: { viewModel.setHoverHint("Clear both Original and Modified panes (undoable with ⌘Z)", isHovering: $0) }
                    ) {
                        viewModel.clearAll()
                    }

                    ToolbarDivider()

                    ToolbarOptionsMenu(
                        viewModel: viewModel,
                        hasActiveFilter: hasActiveFilter
                    )

                    ToolbarIconButton(
                        systemName: "questionmark.circle",
                        label: nil,
                        tooltip: "Open DiffChecker Guide & Keyboard Shortcuts",
                        isDisabled: false,
                        onHoverChange: { viewModel.setHoverHint("Open the quick guide to learn all DiffChecker features", isHovering: $0) }
                    ) {
                        viewModel.showHelp.toggle()
                    }
                }
            }
        }
        .sheet(isPresented: $viewModel.showHelp) {
            HelpGuideView()
        }
    }

    private var hasActiveFilter: Bool {
        viewModel.showOnlyChanges || viewModel.ignoreWhitespace || viewModel.ignoreCase
    }

    private var paneHeaders: some View {
        HStack(spacing: 0) {
            paneHeader(
                title: viewModel.leftTitle,
                lineCount: viewModel.diffResult.leftLines.count,
                side: .left
            )
            .frame(maxWidth: .infinity)

            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.35))
                .frame(width: 1)
                .padding(.horizontal, viewModel.mode == .compare ? 27.5 : 0)
                .animation(.spring(response: 0.26, dampingFraction: 0.84), value: viewModel.mode)

            paneHeader(
                title: viewModel.rightTitle,
                lineCount: viewModel.diffResult.rightLines.count,
                side: .right
            )
            .frame(maxWidth: .infinity)
        }
        .frame(height: 34)
        .background(Color(nsColor: .windowBackgroundColor))
        .onDrop(of: [.fileURL], isTargeted: nil) { _ in false }
    }

    private func paneHeader(title: String, lineCount: Int, side: PaneSide) -> some View {
        let paneLabel = side == .left ? "Original" : "Modified"
        let openShortcut = side == .left ? "⌘O" : "⇧⌘O"
        let saveShortcut = side == .left ? "⌘S" : "⇧⌘S"

        return HStack(spacing: 8) {
            Circle()
                .fill(side == .left ? Color.red.opacity(0.75) : Color.green.opacity(0.75))
                .frame(width: 7, height: 7)
                .help(side == .left ? "Left pane (Original — removals highlighted in red)" : "Right pane (Modified — additions highlighted in green)")

            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .help("\(paneLabel) document: \(title) (drag & drop a text file here to load)")

            Text("\(lineCount) \(lineCount == 1 ? "line" : "lines")")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 4) {
                PaneHeaderButton(
                    systemName: "doc.on.clipboard",
                    tooltip: "Paste clipboard into \(paneLabel)",
                    onHoverChange: { viewModel.setHoverHint("Paste text from clipboard into \(paneLabel)", isHovering: $0) }
                ) {
                    viewModel.paste(to: side)
                }

                PaneHeaderButton(
                    systemName: "folder",
                    tooltip: "Open text file into \(paneLabel)… (\(openShortcut))",
                    onHoverChange: { viewModel.setHoverHint("Open a text file into \(paneLabel) (\(openShortcut))", isHovering: $0) }
                ) {
                    viewModel.openFile(for: side)
                }

                PaneHeaderButton(
                    systemName: "doc.on.doc",
                    tooltip: "Copy \(paneLabel) text to clipboard",
                    onHoverChange: { viewModel.setHoverHint("Copy all text from \(paneLabel) to clipboard", isHovering: $0) }
                ) {
                    viewModel.copy(from: side)
                }

                PaneHeaderButton(
                    systemName: "square.and.arrow.down",
                    tooltip: "Save \(paneLabel) to file… (\(saveShortcut))",
                    onHoverChange: { viewModel.setHoverHint("Save \(paneLabel) text to disk (\(saveShortcut))", isHovering: $0) }
                ) {
                    viewModel.saveFile(for: side)
                }

                PaneHeaderButton(
                    systemName: "xmark.circle",
                    tooltip: "Clear \(paneLabel) pane",
                    onHoverChange: { viewModel.setHoverHint("Clear text in \(paneLabel) pane only", isHovering: $0) }
                ) {
                    viewModel.clearSide(side)
                }
            }
        }
        .padding(.horizontal, 12)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers: providers, side: side)
        }
    }

    @ViewBuilder
    private var summaryBadge: some View {
        let summary = viewModel.diffResult.summary
        if !viewModel.hasAnyText {
            Text("Ready")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .help("Ready to compare — paste, type, or drop files into Original and Modified")
        } else if summary.isIdentical {
            Label("Identical", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.green.opacity(0.12)))
                .help("Original and Modified have zero differences")
                .onHover { viewModel.setHoverHint("Both panes match with zero differences", isHovering: $0) }
        } else {
            HStack(spacing: 8) {
                Text("\(summary.changeCount) \(summary.changeCount == 1 ? "change" : "changes")")
                    .font(.system(size: 11, weight: .semibold))
                if summary.removedWords > 0 {
                    Text("-\(summary.removedWords)w")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.red)
                }
                if summary.addedWords > 0 {
                    Text("+\(summary.addedWords)w")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.green)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .help("\(summary.changeCount) difference blocks: \(summary.removedWords) removed words, \(summary.addedWords) added words")
            .onHover {
                viewModel.setHoverHint(
                    "Summary: \(summary.changeCount) difference blocks, \(summary.removedWords) words removed, \(summary.addedWords) words added",
                    isHovering: $0
                )
            }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            if let hint = viewModel.hoverHint {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                    Text(hint)
                        .font(.system(size: 11))
                        .foregroundStyle(.primary.opacity(0.85))
                        .lineLimit(1)
                }
            } else if let status = viewModel.statusMessage {
                Text(status)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text(
                    viewModel.mode == .compare
                        ? "Click any line to edit inline • Click → or ← to merge"
                        : "Editing plain text • Press ⌘E or slide to Diff & Merge to compare"
                )
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 10) {
                Text("L: \(viewModel.leftWordCount)w · \(viewModel.leftCharCount)c")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .help("Original (Left): \(viewModel.leftWordCount) words, \(viewModel.leftCharCount) characters")
                    .onHover {
                        viewModel.setHoverHint(
                            "Original (Left): \(viewModel.leftWordCount) words, \(viewModel.leftCharCount) characters",
                            isHovering: $0
                        )
                    }

                Text("R: \(viewModel.rightWordCount)w · \(viewModel.rightCharCount)c")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .help("Modified (Right): \(viewModel.rightWordCount) words, \(viewModel.rightCharCount) characters")
                    .onHover {
                        viewModel.setHoverHint(
                            "Modified (Right): \(viewModel.rightWordCount) words, \(viewModel.rightCharCount) characters",
                            isHovering: $0
                        )
                    }
            }

            Divider()
                .frame(height: 12)

            HStack(spacing: 8) {
                Button {
                    viewModel.undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .disabled(!viewModel.canUndo)
                .help("Undo last merge, edit, swap, or clear (⌘Z)")
                .onHover { viewModel.setHoverHint("Undo last action (⌘Z)", isHovering: $0) }

                Button {
                    viewModel.redo()
                } label: {
                    Label("Redo", systemImage: "arrow.uturn.forward")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .disabled(!viewModel.canRedo)
                .help("Redo last undone action (⇧⌘Z)")
                .onHover { viewModel.setHoverHint("Redo last undone action (⇧⌘Z)", isHovering: $0) }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 26)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func handleDrop(providers: [NSItemProvider], side: PaneSide) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else {
                return
            }
            DispatchQueue.main.async {
                viewModel.loadFile(url: url, into: side)
            }
        }
        return true
    }
}

// MARK: - Animated Mode Slider (Top-Left)

private struct AnimatedModeSlider: View {
    @ObservedObject var viewModel: DiffViewModel

    private let segmentWidth: CGFloat = 112
    private let sliderHeight: CGFloat = 26

    var body: some View {
        ZStack(alignment: .leading) {
            // Track background
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 0.75)
                )

            // Sliding active pill thumb
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .fill(Color.accentColor)
                .shadow(color: Color.black.opacity(0.16), radius: 2, x: 0, y: 1)
                .frame(width: segmentWidth - 4, height: sliderHeight - 4)
                .offset(x: viewModel.mode == .compare ? 2 : segmentWidth + 2)
                .animation(.spring(response: 0.26, dampingFraction: 0.80), value: viewModel.mode)

            // Segment buttons
            HStack(spacing: 0) {
                ForEach(WorkspaceMode.allCases) { item in
                    ModeSegmentButton(
                        mode: item,
                        isSelected: viewModel.mode == item,
                        width: segmentWidth,
                        height: sliderHeight,
                        onHoverChange: { hovering in
                            viewModel.setHoverHint(item.tooltip, isHovering: hovering)
                        }
                    ) {
                        viewModel.setMode(item)
                    }
                }
            }
        }
        .frame(width: segmentWidth * 2, height: sliderHeight)
    }
}

private struct ModeSegmentButton: View {
    let mode: WorkspaceMode
    let isSelected: Bool
    let width: CGFloat
    let height: CGFloat
    let onHoverChange: (Bool) -> Void
    let action: () -> Void

    @StateObject private var hoverState = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: mode.iconName)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                Text(mode.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(
                isSelected
                    ? Color.white
                    : (hoverState.isHovering ? Color.primary : Color.secondary)
            )
            .scaleEffect(hoverState.isHovering && !isSelected ? 1.02 : 1.0)
            .animation(.easeOut(duration: 0.14), value: hoverState.isHovering)
            .frame(width: width, height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoverState.isHovering = hovering
            onHoverChange(hovering)
        }
        .help(mode.tooltip)
    }
}

// MARK: - Toolbar & Header Buttons with Hover + Native Tooltip

private struct ToolbarOptionsMenu: View {
    @ObservedObject var viewModel: DiffViewModel
    let hasActiveFilter: Bool

    @StateObject private var hoverState = HoverState()

    var body: some View {
        Menu {
            Toggle("Show Only Changes", isOn: $viewModel.showOnlyChanges)
            Divider()
            Toggle("Ignore Whitespace", isOn: $viewModel.ignoreWhitespace)
            Toggle("Ignore Case", isOn: $viewModel.ignoreCase)
        } label: {
            Image(systemName: hasActiveFilter ? "line.3.horizontal.decrease.circle.fill" : "slider.horizontal.3")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(hasActiveFilter ? Color.accentColor : Color.primary)
                .frame(width: 28, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hoverState.isHovering ? Color.primary.opacity(0.08) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering in
            hoverState.isHovering = hovering
            viewModel.setHoverHint("Comparison options: Show Only Changes, Ignore Whitespace, Ignore Case", isHovering: hovering)
        }
        .help("Comparison Options: Show Only Changes, Ignore Whitespace, Ignore Case")
    }
}

private struct ToolbarDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor).opacity(0.55))
            .frame(width: 1, height: 16)
            .padding(.horizontal, 2)
    }
}

private struct ToolbarIconButton: View {
    let systemName: String
    let label: String?
    let tooltip: String
    let isDisabled: Bool
    let onHoverChange: (Bool) -> Void
    let action: () -> Void

    @StateObject private var hoverState = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemName)
                    .font(.system(size: 12, weight: .medium))
                if let label {
                    Text(label)
                        .font(.system(size: 11.5, weight: .medium))
                }
            }
            .foregroundStyle(isDisabled ? Color.secondary.opacity(0.45) : Color.primary)
            .padding(.horizontal, label == nil ? 7 : 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hoverState.isHovering && !isDisabled ? Color.primary.opacity(0.08) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { hovering in
            hoverState.isHovering = hovering
            onHoverChange(hovering)
        }
        .help(tooltip)
    }
}

private struct PaneHeaderButton: View {
    let systemName: String
    let tooltip: String
    let onHoverChange: (Bool) -> Void
    let action: () -> Void

    @StateObject private var hoverState = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(hoverState.isHovering ? Color.primary : Color.secondary)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(hoverState.isHovering ? Color.primary.opacity(0.08) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoverState.isHovering = hovering
            onHoverChange(hovering)
        }
        .help(tooltip)
    }
}
