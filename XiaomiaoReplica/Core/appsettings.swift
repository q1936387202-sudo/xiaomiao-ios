import Foundation
import SwiftUI

// MARK: - 本地配置（@Published + UserDefaults 双向同步，支持 $ 投影）

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let d = UserDefaults.standard

    // ---- LLM 对话通道 ----
    @Published var llmBase: String = "" {
        didSet { d.set(llmBase, forKey: "llm.base") }
    }
    @Published var llmKey: String = "" {
        didSet { d.set(llmKey, forKey: "llm.key") }
    }
    @Published var llmModel: String = "" {
        didSet { d.set(llmModel, forKey: "llm.model") }
    }

    // ---- 百度 AI ----
    @Published var baiduAK: String = "" {
        didSet { d.set(baiduAK, forKey: "baidu.ak") }
    }
    @Published var baiduSK: String = "" {
        didSet { d.set(baiduSK, forKey: "baidu.sk") }
    }
    @Published var baiduToken: String = "" {
        didSet { d.set(baiduToken, forKey: "baidu.token") }
    }
    @Published var baiduExpire: Double = 0 {
        didSet { d.set(baiduExpire, forKey: "baidu.expire") }
    }

    // ---- 浏览偏好 ----
    @Published var desktopMode: Bool = false {
        didSet { d.set(desktopMode, forKey: "ui.desktopMode") }
    }

    private init() {
        llmBase     = d.string(forKey: "llm.base") ?? ""
        llmKey      = d.string(forKey: "llm.key") ?? ""
        llmModel    = d.string(forKey: "llm.model") ?? ""
        baiduAK     = d.string(forKey: "baidu.ak") ?? ""
        baiduSK     = d.string(forKey: "baidu.sk") ?? ""
        baiduToken  = d.string(forKey: "baidu.token") ?? ""
        baiduExpire = d.double(forKey: "baidu.expire")
        desktopMode = d.bool(forKey: "ui.desktopMode")
    }

    // ---- 便捷 ----

    var llmReady: Bool {
        !llmBase.isEmpty && !llmKey.isEmpty && !llmModel.isEmpty
    }

    var baiduReady: Bool { !baiduAK.isEmpty && !baiduSK.isEmpty }

    /// 常用模型预设：(显示名, API 地址, 模型名)
    static let modelPresets: [(String, String, String)] = [
        ("DeepSeek",  "https://api.deepseek.com/v1",                            "deepseek-chat"),
        ("通义千问",   "https://dashscope.aliyuncs.com/compatible-mode/v1",      "qwen-plus"),
        ("智谱 GLM",  "https://open.bigmodel.cn/api/paas/v4",                   "glm-4-flash"),
        ("月之暗面",   "https://api.moonshot.cn/v1",                             "moonshot-v1-8k"),
        ("OpenAI",    "https://api.openai.com/v1",                              "gpt-4o-mini"),
        ("硅基流动",   "https://api.siliconflow.cn/v1",                          "Qwen/Qwen2.5-7B-Instruct"),
        ("自定义",     "",                                                       ""),
    ]

    func applyPreset(_ idx: Int) {
        guard idx >= 0, idx < Self.modelPresets.count else { return }
        let p = Self.modelPresets[idx]
        if !p.1.isEmpty {
            llmBase = p.1
            llmModel = p.2
        }
    }

    func presetIndex() -> Int {
        for (i, p) in Self.modelPresets.enumerated() where !p.1.isEmpty && p.1 == llmBase {
            return i
        }
        return Self.modelPresets.count - 1
    }

    func resetAll() {
        for k in ["llm.base","llm.key","llm.model",
                  "baidu.ak","baidu.sk","baidu.token","baidu.expire",
                  "ui.desktopMode","ui.safariUA",
                  "fav.apps","fav.agents","recent.apps"] {
            d.removeObject(forKey: k)
        }
        llmBase = ""; llmKey = ""; llmModel = ""
        baiduAK = ""; baiduSK = ""; baiduToken = ""; baiduExpire = 0
        desktopMode = false
    }
}
