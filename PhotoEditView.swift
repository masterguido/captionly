import SwiftUI
import Speech
import Photos

struct PhotoEditView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(SettingsModel.self) var settings

    @State private var recognizedText: String = ""
    @State private var isRecording = false
    @State private var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    @State private var currentCountry: String = ""
    @StateObject private var locationReader = LocationReader()
    @State private var refreshID = UUID()
    private let audioEngine = AVAudioEngine()

    @State private var showReview = false
    @State private var isEditingText = false
    @State private var isReviewing = false

    let inputImage: UIImage

    var body: some View {
        let modo = settings.modeIndex
        ZStack {
            if modo == 2,
               let data = settings.imageData,
               let overlayImg = UIImage(data: data) {

                let combined = overlayImage(
                    base: inputImage,
                    overlay: overlayImg,
                    scale: settings.overlaySize.scale,
                    opacity: 0.3,
                    position: settings.overlayPosition
                )

                Image(uiImage: combined)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()

            } else {
                Image(uiImage: inputImage)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()

                overlayText()
                    .padding()
                    .id(refreshID)
            }
        }
        .onAppear {
            if settings.includeCountry { updateCountry() }
            procesarModo(modo)
        }
        .onChange(of: settings.includeCountry) { value in
            if value { updateCountry() } else { currentCountry = "" }
        }
        .onChange(of: modo) { nuevoModo in procesarModo(nuevoModo) }
        .onChange(of: currentCountry) { _ in refreshID = UUID() }
        .onDisappear { stopRecording() }

        // ── Botón detener grabación ──────────────────────────────────
        .overlay(alignment: .bottom) {
            if modo != 2 {
                if settings.useVoiceRecognition && isRecording {
                    Button {
                        stopRecording()
                        showReview = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "stop.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                            Text("photoeditview.stop")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(
                            Capsule()
                                .fill(Color(red: 0.9, green: 0.2, blue: 0.3))
                                .shadow(color: Color(red: 0.9, green: 0.2, blue: 0.3).opacity(0.5),
                                        radius: 12, x: 0, y: 6)
                        )
                    }
                    .padding(.bottom, 48)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }

        // ── Panel de revisión de voz ─────────────────────────────────
        .overlay {
            if showReview {
                VoiceReviewPanel(
                    recognizedText: $recognizedText,
                    isEditingText: $isEditingText,
                    onConfirm: {
                        saveFinalTextOverlay()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            showReview = false
                            dismiss()
                        }
                    },
                    onReRecord: {
                        recognizedText = ""
                        showReview = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                startRecording()
                            }
                    }
                )
            }
        }
    }

    // MARK: - Lógica original intacta

    private func saveFinalTextOverlay() {
        // Capturar el texto ANTES de modificar settings.
        // saveImage() lee settings.fixedText o settings.useVoiceRecognition
        // para obtener el texto — si cambiamos useVoiceRecognition a false
        // antes de pasarlo, y fixedText todavía no fue actualizado,
        // el guard !finalText.isEmpty aborta el guardado.
        let textToSave = recognizedText
        settings.useVoiceRecognition = false
        settings.fixedText = textToSave
        saveImage(text: textToSave)
    }

    private func updateCountry(completion: ((String?) -> Void)? = nil) {
        locationReader.readCountry { country in
            DispatchQueue.main.async {
                self.currentCountry = country ?? ""
                self.settings.currentCountry = country ?? ""
                completion?(country)
            }
        }
    }

    private func procesarModo(_ modo: Int) {
        switch modo {
        case 0:
            settings.useVoiceRecognition = true
            requestSpeechPermission()
            startRecording()
        case 1:
            settings.useVoiceRecognition = false
            stopRecording()
            if settings.includeCountry && currentCountry.isEmpty {
                updateCountry { _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { saveImage() }
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { saveImage() }
            }
        case 2:
            settings.useVoiceRecognition = false
            stopRecording()
            if let data = settings.imageData, let overlayImg = UIImage(data: data) {
                let final = overlayImage(
                    base: inputImage,
                    overlay: overlayImg,
                    scale: settings.overlaySize.scale,
                    opacity: settings.backgroundOpacity,
                    position: settings.overlayPosition
                )
                saveFinalImage(final)
                dismiss()
            }
        default:
            print("No hay caso")
        }
    }

    private func saveFinalImage(_ img: UIImage) {
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
    }

    private func overlayImage(
        base: UIImage,
        overlay: UIImage,
        scale: CGFloat = 0.30,
        opacity: CGFloat = 0.8,
        position: OverlayPosition
    ) -> UIImage {
        let baseSize = base.size
        let overlaySize = CGSize(width: baseSize.width * scale, height: baseSize.height * scale)
        UIGraphicsBeginImageContextWithOptions(baseSize, false, 1.0)
        base.draw(in: CGRect(origin: .zero, size: baseSize))
        let x: CGFloat
        let y: CGFloat
        switch position {
        case .topLeft:     x = 0;                                  y = 0
        case .topRight:    x = baseSize.width - overlaySize.width; y = 0
        case .center:      x = (baseSize.width - overlaySize.width) / 2; y = (baseSize.height - overlaySize.height) / 2
        case .bottomLeft:  x = 0;                                  y = baseSize.height - overlaySize.height
        case .bottomRight: x = baseSize.width - overlaySize.width; y = baseSize.height - overlaySize.height
        }
        overlay.draw(in: CGRect(x: x, y: y, width: overlaySize.width, height: overlaySize.height),
                     blendMode: .normal, alpha: opacity)
        let result = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return result ?? base
    }

    @ViewBuilder
    private func overlayText() -> some View {
        let text = settings.useVoiceRecognition ? recognizedText : settings.fixedText
        if !text.isEmpty {
            HStack(spacing: 10) {
                if let data = settings.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 80)
                        .cornerRadius(8)
                }
                VStack(spacing: 4) {
                    Text(text)
                        .font(.custom(settings.fontName, size: settings.fontSize.sizeValue))
                        .foregroundColor(settings.textColor.color)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: UIScreen.main.bounds.width * 0.5)
                    if settings.includeCountry || settings.includeDate {
                        Text(countryDateLine())
                            .font(.custom(settings.fontName, size: settings.fontSize.sizeValue * 0.7))
                            .foregroundColor(settings.textColor.color.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: UIScreen.main.bounds.width * 0.5)
                    }
                }
            }
            .padding()
            .background(settings.backgroundColor.color)
            .cornerRadius(settings.cornerRadius)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(for: settings.textPosition))
        }
    }

    private func alignment(for position: TextPosition) -> Alignment {
        switch position {
        case .top:    return .top
        case .center: return .center
        case .bottom: return .bottom
        case .left:   return .leading
        case .right:  return .trailing
        }
    }

    private func countryDateLine() -> String {
        var parts: [String] = []
        if settings.includeCountry, !currentCountry.isEmpty { parts.append(currentCountry) }
        if settings.includeDate {
            let df = DateFormatter()
            df.dateStyle = .medium
            parts.append(df.string(from: Date()))
        }
        return parts.joined(separator: " • ")
    }

    // MARK: - Reconocimiento de voz (lógica original intacta)

    private func requestSpeechPermission() {
        SFSpeechRecognizer.requestAuthorization { status in
            if status != .authorized { print("Permiso de voz no concedido") }
        }
    }

   
    func startRecording() {
        // Limpiar estado anterior completamente
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        
        // Recrear el reconocedor limpio
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
        
        recognizedText = ""
        isRecording = true

        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try? audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        self.recognitionRequest = request
        request.shouldReportPartialResults = true

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            isRecording = false
            return
        }

        let inputNode = audioEngine.inputNode

        recognitionTask = recognizer.recognitionTask(with: request) { result, error in
            if let result = result {
                self.recognizedText = result.bestTranscription.formattedString
                if result.isFinal {
                    self.recognizedText = result.bestTranscription.formattedString
                    self.isRecording = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        guard !self.recognizedText.trimmingCharacters(in: .whitespaces).isEmpty,
                              !self.showReview
                        else { return }
                        self.saveImage(text: self.recognizedText)
                    }
                    self.audioEngine.stop()
                    self.audioEngine.inputNode.removeTap(onBus: 0)
                    self.recognitionRequest?.endAudio()
                    self.recognitionTask?.cancel()
                    self.recognitionTask = nil
                }
            }
            if let error = error {
                let nsError = error as NSError
                let isCancelled = nsError.code == 301 || nsError.code == 216
                if !isCancelled {
                    print("❌ Error real de reconocimiento: \(error.localizedDescription)")
                    self.stopRecording()
                }
            }
        }

        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        try? audioEngine.start()

        // Timeout 10 segundos
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            if self.isRecording { self.stopRecording() }
        }
    }
    
    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        // Señalamos fin de audio al recognizer para que procese
        // lo que grabó — NO cancelamos el task aquí porque eso
        // dispara el closure con error, que llama stopRecording()
        // otra vez y borra el texto reconocido.
        recognitionRequest?.endAudio()
        // Mostrar revisión — el texto ya está en recognizedText
        DispatchQueue.main.async {
            self.showReview = true
        }
    }

    private func saveImage(text: String? = nil) {
        let finalText = text ?? (settings.useVoiceRecognition ? recognizedText : settings.fixedText)
        let secondLine = (settings.includeCountry || settings.includeDate) ? countryDateLine() : ""
        var priceText = finalText
        var locationText = secondLine

        if settings.activeTemplate == .realEstate {
            let parts = finalText.split(separator: "|").map { String($0) }
            if parts.count > 0 { priceText = parts[0] }
            if parts.count > 1 { locationText = parts[1] }
        }

        guard !finalText.isEmpty else { return }
        if settings.includeCountry && currentCountry.isEmpty {
            let sema = DispatchSemaphore(value: 0)
            var countryResult: String? = nil
            locationReader.readCountry { country in
                DispatchQueue.main.async { countryResult = country; sema.signal() }
            }
            let timeout = DispatchTime.now() + .seconds(3)
            if sema.wait(timeout: timeout) == .timedOut {
                print("DEBUG: timeout esperando country")
            } else {
                currentCountry = countryResult ?? ""
            }
        }
        
        //let combinedText = secondLine.isEmpty ? finalText : "\(finalText)\n\(secondLine)"
        let combinedText: String

        if settings.activeTemplate == .realEstate {
            combinedText = "\(priceText)\n\(locationText)"
        } else {
            combinedText = secondLine.isEmpty ? finalText : "\(finalText)\n\(secondLine)"
        }


        if settings.activeTemplate == .polaroid {
            let framedImage = applyTemplateFrame(inputImage, template: .polaroid, text: finalText)
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: framedImage)
            }) { success, error in
                DispatchQueue.main.async {
                    if success { dismiss() }
                    else if let error = error { print("❌ Error al guardar: \(error.localizedDescription)") }
                }
            }
            return
        }

        UIGraphicsBeginImageContextWithOptions(inputImage.size, false, 1.0)
        inputImage.draw(in: CGRect(origin: .zero, size: inputImage.size))
        let scale = inputImage.size.width / UIScreen.main.bounds.width
        let fontSize = settings.fontSize.sizeValue * scale
        //let fontMain = UIFont(name: settings.fontName, size: fontSize) ?? .systemFont(ofSize: fontSize, weight: .bold)
        //let fontSub  = UIFont(name: settings.fontName, size: fontSize * 0.7) ?? .systemFont(ofSize: fontSize * 0.7, weight: .regular)
        
        let isRealEstate = settings.activeTemplate == .realEstate

        let fontMain = UIFont(
            name: settings.fontName,
            size: isRealEstate ? fontSize * 1.3 : fontSize
        ) ?? .systemFont(ofSize: fontSize, weight: .bold)

        let fontSub  = UIFont(
            name: settings.fontName,
            size: fontSize * 0.7
        ) ?? .systemFont(ofSize: fontSize * 0.7, weight: .regular)

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        let attributedText = NSMutableAttributedString(
            //string: finalText + (secondLine.isEmpty ? "" : "\n" + secondLine),
            string: combinedText,
            attributes: [.font: fontMain, .foregroundColor: UIColor(settings.textColor.color), .paragraphStyle: paragraph]
        )
        /*if !secondLine.isEmpty {
            let range = (combinedText as NSString).range(of: locationText)
            attributedText.addAttributes([.font: fontSub, .foregroundColor: UIColor(settings.textColor.color).withAlphaComponent(0.8)], range: range)
        }*/
        let subLine = settings.activeTemplate == .realEstate ? locationText : secondLine

        if !subLine.isEmpty {
            let range = (combinedText as NSString).range(of: subLine)
            attributedText.addAttributes([
                .font: fontSub,
                .foregroundColor: UIColor(settings.textColor.color).withAlphaComponent(0.8)
            ], range: range)
        }

        let maxTextWidth = inputImage.size.width * 0.5
        let textBoundingRect = attributedText.boundingRect(
            with: CGSize(width: maxTextWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil
        )
        let padding: CGFloat = 20 * scale
        var textY: CGFloat = 0
        switch settings.textPosition {
        case .top:    textY = inputImage.size.height * 0.1
        case .center: textY = (inputImage.size.height - textBoundingRect.height) / 2
        case .bottom: textY = inputImage.size.height - textBoundingRect.height - inputImage.size.height * 0.1
        case .left, .right: textY = (inputImage.size.height - textBoundingRect.height) / 2
        }
        if settings.activeTemplate == .realEstate {
            textY = inputImage.size.height - textBoundingRect.height - 40 * scale
        }

        let textRect = CGRect(
            x: (inputImage.size.width - textBoundingRect.width) / 2,
            y: textY, width: textBoundingRect.width, height: textBoundingRect.height
        )
        let backgroundRect = textRect.insetBy(dx: -padding / 2, dy: -padding / 2)
        //UIColor(settings.backgroundColor.color).withAlphaComponent(settings.backgroundOpacity).setFill()
        if settings.activeTemplate == .realEstate {
            UIColor.black.withAlphaComponent(0.6).setFill()
        } else {
            UIColor(settings.backgroundColor.color)
                .withAlphaComponent(settings.backgroundOpacity)
                .setFill()
        }

        UIBezierPath(roundedRect: backgroundRect, cornerRadius: settings.cornerRadius * scale).fill()
        attributedText.draw(with: textRect, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        let finalImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        guard let image = finalImage else { return }
        let framedImage = applyTemplateFrame(image, template: settings.activeTemplate, text: finalText)
        //let framedImage = applyTemplateFrame(image, template: settings.activeTemplate)
        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.creationRequestForAsset(from: framedImage)
        }) { success, error in
            DispatchQueue.main.async {
                if success { dismiss() }
                else if let error = error { print("❌ Error al guardar: \(error.localizedDescription)") }
            }
        }
        
    }
}

// MARK: - VoiceReviewPanel

private struct VoiceReviewPanel: View {
    @Binding var recognizedText: String
    @Binding var isEditingText: Bool
    let onConfirm: () -> Void
    let onReRecord: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()
                .onTapGesture {
                    if isEditingText {
                        isEditingText = false
                    }
                }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 24) {

                    // Handle
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 36, height: 4)
                        .padding(.top, 14)

                    // Encabezado
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15))
                                .frame(width: 36, height: 36)
                            Image(systemName: isEditingText ? "pencil" : "waveform")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                        }
                        if isEditingText {
                            Text("photoeditview.edittext")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .tracking(-0.3)
                        } else {
                            Text("photoeditview.isok")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .tracking(-0.3)
                        }
                        /*Text(isEditingText ? "photoeditview.edittext" : "photoeditview.isok")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                            .tracking(-0.3)*/
                        Spacer()
                    }
                    .padding(.horizontal, 24)

                    // ── Área de texto ────────────────────────────────
                    if isEditingText {
                        // NativeTextEditor: UIViewRepresentable que garantiza
                        // que el texto inicial siempre aparezca.
                        // TextEditor de SwiftUI pierde el binding dentro de
                        // animaciones — UITextView no tiene ese problema.
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color(red: 1.0, green: 0.6, blue: 0.2).opacity(0.5), lineWidth: 1)
                                )
                            NativeTextEditor(text: $recognizedText)
                                .padding(8)
                                .frame(minHeight: 120, maxHeight: 180)
                        }
                        .padding(.horizontal, 20)

                        // Botón Listo
                        Button {
                            UIApplication.shared.sendAction(
                                #selector(UIResponder.resignFirstResponder),
                                to: nil, from: nil, for: nil
                            )
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                isEditingText = false
                            }
                        } label: {
                            Text("photoeditview.ready")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color(red: 1.0, green: 0.7, blue: 0.35))
                                .padding(.horizontal, 28)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.15))
                                        .overlay(
                                            Capsule()
                                                .stroke(Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.3), lineWidth: 0.5)
                                        )
                                )
                        }
                        .padding(.horizontal, 20)

                    } else {
                        // Vista previa del texto reconocido
                        ScrollView {
                            Text(recognizedText.isEmpty ? "photoeditview.unrecognizedtext" : recognizedText)
                                .font(.system(size: 17, weight: .light))
                                .foregroundStyle(recognizedText.isEmpty ? .white.opacity(0.3) : .white)
                                .multilineTextAlignment(.center)
                                .lineSpacing(4)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 8)
                        }
                        .frame(maxHeight: 140)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white.opacity(0.05))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                                )
                                .padding(.horizontal, 20)
                        )
                    }

                    // ── Botones de acción (solo en modo vista previa) ─
                    if !isEditingText {
                        VStack(spacing: 12) {
                            Button(action: onConfirm) {
                                HStack(spacing: 10) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("photoeditview.confirm")
                                        .font(.system(size: 16, weight: .semibold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 1.0, green: 0.55, blue: 0.05),
                                            Color(red: 0.95, green: 0.3, blue: 0.3),
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(
                                    color: Color(red: 1.0, green: 0.4, blue: 0.1).opacity(0.4),
                                    radius: 12, x: 0, y: 6
                                )
                            }
                            .padding(.horizontal, 20)

                            HStack(spacing: 12) {
                                SecondaryButton(icon: "mic.fill",  label: "photoeditview.rerecord", action: onReRecord)
                                SecondaryButton(icon: "pencil",    label: "photoeditview.edit") {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        isEditingText = true
                                    }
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
                        .overlay(
                            RoundedRectangle(cornerRadius: 32, style: .continuous)
                                .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                        )
                        .ignoresSafeArea(edges: .bottom)
                )
                .offset(y: appeared ? 0 : 60)
                .opacity(appeared ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                appeared = true
            }
        }
    }
}

// MARK: - SecondaryButton

private struct SecondaryButton: View {
    let icon: String
    let label: LocalizedStringKey
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                Text(label)
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.75))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.07))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    )
            )
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: pressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded   { _ in pressed = false }
        )
    }
}

