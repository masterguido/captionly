import SwiftUI
import PhotosUI

struct SettingsView: View {
    @State private var selectedPhoto: PhotosPickerItem? = nil
    @Bindable var settings: SettingsModel
    @Environment(\.dismiss) private var dismiss

    // Colores predefinidos (lógica original intacta)
    let textColors: [Color] = [.white, .black, .red, .green, .blue, .yellow, .orange, .green]
    let backgroundColors: [Color] = [
        Color.black.opacity(1.0),
        Color.gray.opacity(1.0),
        Color.white.opacity(1.0),
        Color.blue.opacity(1.0),
        Color.green.opacity(1.0),
        Color.orange.opacity(1.0),
        Color.yellow.opacity(1.0),
        Color.red.opacity(1.0)
    ]

    var body: some View {
        let modo = settings.modeIndex

        ZStack {
            // ── Fondo ────────────────────────────────────────────────
            Color(red: 0.04, green: 0.04, blue: 0.09).ignoresSafeArea()
            EllipticalGradient(
                colors: [Color(red: 1.0, green: 0.6, blue: 0.1).opacity(0.12), .clear],
                center: .topTrailing
            ).ignoresSafeArea()

            VStack(spacing: 0) {

                // ── Nav bar ──────────────────────────────────────────
                HStack(alignment: .bottom) {
                    Text("settings.title")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.white)
                        .tracking(-0.5)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(
                                Color(red: 1.0, green: 0.6, blue: 0.2),
                                Color.white.opacity(0.1)
                            )
                            .symbolRenderingMode(.palette)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 16)

                Divider()
                    .background(Color.white.opacity(0.07))

                // ── Scroll ───────────────────────────────────────────
                ScrollView {
                    VStack(spacing: 24) {

                        // ── OVERLAY MODE ─────────────────────────────
                        SettingsCard {
                            VStack(alignment: .leading, spacing: 16) {
                                //SectionLabel(LocalizedStringKey("settings.overlay"))
                                RowLabel(icon: "square.2.layers.3d", text: "settings.overlay")
                                Picker("Overlay mode", selection: $settings.modeIndex) {
                                    Text("settings.overlay.voice").tag(0)
                                    Text("settings.overlay.text").tag(1)
                                    Text("settings.overlay.image").tag(2)
                                }
                                .pickerStyle(.segmented)
                                .onChange(of: modo) { newValue in
                                    switch modo {
                                    case 0:  settings.useVoiceRecognition = (newValue == 0)
                                    case 1:  settings.useVoiceRecognition = false
                                    case 2:  settings.useVoiceRecognition = false
                                    default: settings.useVoiceRecognition = (newValue == 0)
                                    }
                                }

                                // Imagen opcional (modo 2)
                                if modo == 2 {
                                    VStack(alignment: .leading, spacing: 12) {
                                        CardDivider()
                                        SectionLabel("settings.overlay.image.optional")

                                        if let data = settings.imageData,
                                           let uiImage = UIImage(data: data) {
                                            Image(uiImage: uiImage)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(maxHeight: 150)
                                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        }

                                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                                            Label("settings.overlay.image.choose", systemImage: "photo")
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(Color(red: 1.0, green: 0.75, blue: 0.4))
                                        }
                                        .onChange(of: selectedPhoto) { newValue in
                                            Task {
                                                if let data = try? await newValue?.loadTransferable(type: Data.self) {
                                                    settings.imageData = data
                                                }
                                            }
                                        }

                                        if settings.imageData != nil {
                                            OverlayPositionSelector(position: $settings.overlayPosition)
                                            OverlaySizeSelector(size: $settings.overlaySize)

                                            Button(role: .destructive) {
                                                settings.imageData = nil
                                            } label: {
                                                Label("Eliminar imagen", systemImage: "trash")
                                                    .font(.system(size: 14, weight: .medium))
                                                    .foregroundStyle(Color.red.opacity(0.85))
                                            }
                                        }
                                    }
                                }

                                // Texto fijo (modos 0 y 1)
                                if !settings.useVoiceRecognition && modo != 2 {
                                    CardDivider()
                                    TextField("settings.overlay.text", text: Binding(
                                        get: { settings.fixedText },
                                        set: { settings.fixedText = $0 }
                                    ))
                                    .font(.system(size: 15))
                                    .foregroundStyle(.white)
                                    .padding(12)
                                    .background(Color.white.opacity(0.07))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                                    )
                                }

                                // Posición
                                CardDivider()
                                RowLabel(icon: "arrow.up.and.down.and.arrow.left.and.right", text: "settings.position.title")
                                Picker("Posición", selection: Binding<TextPosition>(
                                    get: { settings.textPosition },
                                    set: { settings.textPosition = $0 }
                                )) {
                                    ForEach(TextPosition.allCases) { pos in
                                        Text(pos.label).tag(pos)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        // ── ESTILO DEL TEXTO (modos 0 y 1) ──────────
                        if modo != 2 {
                            
                            // Tamaño y fuente
                            SettingsCard {
                                VStack(alignment: .leading, spacing: 16) {
                                    SectionLabel("settings.text.style")
                                    
                                    RowLabel(icon: "textformat.size", text: "settings.text.size")
                                    Picker("Tamaño de letra", selection: Binding<FontSize>(
                                        get: { settings.fontSize },
                                        set: { settings.fontSize = $0 }
                                    )) {
                                        ForEach(FontSize.allCases) { size in
                                            Text(size.label).tag(size)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    
                                    CardDivider()
                                    RowLabel(icon: "f.cursive", text: "settings.text.font")
                                    
                                    let availableFonts = [
                                        "Georgia",
                                        "TimesNewRomanPSMT",
                                        "HelveticaNeue",
                                        "PermanentMarker",
                                        "ChalkboardSE-Regular",
                                        "RockSalt"
                                    ]
                                    let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
                                    
                                    LazyVGrid(columns: columns, spacing: 10) {
                                        ForEach(availableFonts, id: \.self) { font in
                                            Button {
                                                settings.fontName = font
                                            } label: {
                                                Text("Aa")
                                                    .font(.custom(font, size: 26))
                                                    .frame(maxWidth: .infinity, minHeight: 52)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .fill(settings.fontName == font
                                                                  ? Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.2)
                                                                  : Color.white.opacity(0.06))
                                                    )
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .stroke(
                                                                settings.fontName == font
                                                                ? Color(red: 1.0, green: 0.6, blue: 0.2)
                                                                : Color.white.opacity(0.1),
                                                                lineWidth: settings.fontName == font ? 1.5 : 0.5
                                                            )
                                                    )
                                                    .foregroundStyle(.white)
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel("Fuente \(font)")
                                        }
                                    }
                                }
                            }
                            
                            // Colores
                            SettingsCard {
                                VStack(alignment: .leading, spacing: 16) {
                                    SectionLabel("settings.colors.title")
                                    
                                    RowLabel(icon: "textformat", text: "settings.colors.text")
                                    ColorDots(colors: textColors, selected: settings.textColor.color) { color in
                                        settings.textColor = CodableColor(color)
                                    }
                                    
                                    CardDivider()
                                    RowLabel(icon: "rectangle.fill", text: "settings.colors.back")
                                    ColorDots(colors: backgroundColors, selected: settings.backgroundColor.color) { color in
                                        settings.backgroundColor = CodableColor(color)
                                    }
                                    
                                    
                                }
                            }
                        }
                        //Transparencia
                        SettingsCard{
                            VStack(alignment: .leading, spacing: 16) {
                                SectionLabel("settings.transparency.title")
                                HStack {
                                    RowLabel(icon: "circle.lefthalf.filled", text: "settings.colors.transparency")
                                    Spacer()
                                    Text("\(Int(settings.backgroundOpacity * 100))%")
                                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                Slider(value: Binding(
                                    get: { settings.backgroundOpacity },
                                    set: { settings.backgroundOpacity = $0 }
                                ), in: 0...1)
                                .tint(Color(red: 1.0, green: 0.55, blue: 0.1))
                            }
                        }
                        if modo != 2 {
                            // Borde
                            SettingsCard {
                                VStack(alignment: .leading, spacing: 16) {
                                    SectionLabel("settings.boxshape.title")

                                    Picker("Radio", selection: $settings.cornerRadius) {
                                        Text("settings.boxshape.rect").tag(0.0 as Double)
                                        Text("settings.boxshape.rounded").tag(12.0 as Double)
                                        Text("settings.boxshape.round").tag(25.0 as Double)
                                    }
                                    .pickerStyle(.segmented)
                                }
                            }
                            
                            SettingsCard {
                                VStack(alignment: .leading, spacing: 16) {
                                    SectionLabel("settings.templates")
                                    
                                    // Plantillas de estilo
                                    SectionLabel("settings.templates.style")
                                    templateGrid(TemplateStyle.allCases.filter { !$0.isSocialMedia })
                                    
                                    CardDivider()
                                    
                                    // Plantillas de redes sociales
                                    SectionLabel("settings.templates.social")
                                    templateGrid(TemplateStyle.allCases.filter { $0.isSocialMedia })
                                    
                                    if settings.activeTemplate.isSocialMedia {
                                        CardDivider()
                                        HStack(spacing: 8) {
                                            Image(systemName: "crop")
                                                .font(.system(size: 12))
                                                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                                            Text("settings.templates.crop.hint")
                                                .font(.system(size: 12))
                                                .foregroundStyle(.white.opacity(0.4))
                                        }
                                    }
                                }
                            }

                            // Opciones adicionales
                            SettingsCard {
                                VStack(alignment: .leading, spacing: 0) {
                                    SectionLabel("settings.options.title")
                                        .padding(.bottom, 12)

                                    ToggleRow(
                                        icon: "mappin.and.ellipse",
                                        label: "settings.options.country",
                                        isOn: Binding(
                                            get: { settings.includeCountry },
                                            set: { settings.includeCountry = $0 }
                                        )
                                    )
                                    CardDivider()
                                    ToggleRow(
                                        icon: "calendar",
                                        label: "settings.options.date",
                                        isOn: Binding(
                                            get: { settings.includeDate },
                                            set: { settings.includeDate = $0 }
                                        )
                                    )
                                }
                            }
                            aboutSection
                                
                            
                        }

                        Spacer(minLength: 40)
                        
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                }
                
            }
        }
        .preferredColorScheme(.dark)
    }
    
    @ViewBuilder
    private func templateGrid(_ templates: [TemplateStyle]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(templates) { template in
                Button { applyTemplate(template) } label: {
                    VStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(settings.activeTemplate == template
                                      ? Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.2)
                                      : Color.white.opacity(0.06))
                                .frame(height: 64)
                            TemplatePreview(template: template)
                                .frame(width: 44, height: 44)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(
                                    settings.activeTemplate == template
                                    ? Color(red: 1.0, green: 0.6, blue: 0.2)
                                    : Color.white.opacity(0.1),
                                    lineWidth: settings.activeTemplate == template ? 1.5 : 0.5
                                )
                        )
                        Text(template.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(settings.activeTemplate == template
                                             ? Color(red: 1.0, green: 0.75, blue: 0.4)
                                             : .white.opacity(0.5))
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func applyTemplate(_ template: TemplateStyle) {
        settings.activeTemplate = template
        guard template != .none else { return }
        
        if let font = template.suggestedFont {
            settings.fontName = font
        }
        
        switch template {
        case .polaroid:
            settings.textColor = CodableColor(.black)
            settings.backgroundColor = CodableColor(.white)
            settings.backgroundOpacity = 1.0
            settings.textPosition = .bottom
            settings.cornerRadius = 0
            settings.fontSize = .medium
        case .vintage:
            settings.textColor = CodableColor(Color(red: 0.85, green: 0.75, blue: 0.55))
            settings.backgroundColor = CodableColor(Color(red: 0.15, green: 0.10, blue: 0.05))
            settings.backgroundOpacity = 0.85
            settings.textPosition = .bottom
            settings.cornerRadius = 4
            settings.fontSize = .medium
        case .cinema:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 1.0
            settings.textPosition = .bottom
            settings.cornerRadius = 0
            settings.fontSize = .small
        case .minimal:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.3
            settings.textPosition = .bottom
            settings.cornerRadius = 25
            settings.fontSize = .small
        case .instagramFeed:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.55
            settings.textPosition = .bottom
            settings.cornerRadius = 20
            settings.fontSize = .medium
        case .instagramStory:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.6
            settings.textPosition = .bottom
            settings.cornerRadius = 20
            settings.fontSize = .large
        case .tiktok:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.65
            settings.textPosition = .bottom
            settings.cornerRadius = 15
            settings.fontSize = .large
        case .twitter:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.5
            settings.textPosition = .bottom
            settings.cornerRadius = 12
            settings.fontSize = .small
        case .realEstate:
            settings.textColor = CodableColor(.white)
            settings.backgroundColor = CodableColor(.black)
            settings.backgroundOpacity = 0.6
            settings.textPosition = .bottom
            settings.cornerRadius = 10
            settings.fontSize = .medium

        case .none:
            break
        }
    }
}

// MARK: - Componentes de diseño (privados a este archivo)

private struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                    )
            )
    }
}

private struct SectionLabel: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.8)
            .foregroundStyle(.white.opacity(0.32))
    }
}

private struct RowLabel: View {
    let icon: String
    let text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        } icon: {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35).opacity(0.8))
            
        }
    }
}

private struct CardDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 0.5)
    }
}

private struct ToggleRow: View {
    let icon: String
    let label: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Text(label)
                .font(.system(size: 15))
                .foregroundStyle(.white)
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(Color(red: 1.0, green: 0.55, blue: 0.1))
        }
        .padding(.vertical, 6)
    }
}

private struct ColorDots: View {
    let colors: [Color]
    let selected: Color
    let onSelect: (Color) -> Void

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Circle()
                    .fill(color)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Circle()
                            .stroke(
                                selected == color
                                ? Color(red: 1.0, green: 0.6, blue: 0.2)
                                : Color.white.opacity(0.15),
                                lineWidth: selected == color ? 2 : 0.5
                            )
                    )
                    .shadow(color: selected == color
                            ? Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.5)
                            : .clear,
                            radius: 6)
                    .onTapGesture { onSelect(color) }
            }
        }
    }
}

private var aboutSection: some View {
    VStack(alignment: .leading, spacing: 12) {
        
        
        
        SettingsCard {
            VStack(spacing: 0) {

                
                // App icon row
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.75, blue: 0.2),
                                Color(red: 1.0, green: 0.4, blue: 0.3)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: "textformat.alt")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(.white)
                        )
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Captionly")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                        Text(String(format: String(localized: "settings.about.version"), appVersion))
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    Spacer()
                }
                .padding(.bottom, 14)
                
                Divider()
                    .background(Color.white.opacity(0.08))
                
                // Autor
                HStack(spacing: 14) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(red: 0.5, green: 0.7, blue: 1.0))
                        .frame(width: 28, height: 28)
                        .background(Color(red: 0.5, green: 0.7, blue: 1.0).opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    Text("settings.about.author")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text("Carlos Guidobono")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.4))
                }
                .padding(.top, 14)
                
                // Empresa
                HStack(spacing: 14) {
                    Image(systemName: "building.2.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(red: 1.0, green: 0.75, blue: 0.2))
                        .frame(width: 28, height: 28)
                        .background(Color(red: 1.0, green: 0.75, blue: 0.2).opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    Text("settings.about.company")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text("Crazy Patito")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.4))
                }
                .padding(.top, 14)
            }
        }
        
       
    }
}
private var appVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
}

private struct TemplatePreview: View {
    let template: TemplateStyle

    var body: some View {
        switch template {
        case .none:
            Image(systemName: "xmark")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(.white.opacity(0.3))

        case .polaroid:
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white)
                    .frame(width: 36, height: 40)
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 30, height: 24)
                    .offset(y: -8)
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 36, height: 10)
            }

        case .vintage:
            ZStack {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(red: 0.85, green: 0.75, blue: 0.55).opacity(0.3))
                    .frame(width: 36, height: 36)
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color(red: 0.85, green: 0.75, blue: 0.55).opacity(0.6), lineWidth: 1.5)
                    .frame(width: 30, height: 30)
            }

        case .cinema:
            ZStack {
                Rectangle()
                    .fill(Color.black.opacity(0.8))
                    .frame(width: 40, height: 28)
                Rectangle()
                    .fill(Color.black)
                    .frame(width: 40, height: 6)
                    .offset(y: -11)
                Rectangle()
                    .fill(Color.black)
                    .frame(width: 40, height: 6)
                    .offset(y: 11)
            }

        case .minimal:
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 36, height: 36)
                Capsule()
                    .fill(Color.white.opacity(0.4))
                    .frame(width: 24, height: 4)
                    .padding(.bottom, 5)
            }

        case .instagramFeed:
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 36, height: 36)
                Image(systemName: "square.grid.3x3")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(Color(red: 0.9, green: 0.4, blue: 0.6))
            }

        case .instagramStory:
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 24, height: 36)
                Image(systemName: "iphone")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(Color(red: 0.9, green: 0.4, blue: 0.6))
            }

        case .tiktok:
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 24, height: 36)
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(.white.opacity(0.7))
            }

        case .twitter:
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 36, height: 24)
                Image(systemName: "bird")
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(Color(red: 0.3, green: 0.6, blue: 0.9))
            }
        case .realEstate:
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 36, height: 36)
                
                Rectangle()
                    .fill(Color.black.opacity(0.7))
                    .frame(width: 36, height: 12)
                
                VStack(spacing: 2) {
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 20, height: 3)
                    Rectangle()
                        .fill(Color.white.opacity(0.7))
                        .frame(width: 14, height: 2)
                }
                .padding(.bottom, 3)
            }

        }
    }
}
