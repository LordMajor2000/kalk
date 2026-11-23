import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Platform shim: iOS-en haptika, Macen trackpad-visszajelzés; vágólap mindkettőn.
@MainActor
enum Haptics {
    static func light() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    static func soft() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
        #endif
    }

    static func medium() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #elseif os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        #endif
    }

    static func success() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #elseif os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        #endif
    }
}

@MainActor
enum Pasteboard {
    static func read() -> String? {
        #if os(iOS)
        return UIPasteboard.general.string
        #elseif os(macOS)
        return NSPasteboard.general.string(forType: .string)
        #else
        return nil
        #endif
    }

    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

extension View {
    /// Tizedes billentyűzet iOS-en; Macen nincs szoftveres billentyűzet.
    @ViewBuilder func decimalKeyboard() -> some View {
        #if os(iOS)
        self.keyboardType(.decimalPad)
        #else
        self
        #endif
    }

    @ViewBuilder func inlineNavigationTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

extension ToolbarItemPlacement {
    static var kalkTrailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .confirmationAction
        #endif
    }
}

// MARK: - Egységes billentyűkezelés (Mac: alkalmazásszintű figyelő, iOS: onKeyPress)

enum KalkKey: Equatable {
    case char(String)
    case returnKey, backspace, forwardDelete, escape, up, down
}

struct KalkKeyEvent {
    let key: KalkKey
    let command: Bool
    let shift: Bool
}

#if os(macOS)
/// NSEvent helyi figyelő: fókusztól függetlenül megkapja a billentyűket, így a Backspace/Delete/Esc
/// akkor is működik, ha előtte egérrel kattintottál. Szövegmezőbe gépeléskor nem avatkozik be
/// (csak az Esc-et használja a mező elhagyására).
private struct MacKeyMonitor: ViewModifier {
    let enabled: Bool
    let handler: (KalkKeyEvent) -> Bool
    @State private var token: Any?

    func body(content: Content) -> some View {
        content
            .onAppear(perform: install)
            .onDisappear(perform: remove)
            .onChange(of: enabled) { _, _ in remove(); install() }
    }

    private func install() {
        guard enabled, token == nil else { return }
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { ev in
            let editingText = (ev.window?.firstResponder as? NSTextView)?.isFieldEditor == true
            if editingText {
                if ev.keyCode == 53 { ev.window?.makeFirstResponder(nil); return nil } // Esc: kilépés a mezőből
                return ev
            }
            guard ev.window?.attachedSheet == nil else { return ev }
            let key: KalkKey
            switch ev.keyCode {
            case 36, 76: key = .returnKey
            case 51: key = .backspace
            case 117: key = .forwardDelete
            case 53: key = .escape
            case 126: key = .up
            case 125: key = .down
            default:
                let chars = (ev.modifierFlags.contains(.command) ? ev.charactersIgnoringModifiers : ev.characters) ?? ""
                guard !chars.isEmpty else { return ev }
                key = .char(chars.lowercased())
            }
            let e = KalkKeyEvent(key: key,
                                 command: ev.modifierFlags.contains(.command),
                                 shift: ev.modifierFlags.contains(.shift))
            return handler(e) ? nil : ev
        }
    }

    private func remove() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
    }
}
#else
private struct IOSKeyPress: ViewModifier {
    let enabled: Bool
    let handler: (KalkKeyEvent) -> Bool
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focusable(enabled)
            .focused($focused)
            .focusEffectDisabled()
            .onAppear { focused = enabled }
            .onKeyPress(phases: .down) { press in
                let key: KalkKey
                switch press.key {
                case .return: key = .returnKey
                case .delete: key = .backspace
                case .deleteForward: key = .forwardDelete
                case .escape: key = .escape
                case .upArrow: key = .up
                case .downArrow: key = .down
                default: key = .char(press.characters.lowercased())
                }
                let e = KalkKeyEvent(key: key, command: press.modifiers.contains(.command), shift: press.modifiers.contains(.shift))
                return handler(e) ? .handled : .ignored
            }
    }
}
#endif

extension View {
    /// Fizikai billentyűzet a számológép-nézetekhez.
    func kalkKeyboard(enabled: Bool = true, _ handler: @escaping (KalkKeyEvent) -> Bool) -> some View {
        #if os(macOS)
        modifier(MacKeyMonitor(enabled: enabled, handler: handler))
        #else
        modifier(IOSKeyPress(enabled: enabled, handler: handler))
        #endif
    }
}
