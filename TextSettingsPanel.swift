import SwiftUI

struct TextSettingsPanel: View {
    //@Environment(SettingsModel.self) var settings
    @Binding var settings: SettingsModel
    let textColors: [Color] = [.white, .black, .red, .green, .blue, .yellow]
    let backgroundColors: [Color] = [
        Color.black.opacity(0.2),
        Color.black.opacity(0.5),
        Color.gray.opacity(0.5),
        Color.white.opacity(0.2),
        Color.white.opacity(0.5),
        Color.yellow.opacity(0.3)
    ]
    let cornerOptions: [CGFloat] = [0, 5, 15, 30]

    // Local state para controles (evita que UI y model peleen)
    @State private var localTextColor: Color = .white
    @State private var localBackgroundColor: Color = Color.black.opacity(0.5)
    @State private var localCornerRadius: CGFloat = 15

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Texto (preview corto opcional)
            Text("Estilo del texto").font(.headline)

            // Colors - texto
            Text("Color de letra").font(.subheadline)
            HStack {
                ForEach(textColors, id: \.self) { color in
                    Button {
                        localTextColor = color
                        settings.textColor.color = color
                    } label: {
                        Circle()
                            .fill(color)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().stroke(localTextColor == color ? Color.blue : Color.clear, lineWidth: 2))
                    }
                }
            }

            // Colors - fondo
            Text("Color de fondo").font(.subheadline)
            HStack {
                ForEach(backgroundColors, id: \.self) { color in
                    Button {
                        localBackgroundColor = color
                        settings.backgroundColor.color = color
                    } label: {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(color)
                            .frame(width: 34, height: 30)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(localBackgroundColor == color ? Color.blue : Color.clear, lineWidth: 2))
                    }
                }
            }

            // Corner radius
            Text("Borde del recuadro").font(.subheadline)
            HStack {
                ForEach(cornerOptions, id: \.self) { r in
                    Button {
                        localCornerRadius = r
                        settings.cornerRadius = r
                    } label: {
                        RoundedRectangle(cornerRadius: r)
                            .stroke(localCornerRadius == r ? Color.blue : Color.gray, lineWidth: 2)
                            .frame(width: 40, height: 36)
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .onAppear {
            // Inicializa desde el modelo al mostrar la vista
            localTextColor = settings.textColor.color
            localBackgroundColor = settings.backgroundColor.color
            localCornerRadius = settings.cornerRadius
        }
        // Sincroniza si settings cambia desde otro sitio
        .onChange(of: settings.textColor.color) { new in localTextColor = new }
        .onChange(of: settings.backgroundColor.color) { new in localBackgroundColor = new }
        .onChange(of: settings.cornerRadius) { new in localCornerRadius = new }
    }
}

