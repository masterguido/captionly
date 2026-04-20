import SwiftUI
enum UsageProfile: String, CaseIterable, Identifiable, Codable {
    case travel
    case realEstate
    case socialMedia
    case work
    
    var id: String { rawValue }
    
    var label: LocalizedStringKey {
        switch self {
        case .travel:      return "profile.travel"
        case .realEstate:  return "profile.realestate"
        case .socialMedia: return "profile.socialmedia"
        case .work:        return "profile.work"
        }
    }
    
    var icon: String {
        switch self {
        case .travel:      return "airplane"
        case .realEstate:  return "house"
        case .socialMedia: return "shareplay"
        case .work:        return "briefcase"
        }
    }
    
    var description: LocalizedStringKey {
        switch self {
        case .travel:      return "profile.travel.desc"
        case .realEstate:  return "profile.realestate.desc"
        case .socialMedia: return "profile.socialmedia.desc"
        case .work:        return "profile.work.desc"
        }
    }
    
    // Template sugerido por perfil
    var suggestedTemplate: TemplateStyle {
        switch self {
        case .travel:      return .instagramStory
        case .realEstate:  return .minimal
        case .socialMedia: return .instagramFeed
        case .work:        return .cinema
        }
    }
}


// MARK: - Enums
enum TextPosition: String, CaseIterable, Identifiable, Codable {
    case top, bottom, left, right, center
    var id: String { self.rawValue }
    var label: LocalizedStringKey {
        switch self {
            case .top:    return "settings.position.top"
            case .bottom: return "settings.position.bottom"
            case .left:   return "settings.position.left"
            case .right:  return "settings.position.right"
            case .center: return "settings.position.center"
        }
    }
}

enum FontSize: String, CaseIterable, Identifiable, Codable {
    case small, medium, large
    var id: String { self.rawValue }
    
    var sizeValue: CGFloat {
        switch self {
        case .small: return 14
        case .medium: return 20
        case .large: return 28
        }
    }
    
    var label: LocalizedStringKey {
            switch self {
            case .small:  return "settings.text.size.small"
            case .medium: return "settings.text.size.medium"
            case .large:  return "settings.text.size.large"
            }
        }
}
enum OverlaySize: String, Codable, CaseIterable, Identifiable {
    case small
    case medium
    case large
    
    var id: String { rawValue }
    
    var scale: CGFloat {
        switch self {
        case .small: return 0.15
        case .medium: return 0.30
        case .large: return 1.0
        }
    }
}

enum OverlayPosition: String, CaseIterable, Identifiable {
    case topLeft, topRight
    case center
    case bottomLeft, bottomRight
    
    var id: String { rawValue }
}



enum TemplateStyle: String, CaseIterable, Identifiable, Codable {
    case none
    case polaroid
    case vintage
    case cinema
    case minimal
    case instagramFeed
    case instagramStory
    case tiktok
    case twitter
    case realEstate
    
    var id: String { rawValue }
    
    var label: LocalizedStringKey {
        switch self {
        case .none:           return "template.none"
        case .polaroid:       return "template.polaroid"
        case .vintage:        return "template.vintage"
        case .cinema:         return "template.cinema"
        case .minimal:        return "template.minimal"
        case .instagramFeed:  return "template.instagram.feed"
        case .instagramStory: return "template.instagram.story"
        case .tiktok:         return "template.tiktok"
        case .twitter:        return "template.twitter"
        case .realEstate: return "template.realEstate"

        }
    }
    
    var icon: String {
        switch self {
        case .none:           return "xmark.circle"
        case .polaroid:       return "photo"
        case .vintage:        return "clock.arrow.circlepath"
        case .cinema:         return "film"
        case .minimal:        return "line.horizontal.3"
        case .instagramFeed:  return "square.grid.3x3"
        case .instagramStory: return "iphone"
        case .tiktok:         return "music.note"
        case .twitter:        return "bird"
        case .realEstate: return "dollarsign.circle"

        }
    }
    
    var aspectRatio: CGFloat? {
        switch self {
        case .instagramFeed:  return 1.0
        case .instagramStory: return 9.0 / 16.0
        case .tiktok:         return 9.0 / 16.0
        case .twitter:        return 16.0 / 9.0
        default:              return nil
        }
    }
    
    var safeZoneTop: CGFloat {
        switch self {
        case .instagramStory: return 0.15
        case .tiktok:         return 0.18
        default:              return 0.08
        }
    }
    
    var safeZoneBottom: CGFloat {
        switch self {
        case .instagramStory: return 0.22
        case .tiktok:         return 0.28
        case .twitter:        return 0.12
        default:              return 0.08
        }
    }
    
    var suggestedFont: String? {
        switch self {
        case .polaroid:       return "ChalkboardSE-Regular"
        case .vintage:        return "TimesNewRomanPSMT"
        case .cinema:         return "HelveticaNeue"
        case .minimal:        return "Avenir-Book"
        case .instagramFeed:  return "HelveticaNeue"
        case .instagramStory: return "HelveticaNeue"
        case .tiktok:         return "HelveticaNeue"
        case .twitter:        return "Avenir-Book"
        case .realEstate:     return "HelveticaNeue-Bold"
        case .none:           return nil
        }
    }
    
    var isSocialMedia: Bool {
        switch self {
        case .instagramFeed, .instagramStory, .tiktok, .twitter: return true
        default: return false
        }
    }
}


// MARK: - CodableColor
struct CodableColor: Codable, Equatable {
    var color: Color
    
    init(_ color: Color) {
        self.color = color
    }
    
    // Codable
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let data = try container.decode(Data.self)
        let uiColor = try NSKeyedUnarchiver.unarchivedObject(ofClass: UIColor.self, from: data) ?? .white
        self.color = Color(uiColor)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let uiColor = UIColor(self.color)
        let data = try NSKeyedArchiver.archivedData(withRootObject: uiColor, requiringSecureCoding: false)
        try container.encode(data)
    }
}

// MARK: - SettingsModel
@Observable
final class SettingsModel: Codable {
    // Preferencias generales
    var useVoiceRecognition: Bool = true
    var includeCountry: Bool = false
    var includeDate: Bool = false
    var currentCountry: String = ""
    
    // Texto
    var textPosition: TextPosition = .bottom
    var fontName: String = "HelveticaNeue"
    var fontSize: FontSize = .medium
    var textColor: CodableColor = .init(.white)
    var backgroundColor: CodableColor = .init(.black.opacity(0.5))
    var backgroundOpacity: Double = 0.6
    var fixedText: String = ""
    var cornerRadius: Double = 15
    var modeIndex: Int = 0
    
    // Image optional
    var imageData: Data? = nil
    // Image size and position
   var overlaySize: OverlaySize = .medium

    var overlayPosition: OverlayPosition = .center
    var activeTemplate: TemplateStyle = .none

    enum CodingKeys: String, CodingKey {
        case useVoiceRecognition, includeCountry, includeDate
        case textPosition, fontName, fontSize
        case textColor, backgroundColor, fixedText, cornerRadius, imageData
    }
    
    init() {}
    
    // MARK: - Codable
    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        useVoiceRecognition = try container.decode(Bool.self, forKey: .useVoiceRecognition)
        includeCountry = try container.decode(Bool.self, forKey: .includeCountry)
        includeDate = try container.decode(Bool.self, forKey: .includeDate)
        textPosition = try container.decode(TextPosition.self, forKey: .textPosition)
        fontName = try container.decode(String.self, forKey: .fontName)
        fontSize = try container.decode(FontSize.self, forKey: .fontSize)
        textColor = try container.decode(CodableColor.self, forKey: .textColor)
        backgroundColor = try container.decode(CodableColor.self, forKey: .backgroundColor)
        fixedText = try container.decodeIfPresent(String.self, forKey: .fixedText) ?? ""
        cornerRadius = try container.decodeIfPresent(CGFloat.self, forKey: .cornerRadius) ?? 15
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(useVoiceRecognition, forKey: .useVoiceRecognition)
        try container.encode(includeCountry, forKey: .includeCountry)
        try container.encode(includeDate, forKey: .includeDate)
        try container.encode(textPosition, forKey: .textPosition)
        try container.encode(fontName, forKey: .fontName)
        try container.encode(fontSize, forKey: .fontSize)
        try container.encode(textColor, forKey: .textColor)
        try container.encode(backgroundColor, forKey: .backgroundColor)
        try container.encode(fixedText, forKey: .fixedText)
        try container.encode(cornerRadius, forKey: .cornerRadius)
        try container.encodeIfPresent(imageData, forKey: .imageData)
    }
}

func applyTemplateFrame(_ image: UIImage, template: TemplateStyle, text: String = "") -> UIImage {
    guard template != .none && !template.isSocialMedia else { return image }
    
    let size = image.size
    UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
    image.draw(in: CGRect(origin: .zero, size: size))
    
    let context = UIGraphicsGetCurrentContext()!
    
    switch template {
    case .polaroid:
        let borderSide   = size.width * 0.05
        let borderBottom = size.width * 0.22  // zona blanca abajo más generosa
        let borderTop    = size.width * 0.05

        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)

        // Fondo blanco total
        UIColor.white.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))

        // Foto adentro con margen
        let photoRect = CGRect(
            x: borderSide,
            y: borderTop,
            width: size.width - borderSide * 2,
            height: size.height - borderTop - borderBottom
        )
        image.draw(in: photoRect)

        // Texto en la zona blanca inferior
        if !text.isEmpty {
            let fontSize = size.width * 0.045
            let font = UIFont(name: "RockSalt", size: fontSize)
                ?? UIFont.systemFont(ofSize: fontSize, weight: .regular)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineBreakMode = .byWordWrapping

            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1.0),
                .paragraphStyle: paragraph
            ]

            let maxWidth = size.width - borderSide * 4
            let textBounds = (text as NSString).boundingRect(
                with: CGSize(width: maxWidth, height: borderBottom),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: attrs,
                context: nil
            )

            let textRect = CGRect(
                x: (size.width - textBounds.width) / 2,
                y: size.height - borderBottom + (borderBottom - textBounds.height) / 2,
                width: textBounds.width,
                height: textBounds.height
            )

            (text as NSString).draw(
                with: textRect,
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: attrs,
                context: nil
            )
        }

        let polaroidResult = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return polaroidResult ?? image
        
    case .vintage:
        // Bordes sepia + esquineras
        let borderWidth = size.width * 0.04
        UIColor(red: 0.85, green: 0.75, blue: 0.55, alpha: 0.6).setStroke()
        context.setLineWidth(borderWidth)
        context.stroke(CGRect(
            x: borderWidth / 2, y: borderWidth / 2,
            width: size.width - borderWidth,
            height: size.height - borderWidth
        ))
        // Esquineras
        let cornerSize = size.width * 0.06
        let margin     = size.width * 0.04
        UIColor(red: 0.85, green: 0.75, blue: 0.55, alpha: 0.9).setStroke()
        context.setLineWidth(size.width * 0.008)
        let corners: [(CGFloat, CGFloat)] = [
            (margin, margin),
            (size.width - margin - cornerSize, margin),
            (margin, size.height - margin - cornerSize),
            (size.width - margin - cornerSize, size.height - margin - cornerSize)
        ]
        for (cx, cy) in corners {
            context.move(to: CGPoint(x: cx + cornerSize, y: cy))
            context.addLine(to: CGPoint(x: cx, y: cy))
            context.addLine(to: CGPoint(x: cx, y: cy + cornerSize))
            context.strokePath()
        }
        
    case .cinema:
        // Franjas negras arriba y abajo
        let stripeHeight = size.height * 0.10
        UIColor.black.setFill()
        UIRectFill(CGRect(x: 0, y: 0,
                          width: size.width, height: stripeHeight))
        UIRectFill(CGRect(x: 0, y: size.height - stripeHeight,
                          width: size.width, height: stripeHeight))
        
    case .minimal:
        // Línea fina en el borde inferior
        let lineHeight = size.height * 0.004
        let lineY      = size.height - lineHeight
        UIColor.white.withAlphaComponent(0.6).setFill()
        UIRectFill(CGRect(x: 0, y: lineY, width: size.width, height: lineHeight))
        
    default:
        break
    }
    
    let result = UIGraphicsGetImageFromCurrentImageContext()
    UIGraphicsEndImageContext()
    return result ?? image
}
