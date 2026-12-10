import SwiftUI

// MARK: - AI 换脸（百度人脸融合 face_merge）

struct FaceSwapView: View {
    @State private var template: UIImage?      // 模板（脸）
    @State private var target: UIImage?        // 目标（你的脸）
    @State private var result: UIImage?
    @State private var grade: Double = 0.5
    @State private var busy = false
    @State private var err = ""
    @State private var pickFor: PickTarget = .none
    @State private var showPicker = false

    enum PickTarget { case none, template, target }

    @ObservedObject private var cfg = AppSettings.shared

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Theme.grad(["#A78BFA", "#7C3AED"]))
                                .frame(width: 52, height: 52)
                            Image(systemName: "face.smiling.fill")
                                .font(.system(size: 22))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("AI 换脸")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Theme.text)
                            Text("选一张模板脸，再选你自己，融合成一张")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textSub)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                    .padding(.horizontal, 16)

                    if !cfg.baiduReady {
                        HStack(spacing: 10) {
                            Image(systemName: "key.fill").foregroundColor(Theme.warn)
                            Text("要先在设置里填百度 AI 密钥")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textSub)
                            Spacer()
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.warn.opacity(0.12)))
                        .padding(.horizontal, 16)
                    }

                    // 两张图
                    HStack(spacing: 12) {
                        pickCard(title: "模板脸", img: template, icon: "person.crop.square") {
                            pickFor = .template
                            showPicker = true
                        }
                        pickCard(title: "你的脸", img: target, icon: "person.fill") {
                            pickFor = .target
                            showPicker = true
                        }
                    }
                    .padding(.horizontal, 16)

                    // 融合度
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("融合程度")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textSub)
                            Spacer()
                            Text(String(format: "%.0f%%", grade * 100))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.accent)
                        }
                        Slider(value: $grade, in: 0.0...1.0)
                            .tint(Theme.accent)
                        Text("越大越像你，越小越像模板")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.textDim)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
                    .padding(.horizontal, 16)

                    // 结果
                    if let r = result {
                        VStack(spacing: 10) {
                            Image(uiImage: r)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 340)
                                .clipShape(RoundedRectangle(cornerRadius: 14))

                            HStack(spacing: 10) {
                                Button {
                                    UIImageWriteToSavedPhotosAlbum(r, nil, nil, nil)
                                } label: {
                                    Text("存到相册")
                                        .font(.system(size: 13))
                                        .foregroundColor(Theme.text)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 40)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    if !err.isEmpty {
                        Text(err)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                    }

                    // 按钮
                    Button {
                        run()
                    } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView().tint(.white).scaleEffect(0.8) }
                            Text(busy ? "融合中…" : "开始换脸")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 14).fill(
                                Color(hex: (template == nil || target == nil) ? "#4A3A6B" : "#7C3AED")
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(busy || template == nil || target == nil)
                    .padding(.horizontal, 16)

                    Text("人脸融合由百度智能云提供 · 请使用你有权处理的人像")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.textDim)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                        .padding(.bottom, 30)
                }
                .padding(.top, 12)
            }
        }
        .navigationTitle("AI 换脸")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            ImagePicker(image: Binding(
                get: { pickFor == .template ? template : target },
                set: { v in
                    if pickFor == .template { template = v } else { target = v }
                    result = nil
                    err = ""
                }
            ))
        }
    }

    private func pickCard(title: String, img: UIImage?, icon: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 8) {
                if let i = img {
                    Image(uiImage: i)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 150)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: icon)
                            .font(.system(size: 30, weight: .light))
                            .foregroundColor(Theme.textDim)
                        Text("点选")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textDim)
                    }
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5]))
                            .foregroundColor(Theme.cardHi)
                    )
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.textSub)
            }
        }
        .buttonStyle(.plain)
    }

    private func run() {
        guard let t = template, let g = target else { return }
        busy = true
        err = ""
        Task {
            do {
                let out = try await BaiduAI.faceMerge(template: t, target: g, grade: grade)
                await MainActor.run {
                    result = out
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
}
