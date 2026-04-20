//
//  UIImage+Caption.swift
//  iPhotoPlus
//
//  Created by Carlos Guidobono on 30/9/25.
//
import UIKit

extension UIImage {
    func withCaption(_ text: String, maxWidth: CGFloat = 2000) -> UIImage {
        // 🔹 Escalar imagen si es muy grande
        let scaleFactor = min(1, maxWidth / self.size.width)
        let newSize = CGSize(width: self.size.width * scaleFactor,
                             height: self.size.height * scaleFactor)
        
        let renderer = UIGraphicsImageRenderer(size: newSize)
        
        return renderer.image { context in
            // dibujar la foto escalada
            self.draw(in: CGRect(origin: .zero, size: newSize))
            
            // configurar estilo de texto
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center
            
            let fontSize = newSize.width * 0.05
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraphStyle
            ]
            
            // calcular tamaño real del texto
            let padding: CGFloat = 20
            let maxTextWidth = newSize.width - 2 * padding
            let boundingRect = text.boundingRect(
                with: CGSize(width: maxTextWidth, height: .greatestFiniteMagnitude),
                options: .usesLineFragmentOrigin,
                attributes: attrs,
                context: nil
            )
            
            // rectángulo de fondo
            let rectWidth = boundingRect.width + 2 * padding
            let rectHeight = boundingRect.height + 2 * padding
            let rectX = (newSize.width - rectWidth) / 2
            let rectY = newSize.height - rectHeight - 40
            
            let backgroundRect = CGRect(x: rectX, y: rectY, width: rectWidth, height: rectHeight)
            
            // dibujar fondo negro semitransparente
            UIColor.black.withAlphaComponent(0.6).setFill()
            context.cgContext.fill(backgroundRect)
            
            // dibujar texto
            let textRect = CGRect(x: rectX + padding,
                                  y: rectY + padding,
                                  width: boundingRect.width,
                                  height: boundingRect.height)
            text.draw(in: textRect, withAttributes: attrs)
        }
    }
}
