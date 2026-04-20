import SwiftUI
import UIKit

// NativeTextEditor
// UIViewRepresentable que envuelve UITextView directamente.
// Soluciona el bug de SwiftUI donde TextEditor no muestra el texto
// inicial cuando aparece dentro de una animación o transición.
//
// Uso: NativeTextEditor(text: $miTexto)

struct NativeTextEditor: UIViewRepresentable {
    @Binding var text: String
    private let initialText: String

    init(text: Binding<String>) {
        self._text = text
        self.initialText = text.wrappedValue
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.delegate = context.coordinator
        tv.font = UIFont.systemFont(ofSize: 16, weight: .light)
        tv.textColor = .white
        tv.backgroundColor = .clear
        tv.isScrollEnabled = true
        tv.isEditable = true
        tv.text = initialText
        DispatchQueue.main.async {
            tv.becomeFirstResponder()
            let end = tv.endOfDocument
            tv.selectedTextRange = tv.textRange(from: end, to: end)
        }
        return tv
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.text != text && !uiView.isFirstResponder {
            uiView.text = text
        }
    }

    class Coordinator: NSObject, UITextViewDelegate {
        var parent: NativeTextEditor
        init(_ parent: NativeTextEditor) { self.parent = parent }
        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }
    }
}
