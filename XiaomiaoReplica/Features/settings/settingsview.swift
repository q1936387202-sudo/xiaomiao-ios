import SwiftUI

// MARK: - 设置

struct SettingsView: View {
    @ObservedObject private var s = AppSettings.shared
    @Environment(\.presentationMode) var presentation
    @State private var testResult = ""
    @State private var testing = false
    @State private var showKey = false
    @State private var showBaiduKey = false
    @State private var presetIdx = 0

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 18) {

                        // ---- 大模型 ----
                        group(title: "大模型对话", icon: "bubble.left.and.bubble.right.fill",
                              color: Theme.accent) {

                            VStack(alignment: .leading, spacing: 8) {
                                Text("预设供应商")
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.textDim)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(Array(AppSettings.modelPresets.enumerated()), id: \.offset) { i, p in
                                            Button {
                                                presetIdx = i
                                                s.applyPreset(i)
                                            } label: {
                                                Text(p.0)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundColor(presetIdx == i ? .white : Theme.textSub)
                                                    .padding(.horizontal, 12)
                                                    .frame(height: 32)
                                                    .background(
                                                        Capsule().fill(presetIdx == i ? Theme.accent : Theme.cardHi)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }

                            field("API 地址", text: $s.llmBase, ph: "https://api.deepseek.com/v1")
                            field("API Key", text: $s.llmKey, ph: "sk-...", secure: !showKey)
                            field("模型名", text: $s.llmModel, ph: "deepseek-chat")

                            Toggle(isOn: $showKey) {
                                Text("显示 Key")
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.textSub)
                            }
                            .toggleStyle(SwitchToggleStyle(tint: Theme.accent))

                            if !showKey {
                                Text("Key 存在系统 UserDefaults，只在本机使用")
                                    .font(.system(size: 10))
                                    .foregroundColor(Theme.textDim)
                            }

                            HStack(spacing: 10) {
                                Button {
                                    testLLM()
                                } label: {
                                    HStack(spacing: 6) {
                                        if testing { ProgressView().scaleEffect(0.7).tint(.white) }
                                        Text(testing ? "测试中…" : "测试连接")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(.white)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 38)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.accent))
                                }
                                .buttonStyle(.plain)
                                .disabled(testing || !s.llmReady)
                            }

                            if !testResult.isEmpty {
                                Text(testResult)
                                    .font(.system(size: 11))
                                    .foregroundColor(testResult.hasPrefix("✅") ? Theme.success : Theme.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        // ---- 百度 AI ----
                        group(title: "百度 AI 图像", icon: "wand.and.stars", color: Theme.accent2) {

                            Text("去百度智能云 → 图像处理 → 创建应用，拿到 API Key 和 Secret Key。每月有免费额度。")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textDim)
                                .fixedSize(horizontal: false, vertical: true)

                            field("API Key", text: $s.baiduAK, ph: "百度控制台的 API Key", secure: !showBaiduKey)
                            field("Secret Key", text: $s.baiduSK, ph: "Secret Key", secure: !showBaiduKey)

                            Text("要用到的接口：图像无损放大、图像去雾、图像对比度增强、图像色彩增强、拉伸图像恢复、图像清晰度增强、图像风格转换、人像动漫化、图像上色、天空分割、图像修复")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.textDim)
                                .fixedSize(horizontal: false, vertical: true)

                            if s.baiduReady {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Theme.success)
                                    Text("已配置")
                                        .font(.system(size: 12))
                                        .foregroundColor(Theme.success)
                                }
                            }
                        }

                        // ---- 浏览 ----
                        group(title: "浏览偏好", icon: "globe", color: Theme.success) {
                            Toggle(isOn: $s.desktopMode) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("默认桌面版网站")
                                        .font(.system(size: 13))
                                        .foregroundColor(Theme.text)
                                    Text("部分老网站在手机上排版很差，打开桌面版更完整")
                                        .font(.system(size: 10))
                                        .foregroundColor(Theme.textDim)
                                }
                            }
                            .toggleStyle(SwitchToggleStyle(tint: Theme.accent))
                        }

                        // ---- 关于 ----
                        group(title: "关于", icon: "info.circle", color: Theme.textSub) {
                            infoRow("应用", "小喵工具大师 iOS 复刻")
                            infoRow("版本", "2.0.0 (完整版)")
                            infoRow("数据源", "小喵工具大师 v1.3.7")
                            infoRow("微应用", "\(Catalog.shared.webApps.count) 个")
                            infoRow("智能体", "\(Catalog.shared.agents.count) 个")
                            infoRow("本地游戏", "\(LocalGame.all.count) 个")

                            Text("本应用是原版安卓 APK 的功能复刻，用于个人学习研究。微应用内容由第三方网站提供，版权归各站方所有。")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.textDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // 重置
                        Button {
                            resetAll()
                        } label: {
                            Text("清除全部配置")
                                .font(.system(size: 13))
                                .foregroundColor(Theme.danger)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.danger.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)

                        Spacer(minLength: 30)
                    }
                    .padding(.top, 12)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { presentation.wrappedValue.dismiss() }
                        .foregroundColor(Theme.accent)
                }
            }
            .onAppear {
                presetIdx = s.presetIndex()
            }
        }
    }

    // MARK: 构建块

    @ViewBuilder
    private func group<C: View>(title: String, icon: String, color: Color,
                                @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.text)
            }
            content()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .padding(.horizontal, 16)
    }

    private func field(_ label: String, text: Binding<String>, ph: String, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(Theme.textDim)
            Group {
                if secure {
                    SecureField(ph, text: text)
                } else {
                    TextField(ph, text: text)
                }
            }
            .font(.system(size: 13))
            .foregroundColor(Theme.text)
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.cardHi))
            .autocapitalization(.none)
            .disableAutocorrection(true)
        }
    }

    private func infoRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.system(size: 12)).foregroundColor(Theme.textSub)
            Spacer()
            Text(v).font(.system(size: 12)).foregroundColor(Theme.text)
        }
    }

    // MARK: 动作

    private func testLLM() {
        testing = true
        testResult = ""
        let client = LLMClient()
        var got = ""
        _ = client.stream(system: "你是测试助手", messages: [
            ChatMessage(role: .user, text: "只回复两个字：你好")
        ], onDelta: { d in got += d }, onDone: { err in
            testing = false
            if let e = err {
                testResult = "❌ " + e.localizedDescription
            } else if got.isEmpty {
                testResult = "❌ 连上了但没返回内容，检查模型名"
            } else {
                testResult = "✅ 通了，模型回复：" + got.prefix(40)
            }
        })
    }

    private func resetAll() {
        s.resetAll()
        testResult = "已清除"
    }
}
