import SwiftUI

struct ContentView: View {
    @Environment(SettingsModel.self) var settings
    @State private var showingCamera = false
    @State private var showingBatchCamera = false
    @State private var showingLibrary = false
    @State private var showingSettings = false
    @State private var selectedImage: UIImage?
    @AppStorage("hasCompletedUsageSelection") private var hasCompletedUsageSelection = false
    @State private var showUsageSelection = false

    // Controla la animación de entrada
    @State private var appeared = false

    var body: some View {

        NavigationStack {
            ZStack {
                // ── Fondo ──────────────────────────────────────────────
                AppBackground()

                // ── Contenido principal ───────────────────────────────
                VStack(spacing: 0) {

                    // Header / Logo
                    VStack(spacing: 14) {
                        LogoView()
                        Text("SnapTag")
                            .font(.system(size: 36, weight: .bold, design: .serif))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.white, Color(white: 0.85)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .tracking(-0.5)
                    }
                    .padding(.top, 72)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 24)
                    .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.1), value: appeared)

                    Spacer().frame(height: 52)

                    // ── Cards de acción ────────────────────────────────
                    VStack(spacing: 14) {

                        
                        // Ajustes
                        ActionCard(
                            icon: "slider.horizontal.3",
                            title: "main.settings.title",
                            subtitle: "main.settings.subtitle"
                        ) {
                            showingSettings = true
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 32)
                        .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.51), value: appeared)
                        
                        
                        // Tomar foto con cámara
                        ActionCard(
                            icon: "camera.fill",
                            title: "main.takepicture.title",
                            subtitle: "main.takepicture.subtitle"
                        ) {
                            showingCamera = true
                        }

                        // Sesión de fotos (batch)
                        ActionCard(
                            icon: "camera.on.rectangle.fill",
                            title: "main.session.title",
                            subtitle: "main.session.subtitle"
                        ) {
                            showingBatchCamera = true
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 32)
                        .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.25), value: appeared)

                        // Elegir de la galería
                        ActionCard(
                            icon: "photo.on.rectangle.angled",
                            title: "main.gallery.title",
                            subtitle: "main.gallery.subtitle"
                        ) {
                            showingLibrary = true
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 32)
                        .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.38), value: appeared)

                    }
                    .padding(.horizontal, 24)

                    Spacer()

                    // Tagline
                    Text("main.caption")
                        .font(.system(size: 11, weight: .light))
                        .tracking(3)
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.2))
                        .padding(.bottom, 16)
                        .opacity(appeared ? 1 : 0)
                        .animation(.easeIn(duration: 0.8).delay(0.7), value: appeared)
                }
            }
            .ignoresSafeArea()
            .onAppear { appeared = true }
            .onAppear {
                    if !hasCompletedUsageSelection {
                        showUsageSelection = true
                    }
                }
            .fullScreenCover(isPresented: $showUsageSelection) {
                UsageSelectionView {
                    hasCompletedUsageSelection = true
                    showUsageSelection = false
                }
                .environment(settings)
                // luego muestra el OnboardingView existente
            }
            // ── Sheets (lógica original intacta) ──────────────────────
            .sheet(isPresented: $showingSettings) {
                SettingsView(settings: settings)
                    .environment(settings)
            }
            .sheet(isPresented: $showingCamera) {
                ImagePicker(image: $selectedImage, sourceType: .camera)
            }
            .sheet(isPresented: $showingBatchCamera) {
                BatchCameraView()
                    .environment(settings)
            }
            .sheet(isPresented: $showingLibrary) {
                ImagePicker(image: $selectedImage, sourceType: .photoLibrary)
            }

            // ── Navegación a PhotoEditView (lógica original intacta) ──
            .navigationDestination(isPresented: Binding(
                get: { selectedImage != nil },
                set: { if !$0 { selectedImage = nil } }
            )) {
                if let selectedUIImage = selectedImage {
                    PhotoEditView(inputImage: selectedUIImage)
                        .environment(settings)
                }
            }
        }
    }
}

// MARK: - Background

private struct AppBackground: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.09)
                .ignoresSafeArea()

            // Glow cálido — arriba izquierda
            EllipticalGradient(
                colors: [Color(red: 1.0, green: 0.6, blue: 0.1).opacity(0.18), .clear],
                center: .topLeading
            )
            .ignoresSafeArea()
            .scaleEffect(animate ? 1.08 : 1.0)
            .animation(.easeInOut(duration: 5).repeatForever(autoreverses: true), value: animate)

            // Glow coral — abajo derecha
            EllipticalGradient(
                colors: [Color(red: 1.0, green: 0.3, blue: 0.45).opacity(0.13), .clear],
                center: .bottomTrailing
            )
            .ignoresSafeArea()
            .scaleEffect(animate ? 1.0 : 1.1)
            .animation(.easeInOut(duration: 6).repeatForever(autoreverses: true), value: animate)

            // Glow azul — centro
            RadialGradient(
                colors: [Color(red: 0.2, green: 0.5, blue: 1.0).opacity(0.1), .clear],
                center: .init(x: 0.5, y: 0.6),
                startRadius: 0,
                endRadius: 300
            )
            .ignoresSafeArea()
        }
        .onAppear { animate = true }
    }
}

// MARK: - Logo animado

private struct LogoView: View {
    @State private var rotation = 0.0

    var body: some View {
        ZStack {
            // Anillo giratorio con gradiente angular
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    AngularGradient(
                        colors: [
                            Color(red: 1.0, green: 0.6, blue: 0.1),
                            Color(red: 1.0, green: 0.3, blue: 0.5),
                            Color(red: 0.4, green: 0.5, blue: 1.0),
                            Color(red: 1.0, green: 0.6, blue: 0.1),
                        ],
                        center: .center
                    )
                )
                .frame(width: 84, height: 84)
                .rotationEffect(.degrees(rotation))
                .blur(radius: 1)

            // Fondo interior
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.08, green: 0.08, blue: 0.14))
                .frame(width: 80, height: 80)

            // Ícono
            Image(systemName: "camera.aperture")
                .font(.system(size: 32, weight: .thin))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.75, blue: 0.4),
                            Color(red: 1.0, green: 0.4, blue: 0.55),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .onAppear {
            withAnimation(.linear(duration: 12).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

// MARK: - ActionCard (formato uniforme para todas las cards)

private struct ActionCard: View {
    let icon: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 18) {
                // Ícono
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 52, height: 52)

                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.75, blue: 0.4),
                                    Color(red: 1.0, green: 0.4, blue: 0.55),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }

                // Texto
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.09), lineWidth: 0.5)
            )
            .shadow(
                color: Color.black.opacity(isPressed ? 0.15 : 0.3),
                radius: isPressed ? 4 : 16, x: 0, y: isPressed ? 2 : 8
            )
            .scaleEffect(isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isPressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded   { _ in isPressed = false }
        )
    }
}

// MARK: - Preview

#Preview {
    ContentView()
        .environment(SettingsModel())
}

