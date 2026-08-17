import SwiftUI
import AppKit

struct MacTextEditor: View {
    let placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 64

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextViewRepresentable(text: $text)
                .frame(minHeight: minHeight)
            if text.isEmpty {
                Text(placeholder)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 8)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct TextViewRepresentable: NSViewRepresentable {
    @Binding var text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = true
        if let textView = scroll.documentView as? NSTextView {
            textView.delegate = context.coordinator
            textView.string = text
            textView.isRichText = false
            textView.allowsUndo = true
            textView.drawsBackground = true
            textView.textContainerInset = NSSize(width: 5, height: 6)
            if let descriptor = NSFont.systemFont(ofSize: NSFont.systemFontSize).fontDescriptor.withDesign(.rounded) {
                textView.font = NSFont(descriptor: descriptor, size: NSFont.systemFontSize)
            }
        }
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = nsView.documentView as? NSTextView else { return }
        if textView.string != text,
           textView.window?.firstResponder !== textView || context.coordinator.lastReported != text {
            textView.string = text
            context.coordinator.lastReported = text
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TextViewRepresentable
        var lastReported: String?

        init(_ parent: TextViewRepresentable) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            lastReported = textView.string
            parent.text = textView.string
        }
    }
}
