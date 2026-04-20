//
//  PhotoSaver.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 30/9/25.
//

import UIKit
import Photos

func saveToLibrary(_ image: UIImage) {
    PHPhotoLibrary.shared().performChanges({
        PHAssetChangeRequest.creationRequestForAsset(from: image)
    }) { success, error in
        if success {
            print("✅ Imagen guardada en Fotos")
        } else {
            print("❌ Error: \(String(describing: error))")
        }
    }
}
