import AppKit
import SwiftUI

/// The search box — a real `NSTextField`, so selection, caret movement, `⌘A`/`⌘C`
/// and — crucially — the system input method work exactly as in any other text
/// field. The keystrokes are forwarded into it by the event tap (our app is never
/// frontmost), which is why the view also claims first responder itself.
struct SearchField: NSViewRepresentable {
    /// The live field, so the event tap can hand it its own first-responder
    /// status back if a click on a button moved focus away.
    static weak var current: NSTextField?

    @Binding var text: String
    /// Bumped whenever the popup opens: the field should grab focus again.
    let focusToken: UUID
    let placeholder: String

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.isEditable = true
        field.isSelectable = true
        field.usesSingleLineMode = true
        field.lineBreakMode = .byTruncatingTail
        field.font = Self.font
        field.textColor = .labelColor
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.font: Self.font, .foregroundColor: NSColor.tertiaryLabelColor])
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        Self.current = field
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.text = $text
        if field.stringValue != text {
            field.stringValue = text
        }
        if context.coordinator.lastFocusToken != focusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async {
                field.window?.makeFirstResponder(field)
                if let editor = field.currentEditor() {
                    editor.selectedRange = NSRange(location: (field.stringValue as NSString).length, length: 0)
                }
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        var lastFocusToken: UUID?

        init(text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            if text.wrappedValue != field.stringValue {
                text.wrappedValue = field.stringValue
            }
        }

        /// Return submits, Esc closes — handled here as a fallback for the case
        /// where the event reaches the field directly instead of the tap.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                NotificationCenter.default.post(name: .searchFieldSubmit, object: nil)
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                NotificationCenter.default.post(name: .searchFieldCancel, object: nil)
                return true
            default:
                return false
            }
        }
    }

    private static let font: NSFont = {
        let base = NSFont.systemFont(ofSize: 14, weight: .medium)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded),
              let rounded = NSFont(descriptor: descriptor, size: 14) else { return base }
        return rounded
    }()
}

extension Notification.Name {
    static let searchFieldSubmit = Notification.Name("com.weiyuankong.cliphistory.searchSubmit")
    static let searchFieldCancel = Notification.Name("com.weiyuankong.cliphistory.searchCancel")
}
