import SwiftUI
import AVFoundation
import Photos
import Speech

// MARK: - Flujo
// 1. Pantalla inicial: muestra el caption que se va a usar
//    - Si modo == Voice: botón "Grabar caption" → graba → panel revisión/edición
//    - Si modo == Texto fijo: muestra el texto y botón "Empezar sesión"
// 2. Pantalla de sesión: grid de fotos + botón cámara + botón "Guardar todo (N)"
// 3. Procesamiento con barra de progreso
// 4. Confirmación final

struct BatchCameraView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(SettingsModel.self) var settings
    @StateObject private var locationReader = LocationReader()
    // ── Estados del flujo ────────────────────────────────────────────
    enum FlowStep { case captionSetup, shooting, processing, done }
    @State private var step: FlowStep = .captionSetup

    // Caption final confirmado para esta sesión
    @State private var sessionCaption: String = ""

    // Fotos capturadas
    @State private var capturedImages: [UIImage] = []

    // Procesamiento
    @State private var processingProgress: Int = 0

    // Animación entrada
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.09).ignoresSafeArea()
            EllipticalGradient(
                colors: [Color(red: 1.0, green: 0.6, blue: 0.1).opacity(0.12), .clear],
                center: .topLeading
            ).ignoresSafeArea()

            switch step {
            case .captionSetup:
                CaptionSetupView(
                    settings: settings,
                    sessionCaption: $sessionCaption,
                    onConfirmed: {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            step = .shooting
                        }
                    },
                    onDismiss: { dismiss() }
                )
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

            case .shooting:
                LiveCameraView(
                    capturedImages: $capturedImages,
                    sessionCaption: sessionCaption,
                    onSaveAll: {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            step = .processing
                        }
                        applyAndSaveAll()
                    },
                    onBack: {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            step = .captionSetup
                        }
                    }
                )
                .ignoresSafeArea()
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

            case .processing:
                ProcessingOverlay(
                    current: processingProgress,
                    total: capturedImages.count
                )
                .transition(.opacity)

            case .done:
                DoneOverlay { dismiss() }
                    .transition(.opacity)
            }
        }
        .onAppear { appeared = true
            guard settings.includeCountry else { return }
            locationReader.readCountry { country in
                DispatchQueue.main.async {
                    settings.currentCountry = country ?? ""
                }
            }
        }
       
    }

    // MARK: - Aplicar caption a todas y guardar

    private func applyAndSaveAll() {
        let imagesToProcess = capturedImages
        let currentSettings = settings
        processingProgress = 0
        // Construir caption completo
        var parts: [String] = [sessionCaption].filter { !$0.isEmpty }
        if settings.includeDate {
            let f = DateFormatter()
            f.dateStyle = .medium
            f.timeStyle = .none
            parts.append(f.string(from: Date()))
        }
        if settings.includeCountry && !settings.currentCountry.isEmpty {
            parts.append(settings.currentCountry)
        }
        let captionText = parts.joined(separator: "\n")

        processingProgress = 0
        
        Task {
            for (i, image) in imagesToProcess.enumerated() {
                let captioned = await Task.detached(priority: .userInitiated) {
                    applyCaptionToImage(image, text: captionText, settings: currentSettings)
                }.value

                await withCheckedContinuation { continuation in
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAsset(from: captioned)
                    }) { _, _ in continuation.resume() }
                }

                await MainActor.run {
                    processingProgress = i + 1
                }

                try? await Task.sleep(nanoseconds: 80_000_000)
            }

            await MainActor.run {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                    step = .done
                }
            }
        }
    }

    private func applyCaptionToImage(_ image: UIImage, text: String, settings: SettingsModel) -> UIImage {
        let size = image.size

        // Modo imagen overlay (modeIndex == 2)
        if settings.modeIndex == 2,
           let data = settings.imageData,
           let overlayImg = UIImage(data: data) {
            let overlaySize = CGSize(width: size.width * settings.overlaySize.scale,
                                     height: size.height * settings.overlaySize.scale)
            UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
            image.draw(in: CGRect(origin: .zero, size: size))
            let pos = settings.overlayPosition
            let x: CGFloat
            let y: CGFloat
            switch pos {
            case .topLeft:     x = 0;                                   y = 0
            case .topRight:    x = size.width - overlaySize.width;      y = 0
            case .center:      x = (size.width - overlaySize.width) / 2; y = (size.height - overlaySize.height) / 2
            case .bottomLeft:  x = 0;                                   y = size.height - overlaySize.height
            case .bottomRight: x = size.width - overlaySize.width;      y = size.height - overlaySize.height
            }
            overlayImg.draw(in: CGRect(x: x, y: y, width: overlaySize.width, height: overlaySize.height),
                            blendMode: .normal, alpha: settings.backgroundOpacity)
            let result = UIGraphicsGetImageFromCurrentImageContext()
            UIGraphicsEndImageContext()
            return result ?? image
        }

        // Modo texto (voz o texto fijo)
        guard !text.isEmpty else { return image }
        guard settings.activeTemplate != .polaroid else {
            return applyTemplateFrame(image, template: .polaroid, text: text)
        }
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: size))

        let scale = size.width / UIScreen.main.bounds.width
        let fontSize = settings.fontSize.sizeValue * scale
        let font = UIFont(name: settings.fontName, size: fontSize) ?? .systemFont(ofSize: fontSize, weight: .bold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor(settings.textColor.color),
            .paragraphStyle: paragraph
        ]
        let maxWidth = size.width * 0.8
        let boundingRect = (text as NSString).boundingRect(
            with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs, context: nil
        )
        let padding: CGFloat = 20 * scale
        let textY: CGFloat
        switch settings.textPosition {
        case .top:          textY = size.height * 0.08
        case .center:       textY = (size.height - boundingRect.height) / 2
        case .bottom:       textY = size.height - boundingRect.height - size.height * 0.08
        case .left, .right: textY = (size.height - boundingRect.height) / 2
        }
        let textRect = CGRect(
            x: (size.width - boundingRect.width) / 2,
            y: textY, width: boundingRect.width, height: boundingRect.height
        )
        let bgRect = textRect.insetBy(dx: -padding / 2, dy: -padding / 2)
        UIColor(settings.backgroundColor.color)
            .withAlphaComponent(settings.backgroundOpacity)
            .setFill()
        UIBezierPath(roundedRect: bgRect, cornerRadius: settings.cornerRadius * scale).fill()
        (text as NSString).draw(
            with: textRect,
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs, context: nil
        )
        /*let result = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return result ?? image
         */
        let result = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        let framed = applyTemplateFrame(result ?? image, template: settings.activeTemplate, text: text)
        //let framed = applyTemplateFrame(result ?? image, template: settings.activeTemplate)
        return framed
    }
}
    
// MARK: - Step 1: CaptionSetupView

private struct CaptionSetupView: View {
    let settings: SettingsModel
    @Binding var sessionCaption: String
    let onConfirmed: () -> Void
    let onDismiss: () -> Void

    // Voice
    @State private var isRecording = false
    @State private var recognizedText: String = ""
    @State private var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    // Review panel
    @State private var showReview = false
    @State private var isEditingCaption = false

    // Animación
    @State private var appeared = false

    var isVoiceMode: Bool { settings.modeIndex == 0 }

    var body: some View {
        VStack(spacing: 0) {

            // Barra superior
            HStack {
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Color.white.opacity(0.5), Color.white.opacity(0.1))
                        .symbolRenderingMode(.palette)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 32)

            Spacer()

            // Ícono
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.2), .clear],
                            center: .center, startRadius: 20, endRadius: 70
                        )
                    )
                    .frame(width: 140, height: 140)
                Circle()
                    .stroke(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.25), lineWidth: 1)
                    .frame(width: 100, height: 100)
                ZStack {
                    Circle()
                        .fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15))
                        .frame(width: 80, height: 80)
                    Image(systemName: isVoiceMode ? "mic.fill" : "text.quote")
                        .font(.system(size: 30, weight: .thin))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 1.0, green: 0.75, blue: 0.4), Color(red: 1.0, green: 0.4, blue: 0.55)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.8)
            .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1), value: appeared)

            Spacer().frame(height: 28)

            // Título y descripción
            VStack(spacing: 10) {
                Text("photosession.title")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .tracking(-0.5)

                Text(isVoiceMode
                     ? "photosession.subtitle"
                     : "photosession.subtitle2")
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 12)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.2), value: appeared)

            Spacer().frame(height: 32)

            // Preview del caption (texto fijo o lo que se grabó)
            if !isVoiceMode || !sessionCaption.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "text.quote")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                    if isVoiceMode {
                        Text(sessionCaption)
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    } else {
                        if settings.fixedText.isEmpty {
                            Text("photosession.notext")
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        } else {
                            Text(settings.fixedText)
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }


                        
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.09), lineWidth: 0.5)
                        )
                )
                .padding(.horizontal, 24)
                .opacity(appeared ? 1 : 0)
                .animation(.easeIn(duration: 0.4).delay(0.3), value: appeared)
            }

            Spacer()

            // Botones
            VStack(spacing: 12) {
                if isVoiceMode {
                    if isRecording {
                        // Botón detener
                        Button {
                            stopRecording()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "stop.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("photosession.stoprecordcaption")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 17)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0.9, green: 0.2, blue: 0.3))
                                    .shadow(color: Color(red: 0.9, green: 0.2, blue: 0.3).opacity(0.4), radius: 12, x: 0, y: 6)
                            )
                        }
                        .transition(.scale.combined(with: .opacity))

                    } else if sessionCaption.isEmpty {
                        // Botón grabar
                        BatchPrimaryButton(icon: "mic.fill", label: "photosession.recordcaption") {
                            startRecording()
                        }
                    } else {
                        // Caption listo — continuar o regrabar
                        BatchPrimaryButton(icon: "arrow.right", label: "photosession.startsession") {
                            onConfirmed()
                        }
                        BatchSecondaryButton(icon: "mic.fill", label: "photoeditview.rerecord") {
                            sessionCaption = ""
                            recognizedText = ""
                            startRecording()
                        }
                    }
                } else {
                    // Texto fijo — directo a la sesión
                    BatchPrimaryButton(icon: "camera.fill", label: "photosession.startsession") {
                        sessionCaption = settings.fixedText
                        onConfirmed()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 52)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isRecording)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: sessionCaption)
        }
        .onAppear { appeared = true }
        // Panel de revisión de voz (reutiliza el mismo patrón que PhotoEditView)
        .overlay {
            if showReview {
                BatchVoiceReviewPanel(
                    recognizedText: $recognizedText,
                    isEditing: $isEditingCaption,
                    onConfirm: {
                        sessionCaption = recognizedText
                        showReview = false
                    },
                    onReRecord: {
                        recognizedText = ""
                        showReview = false
                        startRecording()
                    }
                )
            }
        }
    }

    // MARK: - Voice recording

    private func startRecording() {
        recognizedText = ""
        isRecording = true

        recognitionTask?.cancel()
        recognitionTask = nil

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try? session.setActive(true, options: .notifyOthersOnDeactivation)

        SFSpeechRecognizer.requestAuthorization { _ in }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        guard let recognizer = speechRecognizer, recognizer.isAvailable else { return }

        recognitionTask = recognizer.recognitionTask(with: request) { result, error in
            if let result = result {
                self.recognizedText = result.bestTranscription.formattedString
            }
            if let error = error {
                let code = (error as NSError).code
                if code != 301 && code != 216 {
                    print("❌ Voice error: \(error.localizedDescription)")
                    self.stopRecording()
                }
            }
        }

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        try? audioEngine.start()

        // Timeout 30s
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
            if self.isRecording { self.stopRecording() }
        }
    }

    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        DispatchQueue.main.async { self.showReview = true }
    }
}

// MARK: - Step 2: LiveCameraView

fileprivate protocol LiveCameraCoordinator: AnyObject {
    func didCapture(_ image: UIImage)
    func removeImage(at index: Int)
}
// Cámara siempre activa. Cada tap en el botón captura y agrega al array.
// Sin preview ni confirmación — flujo continuo hasta "Listo".

fileprivate struct LiveCameraView: UIViewControllerRepresentable {
    @Binding var capturedImages: [UIImage]
    let sessionCaption: String
    let onSaveAll: () -> Void
    let onBack: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> LiveCameraVC {
        let vc = LiveCameraVC()
        vc.coordinator = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: LiveCameraVC, context: Context) {
        vc.updateCount(capturedImages.count)
        vc.sessionCaption = sessionCaption
        vc.onSaveAll = onSaveAll
        vc.onBack = onBack
    }

    class Coordinator: LiveCameraCoordinator {
        var parent: LiveCameraView
        init(_ parent: LiveCameraView) { self.parent = parent }
        func didCapture(_ image: UIImage) {
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    self.parent.capturedImages.append(image)
                }
            }
        }
        func removeImage(at index: Int) {
            DispatchQueue.main.async {
                guard index < self.parent.capturedImages.count else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    self.parent.capturedImages.remove(at: index)
                }
            }
        }
    }
}

// MARK: - LiveCameraVC

fileprivate final class LiveCameraVC: UIViewController {
    weak var coordinator: LiveCameraCoordinator?
    var sessionCaption: String = ""
    var onSaveAll: (() -> Void)?
    var onBack: (() -> Void)?

    private let session = AVCaptureSession()
    private var photoOutput = AVCapturePhotoOutput()
    private var previewLayer: AVCaptureVideoPreviewLayer!

    // UI
    private let shutterBtn = UIButton()
    private let doneBtn    = UIButton()
    private let backBtn    = UIButton()
    private let countBadge = UILabel()
    private let captionLabel = UILabel()
    private let thumbsScroll = UIScrollView()
    private var thumbViews: [UIImageView] = []
    private var flashView: UIView!

    private var photoCount = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
        setupUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        DispatchQueue.global(qos: .userInitiated).async { self.session.stopRunning() }
    }

    // MARK: - Camera setup

    private func setupCamera() {
        session.sessionPreset = .photo
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input),
              session.canAddOutput(photoOutput) else { return }
        session.addInput(input)
        session.addOutput(photoOutput)

        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(previewLayer, at: 0)

        DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    // MARK: - UI setup

    private func setupUI() {
        let safeTop    = UIApplication.shared.windows.first?.safeAreaInsets.top ?? 44
        let safeBottom = UIApplication.shared.windows.first?.safeAreaInsets.bottom ?? 34

        // Flash overlay
        flashView = UIView(frame: view.bounds)
        flashView.backgroundColor = .white
        flashView.alpha = 0
        view.addSubview(flashView)

        // Caption badge (top center)
        captionLabel.font = UIFont.systemFont(ofSize: 12, weight: .regular)
        captionLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        captionLabel.textAlignment = .center
        captionLabel.numberOfLines = 1
        captionLabel.lineBreakMode = .byTruncatingTail
        captionLabel.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        captionLabel.layer.cornerRadius = 10
        captionLabel.layer.masksToBounds = true
        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(captionLabel)
        NSLayoutConstraint.activate([
            captionLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: safeTop + 12),
            captionLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            captionLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.7),
            captionLabel.heightAnchor.constraint(equalToConstant: 28)
        ])

        // Back button (top left)
        var backConfig = UIButton.Configuration.plain()
        backConfig.image = UIImage(systemName: "chevron.left.circle.fill",
                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 26))
        backConfig.baseForegroundColor = UIColor.white.withAlphaComponent(0.6)
        backBtn.configuration = backConfig
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        view.addSubview(backBtn)
        NSLayoutConstraint.activate([
            backBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            backBtn.centerYAnchor.constraint(equalTo: captionLabel.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 44),
            backBtn.heightAnchor.constraint(equalToConstant: 44)
        ])

        // Count badge (top right)
        countBadge.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        countBadge.textColor = UIColor(red: 1.0, green: 0.75, blue: 0.4, alpha: 1)
        countBadge.textAlignment = .center
        countBadge.backgroundColor = UIColor(red: 1.0, green: 0.55, blue: 0.1, alpha: 0.2)
        countBadge.layer.cornerRadius = 14
        countBadge.layer.masksToBounds = true
        countBadge.isHidden = true
        countBadge.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(countBadge)
        NSLayoutConstraint.activate([
            countBadge.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            countBadge.centerYAnchor.constraint(equalTo: captionLabel.centerYAnchor),
            countBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 56),
            countBadge.heightAnchor.constraint(equalToConstant: 28)
        ])

        // Thumbnails strip (above shutter)
        thumbsScroll.showsHorizontalScrollIndicator = false
        thumbsScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(thumbsScroll)
        NSLayoutConstraint.activate([
            thumbsScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            thumbsScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            thumbsScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -(safeBottom + 130)),
            thumbsScroll.heightAnchor.constraint(equalToConstant: 72)
        ])

        // Shutter button (bottom center)
        shutterBtn.translatesAutoresizingMaskIntoConstraints = false
        shutterBtn.addTarget(self, action: #selector(shutterTapped), for: .touchUpInside)
        view.addSubview(shutterBtn)
        NSLayoutConstraint.activate([
            shutterBtn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutterBtn.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -(safeBottom + 24)),
            shutterBtn.widthAnchor.constraint(equalToConstant: 80),
            shutterBtn.heightAnchor.constraint(equalToConstant: 80)
        ])
        styleShutterButton()

        // Done button (bottom right)
        doneBtn.translatesAutoresizingMaskIntoConstraints = false
        doneBtn.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)
        doneBtn.alpha = 0
        view.addSubview(doneBtn)
        NSLayoutConstraint.activate([
            doneBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            doneBtn.centerYAnchor.constraint(equalTo: shutterBtn.centerYAnchor),
            doneBtn.widthAnchor.constraint(equalToConstant: 64),
            doneBtn.heightAnchor.constraint(equalToConstant: 40)
        ])
        styleDoneButton()
    }

    private func styleShutterButton() {
        shutterBtn.layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        // Outer ring
        let ring = CALayer()
        ring.frame = CGRect(x: 3, y: 3, width: 74, height: 74)
        ring.cornerRadius = 37
        ring.borderWidth = 3
        ring.borderColor = UIColor.white.withAlphaComponent(0.9).cgColor
        shutterBtn.layer.addSublayer(ring)
        // Inner circle
        let inner = CALayer()
        inner.frame = CGRect(x: 10, y: 10, width: 60, height: 60)
        inner.cornerRadius = 30
        inner.backgroundColor = UIColor.white.cgColor
        shutterBtn.layer.addSublayer(inner)
    }

    private func styleDoneButton() {
        doneBtn.setTitle(NSLocalizedString("photosession.ready", comment: ""), for: .normal)
        doneBtn.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        doneBtn.setTitleColor(.white, for: .normal)
        doneBtn.backgroundColor = UIColor(red: 1.0, green: 0.55, blue: 0.05, alpha: 0.9)
        doneBtn.layer.cornerRadius = 20
    }

    // MARK: - Actions

    @objc private func shutterTapped() {
        // Haptic
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        // Flash
        UIView.animate(withDuration: 0.05, animations: { self.flashView.alpha = 0.7 }) { _ in
            UIView.animate(withDuration: 0.25) { self.flashView.alpha = 0 }
        }
        // Scale animation on shutter
        UIView.animate(withDuration: 0.08, animations: {
            self.shutterBtn.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        }) { _ in
            UIView.animate(withDuration: 0.15, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 8, options: []) {
                self.shutterBtn.transform = .identity
            } completion: { _ in }
        }
        let settings = AVCapturePhotoSettings()
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    @objc private func doneTapped() {
        onSaveAll?()
    }

    @objc private func backTapped() {
        onBack?()
    }

    // MARK: - Update from SwiftUI

    func updateCount(_ count: Int) {
        photoCount = count
        DispatchQueue.main.async {
            self.captionLabel.text = "  \(self.sessionCaption.isEmpty ? "Sin caption" : self.sessionCaption)  "
            if count == 0 {
                self.countBadge.isHidden = true
                self.doneBtn.alpha = 0
            } else {
                self.countBadge.isHidden = false
                self.countBadge.text = "  \(count) foto\(count == 1 ? "" : "s")  "
                UIView.animate(withDuration: 0.3) { self.doneBtn.alpha = 1 }
            }
        }
    }

    // MARK: - Thumbnail strip

    private func addThumb(_ image: UIImage) {
        let size: CGFloat = 60
        let margin: CGFloat = 6
        let x = CGFloat(thumbViews.count) * (size + margin) + margin

        let container = UIView(frame: CGRect(x: x, y: 6, width: size, height: size))
        container.layer.cornerRadius = 8
        container.clipsToBounds = true

        let iv = UIImageView(frame: container.bounds)
        iv.contentMode = .scaleAspectFill
        iv.image = image
        container.addSubview(iv)

        // Tap to remove
        let idx = thumbViews.count
        let tap = UITapGestureRecognizer(target: self, action: #selector(thumbTapped(_:)))
        container.addGestureRecognizer(tap)
        container.tag = idx

        thumbsScroll.addSubview(container)
        thumbViews.append(iv)

        let totalWidth = CGFloat(thumbViews.count) * (size + margin) + margin
        thumbsScroll.contentSize = CGSize(width: totalWidth, height: 72)

        // Scroll to end
        DispatchQueue.main.async {
            let offset = max(0, totalWidth - self.thumbsScroll.bounds.width)
            self.thumbsScroll.setContentOffset(CGPoint(x: offset, y: 0), animated: true)
        }
    }

    @objc private func thumbTapped(_ gesture: UITapGestureRecognizer) {
        guard let container = gesture.view else { return }
        let index = container.tag
        // Remove from strip
        UIView.animate(withDuration: 0.2, animations: {
            container.transform = CGAffineTransform(scaleX: 0.01, y: 0.01)
            container.alpha = 0
        }) { _ in
            container.removeFromSuperview()
            self.rebuildThumbStrip()
        }
        coordinator?.removeImage(at: index)
    }

    private func rebuildThumbStrip() {
        thumbsScroll.subviews.forEach { $0.removeFromSuperview() }
        thumbViews.removeAll()
        // Will be rebuilt on next captures — for simplicity we just clear
        // The images still exist in capturedImages, strip resets
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension LiveCameraVC: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else { return }

        coordinator?.didCapture(image)
        DispatchQueue.main.async { self.addThumb(image) }
    }
}


// MARK: - Voice Review Panel (batch)

private struct BatchVoiceReviewPanel: View {
    @Binding var recognizedText: String
    @Binding var isEditing: Bool
    let onConfirm: () -> Void
    let onReRecord: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()
                VStack(spacing: 24) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 36, height: 4)
                        .padding(.top, 14)

                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15))
                                .frame(width: 36, height: 36)
                            Image(systemName: isEditing ? "pencil" : "waveform")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                        }
                        Text(isEditing ? "photosession.editcaption" : "photosession.isok")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 24)

                    if isEditing {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color(red: 1.0, green: 0.6, blue: 0.2).opacity(0.5), lineWidth: 1)
                                )
                            NativeTextEditor(text: $recognizedText)
                                .padding(8)
                                .frame(minHeight: 100, maxHeight: 160)
                        }
                        .padding(.horizontal, 20)

                        Button {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { isEditing = false }
                        } label: {
                            Text("photosession.ready")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                                .padding(.horizontal, 28).padding(.vertical, 10)
                                .background(Capsule().fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15))
                                    .overlay(Capsule().stroke(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.3), lineWidth: 0.5)))
                        }
                        .padding(.horizontal, 20)

                    } else {
                        ScrollView {
                            Text(recognizedText.isEmpty ? "Sin texto reconocido" : recognizedText)
                                .font(.system(size: 17, weight: .light))
                                .foregroundStyle(recognizedText.isEmpty ? .white.opacity(0.3) : .white)
                                .multilineTextAlignment(.center)
                                .lineSpacing(4)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 8)
                        }
                        .frame(maxHeight: 120)
                        .padding(.horizontal, 20).padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white.opacity(0.05))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 0.5))
                                .padding(.horizontal, 20)
                        )

                        VStack(spacing: 12) {
                            Button(action: onConfirm) {
                                HStack(spacing: 10) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("photosession.usethiscaption")
                                        .font(.system(size: 16, weight: .semibold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(LinearGradient(
                                    colors: [Color(red: 1.0, green: 0.55, blue: 0.05), Color(red: 0.95, green: 0.3, blue: 0.3)],
                                    startPoint: .leading, endPoint: .trailing
                                ))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: Color(red: 1.0, green: 0.4, blue: 0.1).opacity(0.4), radius: 12, x: 0, y: 6)
                            }
                            .padding(.horizontal, 20)

                            HStack(spacing: 12) {
                                BatchSecondaryButton(icon: "mic.fill", label: "photoeditview.rerecord", action: onReRecord)
                                BatchSecondaryButton(icon: "pencil", label: "photosession.edit") {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { isEditing = true }
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                    }

                    Spacer().frame(height: 8)
                }
                .background(
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(Color(red: 0.07, green: 0.07, blue: 0.13))
                        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.5))
                        .ignoresSafeArea(edges: .bottom)
                )
                .offset(y: appeared ? 0 : 60)
                .opacity(appeared ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { appeared = true }
        }
    }
}

// MARK: - ProcessingOverlay

private struct ProcessingOverlay: View {
    let current: Int
    let total: Int
    var progress: Double { total > 0 ? Double(current) / Double(total) : 0 }

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 24) {
                ZStack {
                    Circle().fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15)).frame(width: 80, height: 80)
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 32, weight: .thin))
                        .foregroundStyle(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.75, blue: 0.4), Color(red: 1.0, green: 0.4, blue: 0.55)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                }
                VStack(spacing: 8) {
                    Text("photosession.applyingcaption")
                        .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                    Text(String(format: NSLocalizedString("photosession.of", comment: ""), current, total))
                        .font(.system(size: 13, weight: .light, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.1)).frame(height: 6)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(LinearGradient(
                                colors: [Color(red: 1.0, green: 0.55, blue: 0.05), Color(red: 0.95, green: 0.3, blue: 0.3)],
                                startPoint: .leading, endPoint: .trailing
                            ))
                            .frame(width: geo.size.width * progress, height: 6)
                            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
                    }
                }
                .frame(height: 6).padding(.horizontal, 8)
            }
            .padding(36)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 0.07, green: 0.07, blue: 0.13))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5))
            )
            .padding(.horizontal, 48)
        }
    }
}

// MARK: - DoneOverlay

private struct DoneOverlay: View {
    let onDismiss: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 20) {
                ZStack {
                    Circle().fill(Color(red: 0.2, green: 0.8, blue: 0.5).opacity(0.15)).frame(width: 80, height: 80)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Color(red: 0.3, green: 0.9, blue: 0.55))
                }
                .scaleEffect(appeared ? 1 : 0.5).opacity(appeared ? 1 : 0)
                .animation(.spring(response: 0.5, dampingFraction: 0.65), value: appeared)

                VStack(spacing: 6) {
                    Text("photosession.captionready").font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                    Text("photosession.captionreadysubtitle")
                        .font(.system(size: 14, weight: .light)).foregroundStyle(.white.opacity(0.5))
                        .multilineTextAlignment(.center).lineSpacing(3)
                }
                .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 10)
                .animation(.easeOut(duration: 0.4).delay(0.15), value: appeared)

                Button(action: onDismiss) {
                    Text("photosession.returntomain")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.55, blue: 0.05), Color(red: 0.95, green: 0.3, blue: 0.3)],
                            startPoint: .leading, endPoint: .trailing
                        ))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color(red: 1.0, green: 0.4, blue: 0.1).opacity(0.4), radius: 12, x: 0, y: 6)
                }
                .opacity(appeared ? 1 : 0).animation(.easeOut(duration: 0.4).delay(0.25), value: appeared)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 0.07, green: 0.07, blue: 0.13))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5))
            )
            .padding(.horizontal, 40)
        }
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { appeared = true } }
    }
}

// MARK: - Shared button components

private struct BatchPrimaryButton: View {
    enum Style { case primary, secondary }
    let icon: String
    let label: LocalizedStringKey
    var style: Style = .primary
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(label).font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(batchButtonBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(style == .secondary ? 0.1 : 0), lineWidth: 0.5))
            .shadow(color: style == .primary ? Color(red: 1.0, green: 0.4, blue: 0.1).opacity(0.4) : .clear,
                    radius: 16, x: 0, y: 8)
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: pressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in pressed = true }
            .onEnded { _ in pressed = false })
    }

    @ViewBuilder
    private var batchButtonBackground: some View {
        if style == .primary {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.55, blue: 0.05), Color(red: 0.95, green: 0.3, blue: 0.3)],
                startPoint: .leading, endPoint: .trailing
            )
        } else {
            Color.white.opacity(0.08)
        }
    }
}

private struct BatchSecondaryButton: View {
    let icon: String
    let label: LocalizedStringKey
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .medium))
                Text(label).font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.75))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.1), lineWidth: 0.5)))
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: pressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in pressed = true }
            .onEnded { _ in pressed = false })
    }
}

