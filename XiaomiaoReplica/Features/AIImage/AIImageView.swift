import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - 选图器（iOS 15 兼容）

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.presentationMode) var presentation

    func makeCoordinator() -> Coord { Coord(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.delegate = context.coordinator
        p.sourceType = .photoLibrary
        p.allowsEditing = false
        return p
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(_ p: ImagePicker) { parent = p }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.image = img
            }
            parent.presentation.wrappedValue.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentation.wrappedValue.dismiss()
        }
    }
}

// MARK: - AI 图像处理

struct AIImageView: View {
    enum Mode {
        case inpaint, upscale, matting
        var op: BaiduAI.ImageOp {
            switch self {
            case .inpaint: return .inpaint
            case .upscale: return .upscale
            case .matting: return .skySeg
            }
        }
        var title: String {
            switch self {
            case .inpaint: return "擦除水印"
            case .upscale: return "无损放大"
            case .matting: return "智能抠图"
            }
        }
        var hint: String {
            switch self {
            case .inpaint: return "自动识别并抹掉水印、瑕疵、路人，保留背景纹理"
            case .upscale: return "长宽各放大 2 倍，保持清晰度，适合老照片和截图"
            case .matting: return "自动分离主体与背景，输出透明 PNG"
            }
        }
        var icon: String {
            switch self {
            case .inpaint: return "eraser.fill"
            case .upscale: return "arrow.up.left.and.arrow.down.right"
            case .matting: return "person.crop.rectangle"
            }
        }
        var colors: [String] {
            switch self {
            case .inpaint: return ["#FF6B6B", "#EE5A24"]
            case .upscale: return ["#4facfe", "#00f2fe"]
            case .matting: return ["#43e97b", "#38f9d7"]
            }
        }
    }

    let mode: Mode

    @ObservedObject private var cfg = AppSettings.shared

    @State private var input: UIImage?
    @State private var output: UIImage?
    @State private var busy = false
    @State private var err = ""
    @State private var showPicker = false
    @State private var showSettings = false
    @State private var saved = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {

                    // 头部说明
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Theme.grad(mode.colors))
                                .frame(width: 52, height: 52)
                            Image(systemName: mode.icon)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(mode.title)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Theme.text)
                            Text(mode.hint)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textSub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                    .padding(.horizontal, 16)

                    // 未配置百度
                    if !cfg.baiduReady {
                        Button { showSettings = true } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "key.fill").foregroundColor(Theme.warn)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("还没配置百度 AI 密钥")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(Theme.text)
                                    Text("免费申请，每月有额度。点这里去填 →")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.textDim)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.textDim)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.warn.opacity(0.12)))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.warn.opacity(0.3), lineWidth: 1))
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(.plain)
                    }

                    // 图片区
                    VStack(spacing: 12) {
                        if let img = output ?? input {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 340)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                                )
                        } else {
                            Button { showPicker = true } label: {
                                VStack(spacing: 12) {
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.system(size: 44, weight: .light))
                                        .foregroundColor(Theme.textDim)
                                    Text("点这里选一张图")
                                        .font(.system(size: 14))
                                        .foregroundColor(Theme.textSub)
                                    Text("支持 JPG / PNG，建议小于 4MB")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.textDim)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 240)
                                .background(
                                    RoundedRectangle(cornerRadius: 16)
                                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                                        .foregroundColor(Theme.cardHi)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)

                    // 错误
                    if !err.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundColor(Theme.danger)
                            Text(err)
                                .font(.system(size: 12))
                                .foregroundColor(Theme.danger)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.danger.opacity(0.12)))
                        .padding(.horizontal, 16)
                    }

                    // 操作按钮
                    VStack(spacing: 10) {
                        if busy {
                            HStack(spacing: 10) {
                                ProgressView().tint(Theme.accent)
                                Text("正在处理，通常 3~8 秒…")
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.textSub)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
                        } else {
                            Button {
                                if input == nil { showPicker = true; return }
                                run()
                            } label: {
                                Text(output == nil ? mode.title : "重新处理")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.grad(mode.colors)))
                            }
                            .buttonStyle(.plain)
                            .disabled(!cfg.baiduReady)

                            HStack(spacing: 10) {
                                Button { showPicker = true } label: {
                                    Text("换一张")
                                        .font(.system(size: 13))
                                        .foregroundColor(Theme.textSub)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 40)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                                }
                                .buttonStyle(.plain)

                                if let img = output {
                                    Button { save(img) } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: saved ? "checkmark" : "square.and.arrow.down")
                                            Text(saved ? "已保存" : "存到相册")
                                        }
                                        .font(.system(size: 13))
                                        .foregroundColor(saved ? Theme.success : Theme.text)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 40)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                                    }
                                    .buttonStyle(.plain)

                                    Button { share(img) } label: {
                                        Image(systemName: "square.and.arrow.up")
                                            .font(.system(size: 14))
                                            .foregroundColor(Theme.text)
                                            .frame(width: 48, height: 40)
                                            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    Text("由百度智能云图像处理技术提供支持")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.textDim)
                        .padding(.bottom, 30)
                }
                .padding(.top, 12)
            }
        }
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            ImagePicker(image: $input)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .onChange(of: input?.pngData()) { _ in
            output = nil
            err = ""
            saved = false
        }
    }

    private func run() {
        guard let img = input else { return }
        busy = true
        err = ""
        let op = mode.op
        Task {
            do {
                let out = try await BaiduAI.process(op, image: img)
                await MainActor.run {
                    output = out
                    busy = false
                }
            } catch {
                await MainActor.run {
                    err = error.localizedDescription
                    busy = false
                }
            }
        }
    }

    private func save(_ img: UIImage) {
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        saved = true
    }

    private func share(_ img: UIImage) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first?.rootViewController else { return }
        let vc = UIActivityViewController(activityItems: [img], applicationActivities: nil)
        root.present(vc, animated: true)
    }
}
