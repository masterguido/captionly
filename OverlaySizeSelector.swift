//
//  OverlaySizeSelector.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 3/12/25.
//
import SwiftUI

struct OverlaySizeSelector: View {
    @Binding var size: OverlaySize

    var body: some View {
        HStack(spacing: 12) {
            sizeButton(.small)
            sizeButton(.medium)
            sizeButton(.large)
        }
        .buttonStyle(.plain)
        .onChange(of: size) { new in
            print("OverlaySizeSelector → size changed to", new)
        }
    }

    private func sizeButton(_ s: OverlaySize) -> some View {
        Button {
            size = s
        } label: {
            Text(label(for: s))
                .frame(width: 50, height: 40)
                .background(size == s ? Color.accentColor.opacity(0.7) : Color.gray.opacity(0.25))
                .cornerRadius(8)
                .foregroundColor(.white)
                .contentShape(Rectangle()) // amplia área táctil
        }
    }

    private func label(for s: OverlaySize) -> String {
        switch s {
        case .small: return "S"
        case .medium: return "M"
        case .large: return "L"
        }
    }
}
