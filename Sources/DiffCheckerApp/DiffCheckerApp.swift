import AppKit
import DiffEngine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct DiffCheckerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = DiffViewModel()

    var body: some Scene {
        WindowGroup("DiffChecker") {
            ContentView(viewModel: viewModel)
        }
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    viewModel.undo()
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!viewModel.canUndo)

                Button("Redo") {
                    viewModel.redo()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!viewModel.canRedo)
            }

            CommandGroup(after: .pasteboard) {
                Divider()

                Button("Find…") {
                    viewModel.openFind()
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("Find Next") {
                    if !viewModel.isFindPresented {
                        viewModel.openFind()
                    } else {
                        viewModel.findNext()
                    }
                }
                .keyboardShortcut("g", modifiers: .command)
                .disabled(viewModel.findMatches.isEmpty)

                Button("Find Previous") {
                    if !viewModel.isFindPresented {
                        viewModel.openFind()
                    } else {
                        viewModel.findPrevious()
                    }
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(viewModel.findMatches.isEmpty)
            }

            CommandGroup(after: .newItem) {
                Button("Open Original…") {
                    viewModel.openFile(for: .left)
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Open Modified…") {
                    viewModel.openFile(for: .right)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Save Original…") {
                    viewModel.saveFile(for: .left)
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save Modified…") {
                    viewModel.saveFile(for: .right)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandMenu("Diff") {
                Button(viewModel.mode == .compare ? "Switch to Edit Text" : "Switch to Diff & Merge") {
                    viewModel.toggleMode()
                }
                .keyboardShortcut("e", modifiers: .command)

                Divider()

                Button("Previous Difference") {
                    viewModel.selectPreviousChange()
                }
                .keyboardShortcut(.upArrow, modifiers: .option)
                .disabled(viewModel.diffResult.summary.isIdentical)

                Button("Next Difference") {
                    viewModel.selectNextChange()
                }
                .keyboardShortcut(.downArrow, modifiers: .option)
                .disabled(viewModel.diffResult.summary.isIdentical)

                Divider()

                Button("Merge All Left → Right") {
                    viewModel.mergeAll(direction: .leftToRight)
                }
                .disabled(viewModel.diffResult.summary.isIdentical)

                Button("Merge All Right → Left") {
                    viewModel.mergeAll(direction: .rightToLeft)
                }
                .disabled(viewModel.diffResult.summary.isIdentical)

                Divider()

                Button("Swap Sides") {
                    viewModel.swapSides()
                }
                .keyboardShortcut("x", modifiers: [.command, .shift])
                .disabled(!viewModel.hasAnyText && viewModel.leftTitle == "Original" && viewModel.rightTitle == "Modified")

                Button("Clear All") {
                    viewModel.clearAll()
                }
                .disabled(!viewModel.hasAnyText)

                Divider()

                Toggle("Show Only Changes", isOn: $viewModel.showOnlyChanges)
                Toggle("Ignore Whitespace", isOn: $viewModel.ignoreWhitespace)
                Toggle("Ignore Case", isOn: $viewModel.ignoreCase)
            }

            CommandGroup(replacing: .help) {
                Button("DiffChecker Guide") {
                    viewModel.showHelp = true
                }
                .keyboardShortcut("/", modifiers: [.command, .shift])
            }
        }
    }
}
