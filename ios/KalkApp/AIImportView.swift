import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import KalkCore

/// Fotó / utasítás → AI-tervezet → átnézés → szalag.
struct AIImportView: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var instruction = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var showCamera = false
    @State private var showFileImporter = false
    @State private var draft: AIDraft?

    private var hu: Bool { vm.language == .hu }

    var body: some View {
        let p = vm.palette
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(p)

                if !vm.hasAIKey {
                    keyMissing(p)
                } else if let draft {
                    review(p, draft: draft)
                } else if vm.aiBusy {
                    working(p)
                } else {
                    input(p)
                }
            }
            .padding(20)
        }
        .background(p.background.ignoresSafeArea())
        .onAppear {
            if instruction.isEmpty { instruction = vm.aiPrefillInstruction }
            vm.aiPrefillInstruction = ""
            vm.aiError = nil
            // utasítással nyitva (gyors listából) azonnal fut
            if !instruction.isEmpty && vm.hasAIKey { run() }
        }
        .onChange(of: vm.aiDraft?.lines.count) { _, _ in
            if let d = vm.aiDraft { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { draft = d } }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    withAnimation(.snappy) { imageData = data }
                }
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { withAnimation(.snappy) { imageData = data } }
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                imageData = data
            }
            .ignoresSafeArea()
        }
        #endif
        #if os(macOS)
        .frame(minWidth: 320, idealWidth: 360, maxWidth: 380, minHeight: 600)
        #endif
    }

    // MARK: - Részek

    private func header(_ p: ThemePalette) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(p.accent)
                .symbolEffect(.pulse, isActive: vm.aiBusy)
            Text(hu ? "AI beolvasás" : "AI import")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(p.ink)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(p.inkSecondary)
                    .frame(width: 30, height: 30)
                    .background(p.surface, in: Circle())
            }
            .buttonStyle(PressStyle(scale: 0.9))
            .keyboardShortcut(.cancelAction)
        }
    }

    private func keyMissing(_ p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(hu ? "Ehhez a saját Anthropic API-kulcsod kell." : "This needs your own Anthropic API key.")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.ink)
            Text(hu
                 ? "Kulcsot a console.anthropic.com oldalon kérhetsz. Utána: Beállítások → AI → kulcs beillesztése. A kulcs csak ezen az eszközön, a kulcstartóban tárolódik."
                 : "Get a key at console.anthropic.com, then paste it under Settings → AI. It stays in this device's keychain.")
                .font(.system(size: 13))
                .foregroundStyle(p.inkSecondary)
            Button {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { vm.showSettings = true }
            } label: {
                Text(hu ? "Beállítások megnyitása" : "Open settings")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(p.accentInk)
                    .padding(.horizontal, 16).frame(height: 40)
                    .background(p.accent, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(16)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func input(_ p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(hu
                 ? "Fotózz le egy kézzel írt listát, blokkot vagy szállítólevelet — vagy írd le, mit számoljon."
                 : "Snap a handwritten list, receipt or delivery note — or describe what to calculate.")
                .font(.system(size: 14))
                .foregroundStyle(p.inkSecondary)

            // kép
            if let imageData, let preview = platformImage(imageData) {
                ZStack(alignment: .topTrailing) {
                    preview
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 260)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Button { withAnimation(.snappy) { self.imageData = nil; photoItem = nil } } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.white, .black.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                }
                .transition(.scale(scale: 0.95).combined(with: .opacity))
            } else {
                HStack(spacing: 10) {
                    #if os(iOS)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        sourceButton(p, icon: "camera", title: hu ? "Fotó" : "Camera") { showCamera = true }
                    }
                    #endif
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        sourceLabel(p, icon: "photo.on.rectangle", title: hu ? "Képtár" : "Photos")
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                    #if os(macOS)
                    sourceButton(p, icon: "folder", title: hu ? "Fájl" : "File") { showFileImporter = true }
                    #endif
                }
            }

            // utasítás
            VStack(alignment: .leading, spacing: 6) {
                Text(hu ? "Mit csináljak vele? (nem kötelező)" : "What should I do with it? (optional)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.inkMuted)
                TextField(hu ? "pl. 3 pizza 2990, 2 kóla 690, plusz ÁFA" : "e.g. 3 pizzas 2990, 2 colas 690, plus VAT",
                          text: $instruction, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(2...5)
                    .font(.system(size: 15))
                    .foregroundStyle(p.ink)
                    .padding(12)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            if let err = vm.aiError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(p.danger)
                    .transition(.opacity)
            }

            Button { run() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text(hu ? "Beolvasás" : "Read it")
                }
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(p.accentInk)
                .frame(maxWidth: .infinity).frame(height: 50)
                .background(p.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(KeyPressStyle(pressedScale: 0.97))
            .disabled(imageData == nil && instruction.trimmingCharacters(in: .whitespaces).isEmpty)
            .opacity(imageData == nil && instruction.trimmingCharacters(in: .whitespaces).isEmpty ? 0.45 : 1)

            Text(hu
                 ? "A kép és a szöveg feldolgozásra az Anthropic szerverére megy (\(vm.aiModel == .opus ? "Opus 5.5" : "Haiku 5.5")), a saját kulcsodon számolva. A KALK semmit nem tárol róla."
                 : "The image and text are sent to Anthropic for processing (\(vm.aiModel == .opus ? "Opus 5.5" : "Haiku 5.5")), billed to your key.")
                .font(.system(size: 11))
                .foregroundStyle(p.inkMuted)
        }
    }

    private func working(_ p: ThemePalette) -> some View {
        VStack(spacing: 16) {
            KalkMark(top: p.inkMuted, bottom: p.accent, animated: true)
                .frame(width: 70, height: 70)
            Text(hu ? "Olvasom…" : "Reading…")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(p.inkSecondary)
            Text(hu ? "Kézírásnál ez 10–30 másodperc is lehet." : "Handwriting can take 10–30 seconds.")
                .font(.system(size: 12))
                .foregroundStyle(p.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }

    private func review(_ p: ThemePalette, draft: AIDraft) -> some View {
        let included = ClaudeAI.tapeLines(from: draft, currency: vm.activeSheet.baseCurrency)
        let evaluated = DecimalEngine.evaluate(sheet: CalcSheet(title: draft.title, baseCurrency: vm.activeSheet.baseCurrency,
                                                                vatRate: vm.activeSheet.vatRate, lines: included),
                                               rates: vm.rateTable)
        let values: [String] = {
            var out: [String] = []
            var k = 0
            for l in draft.lines {
                if l.included, k < evaluated.count {
                    out.append(Formatting.formatLineValue(evaluated[k], language: vm.language))
                    k += 1
                } else {
                    out.append("—")
                }
            }
            return out
        }()

        return VStack(alignment: .leading, spacing: 12) {
            TextField(hu ? "Lap neve" : "Sheet name", text: Binding(
                get: { self.draft?.title ?? "" }, set: { self.draft?.title = $0 }))
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(p.ink)

            Text(hu ? "Nézd át: a kikapcsolt sorok nem kerülnek a lapra, a képlet átírható." : "Review: unchecked rows are skipped; formulas are editable.")
                .font(.system(size: 12))
                .foregroundStyle(p.inkMuted)

            VStack(spacing: 6) {
                ForEach(Array(draft.lines.enumerated()), id: \.element.id) { idx, line in
                    let value = idx < values.count ? values[idx] : "—"
                    HStack(spacing: 10) {
                        Button {
                            withAnimation(.snappy) { self.draft?.lines[idx].included.toggle() }
                        } label: {
                            Image(systemName: line.included ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(line.included ? p.accent : p.inkMuted)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 2) {
                            TextField("", text: Binding(
                                get: { self.draft?.lines[idx].label ?? "" },
                                set: { self.draft?.lines[idx].label = $0 }))
                                .textFieldStyle(.plain)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink)
                            TextField("", text: Binding(
                                get: { self.draft?.lines[idx].formula ?? "" },
                                set: { self.draft?.lines[idx].formula = $0 }))
                                .textFieldStyle(.plain)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(p.inkSecondary)
                        }
                        Spacer(minLength: 6)
                        Text(value)
                            .font(.system(size: line.kind == .total ? 17 : 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(line.kind == .total ? p.accent : p.ink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(10)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .opacity(line.included ? 1 : 0.5)
                    .modifier(StaggeredAppear(index: idx))
                }
            }

            HStack(spacing: 10) {
                Button {
                    vm.applyAIDraft(draft, asNewSheet: false)
                    dismiss()
                } label: {
                    Text(hu ? "A mostani laphoz" : "Add to this sheet")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(p.ink)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
                Button {
                    vm.applyAIDraft(draft, asNewSheet: true)
                    dismiss()
                } label: {
                    Text(hu ? "Új lapként" : "As new sheet")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(p.accentInk)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(p.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
            }
            Button {
                withAnimation(.snappy) { self.draft = nil; vm.aiDraft = nil }
            } label: {
                Text(hu ? "Újra" : "Start over")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(p.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
    }

    nonisolated private func sourceLabel(_ p: ThemePalette, icon: String, title: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 22, weight: .medium))
            Text(title).font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(p.accent)
        .frame(maxWidth: .infinity).frame(height: 96)
        .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func sourceButton(_ p: ThemePalette, icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { sourceLabel(p, icon: icon, title: title) }
            .buttonStyle(PressStyle(scale: 0.95))
    }

    private func run() {
        let text = instruction
        let data = imageData
        Task { await vm.runAI(imageData: data, instruction: text) }
    }

    private func platformImage(_ data: Data) -> Image? {
        #if os(iOS)
        UIImage(data: data).map { Image(uiImage: $0) }
        #else
        NSImage(data: data).map { Image(nsImage: $0) }
        #endif
    }
}

#if os(iOS)
/// Kamera (UIImagePickerController) SwiftUI-hoz.
struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage, let data = img.jpegData(compressionQuality: 0.9) {
                parent.onPick(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif
