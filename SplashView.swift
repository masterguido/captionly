//
//  SplashView.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 2/10/25.
//
import SwiftUI

struct SplashView: View {
    @State private var isActive = false

    var body: some View {
        if isActive {
            ContentView() // tu vista principal
        } else {
            VStack {
                Image("icono1024") // tu logo en Assets
                    .resizable()
                    .scaledToFit()
                    .frame(width: 200, height: 200)
                Text("CaptionateIt")
                    .font(.largeTitle)
                    .bold()
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation {
                        isActive = true
                    }
                }
            }
        }
    }
}
