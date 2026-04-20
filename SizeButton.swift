//
//  SizeButton.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 3/12/25.
//

import SwiftUI

struct SizeButton: View {
    let size: OverlaySize
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .frame(width: 40, height: 40)
                .background(isSelected ? Color.blue.opacity(0.7) : Color.gray.opacity(0.3))
                .foregroundColor(.white)
                .cornerRadius(8)
        }
    }

    private var label: String {
        switch size {
        case .small: return "S"
        case .medium: return "M"
        case .large: return "L"
        }
    }
}
