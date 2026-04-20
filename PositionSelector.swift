//
//  PositionSelector.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 3/12/25.
//
import SwiftUI

struct PositionSelector: View {
    @Binding var selected: OverlayPosition

    let grid: [[OverlayPosition?]] = [
        [.topLeft,    nil,        .topRight],
        [nil,         .center,    nil],
        [.bottomLeft, nil,        .bottomRight]
    ]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<3) { row in
                HStack(spacing: 12) {
                    ForEach(0..<3) { col in
                        let pos = grid[row][col]
                        Button {
                            if let pos = pos {
                                selected = pos
                            }
                        } label: {
                            Circle()
                                .frame(width: 26, height: 26)
                                .opacity(pos == nil ? 0 : 1)
                                .overlay(
                                    Circle()
                                        .stroke(Color.blue, lineWidth: selected == pos ? 3 : 1)
                                )
                        }
                        .disabled(pos == nil)
                    }
                }
            }
        }
    }
}
