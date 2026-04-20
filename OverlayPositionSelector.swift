//
//  OverlayPositionSelector.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 3/12/25.
//

import SwiftUI

struct OverlayPositionSelector: View {
    @Binding var position: OverlayPosition

    var body: some View {
        HStack(spacing: 16) {
            posButton(.topLeft)
            posButton(.topRight)
            posButton(.center)
            posButton(.bottomLeft)
            posButton(.bottomRight)
        }
        .buttonStyle(.plain) // ← Esto evita el comportamiento raro en List/Form
        .padding(.vertical, 6)
    }

    private func posButton(_ p: OverlayPosition) -> some View {
        Button {
            position = p          // ← Esto SÍ actualiza correctamente
        } label: {
            Text(symbol(for: p))
                .font(.system(size: 20))
                .frame(width: 44, height: 44) // área táctil mínima garantizada
                .background(position == p ? Color.blue.opacity(0.7) : Color.gray.opacity(0.3))
                .cornerRadius(8)
                .contentShape(Rectangle()) // ← evita taps fantasmas
        }
    }

    private func symbol(for p: OverlayPosition) -> String {
        switch p {
        case .topLeft: return "↖︎"
        case .topRight: return "↗︎"
        case .center: return "•"
        case .bottomLeft: return "↙︎"
        case .bottomRight: return "↘︎"
        }
    }
}
