import SwiftUI
import AppKit

struct MacNumberField: View {
    let placeholder: String
    @Binding var value: Double
    var width: CGFloat = 60

    @State private var text = ""

    var body: some View {
        MacTextField(placeholder: placeholder, text: $text, bordered: true, alignment: .right)
            .frame(width: width)
            .onAppear { text = Self.format(value) }
            .onChange(of: text) { _, newValue in
                if let parsed = Self.parse(newValue) { value = parsed }
            }
            .onChange(of: value) { _, newValue in
                if Self.parse(text) != newValue { text = Self.format(newValue) }
            }
    }

    private static func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    private static func parse(_ string: String) -> Double? {
        Double(string.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }
}

struct MacTextField: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var focusOnAppear = false
    var bordered = false
    var secure = false
    var focusTick = 0
    var alignment: NSTextAlignment = .natural
    var onSubmit: (() -> Void)? = nil

    func makeNSView(context: Context) -> NSTextField {
        let field = secure ? NSSecureTextField(string: text) : NSTextField(string: text)
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.lineBreakMode = .byTruncatingTail
        field.alignment = alignment
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        if bordered {
            field.isBordered = true
            field.bezelStyle = .roundedBezel
            field.drawsBackground = true
            field.focusRingType = .default
        } else {
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
        }
        if let descriptor = NSFont.systemFont(ofSize: NSFont.systemFontSize).fontDescriptor.withDesign(.rounded) {
            field.font = NSFont(descriptor: descriptor, size: NSFont.systemFontSize)
        }
        if focusOnAppear {
            DispatchQueue.main.async {
                if let window = field.window {
                    context.coordinator.didFocus = true
                    window.makeFirstResponder(field)
                }
            }
        }
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        context.coordinator.parent = self
        if nsView.stringValue != text,
           nsView.currentEditor() == nil || context.coordinator.lastReported != text {
            nsView.stringValue = text
            context.coordinator.lastReported = text
        }
        nsView.placeholderString = placeholder
        if focusOnAppear, !context.coordinator.didFocus, let window = nsView.window {
            context.coordinator.didFocus = true
            window.makeFirstResponder(nsView)
        }
        if focusTick != context.coordinator.lastFocusTick {
            context.coordinator.lastFocusTick = focusTick
            if let window = nsView.window { window.makeFirstResponder(nsView) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: MacTextField
        var didFocus = false
        var lastFocusTick = 0
        var lastReported: String?

        init(_ parent: MacTextField) { self.parent = parent }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            lastReported = field.stringValue
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit?()
                return true
            }
            return false
        }
    }
}
