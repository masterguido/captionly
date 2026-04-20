//
//  iPhotoPlusApp.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 30/9/25.
//

import SwiftUI

@main
struct iPhotoPlusApp: App {
    @State private var settings = SettingsModel()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(settings)
        }
    }
}
