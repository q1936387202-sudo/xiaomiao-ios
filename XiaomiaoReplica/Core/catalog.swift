import Foundation

// MARK: - 微应用数据模型（来自原版 appData.json）

struct AppCategory: Codable, Identifiable, Hashable {
    var key: String
    var title: String
    var count: Int
    var id: String { key }
}

struct MicroApp: Codable, Identifiable, Hashable {
    var cat: String
    var catTitle: String
    var name: String
    var info: String
    var url: String
    var image: String
    var isVip: Bool

    var id: String { cat + "|" + name + "|" + url }

    /// 清洗 URL：原版会在末尾拼数字做占位（index11 / picrew.me/77），这里还原
    var cleanURL: String {
        var u = url.trimmingCharacters(in: .whitespacesAndNewlines)
        // 去掉 AIFun 那批占位后缀
        if cat == "AIFun" {
            for noise in ["11", "33", "44", "55", "77", "88"] {
                if u.hasSuffix(noise) { u = String(u.dropLast(noise.count)) }
            }
        }
        if !u.lowercased().hasPrefix("http") { u = "http://" + u }
        return u
    }

    var host: String {
        guard let c = URLComponents(string: cleanURL), let h = c.host else { return "" }
        return h
    }
}

struct AppCatalogFile: Codable {
    var cats: [AppCategory]
    var apps: [MicroApp]
}

// MARK: - 智能体数据模型（来自 1foo / 腾讯元器）

struct Agent: Codable, Identifiable, Hashable {
    var aid: String
    var name: String
    var desc: String
    var logo: String
    var created: String?
    var prompts: String?
    var tag: String?

    var id: String { aid }

    /// sample_prompts 是 JSON 字符串，解析成数组
    var samplePrompts: [String] {
        guard let raw = prompts, let d = raw.data(using: .utf8) else { return [] }
        if let arr = try? JSONDecoder().decode([String].self, from: d) { return arr }
        return []
    }
}

// MARK: - 本地内置 H5 游戏

struct LocalGame: Identifiable, Hashable {
    var id: String
    var title: String
    var subtitle: String
    var folder: String
    var entry: String
    var emoji: String
    var gradient: [String]

    static let all: [LocalGame] = [
        .init(id: "mofang", title: "魔方", subtitle: "3D 魔方，双击开始",
              folder: "mofang", entry: "index.html", emoji: "🧊",
              gradient: ["#667eea", "#764ba2"]),
        .init(id: "2048", title: "2048", subtitle: "经典数字合并",
              folder: "2048", entry: "index.html", emoji: "🔢",
              gradient: ["#f6d365", "#fda085"]),
        .init(id: "yigedoubunengsi", title: "一个都不能死", subtitle: "一命通关挑战",
              folder: "yigedoubunengsi", entry: "index.html", emoji: "💀",
              gradient: ["#434343", "#000000"]),
        .init(id: "jianfengchazhen", title: "见缝插针", subtitle: "手速与节奏",
              folder: "jianfengchazhen", entry: "index.html", emoji: "📍",
              gradient: ["#4facfe", "#00f2fe"]),
        .init(id: "heibaiqi", title: "黑白棋", subtitle: "人机博弈 AI",
              folder: "heibaiqi", entry: "index.html", emoji: "⚫",
              gradient: ["#c4824d", "#8b5a2b"]),
        .init(id: "pukepaipeidui", title: "扑克记忆", subtitle: "翻牌配对",
              folder: "pukepaipeidui", entry: "index.html", emoji: "🃏",
              gradient: ["#5ee7df", "#b490ca"]),
        .init(id: "qiejimu", title: "切积木", subtitle: "节奏切块",
              folder: "qiejimu", entry: "index.html", emoji: "🔪",
              gradient: ["#2c3f51", "#1a2633"]),
        .init(id: "se", title: "色彩敏感度", subtitle: "测测你的眼睛",
              folder: "se", entry: "index.html", emoji: "🎨",
              gradient: ["#ff9a9e", "#fad0c4"]),
    ]
}

// MARK: - 全局数据仓库

final class Catalog: ObservableObject {
    static let shared = Catalog()

    @Published var categories: [AppCategory] = []
    @Published var apps: [MicroApp] = []
    @Published var agents: [Agent] = []
    @Published var loaded = false

    private init() { load() }

    func load() {
        if let cat = Self.loadJSON("apps", as: AppCatalogFile.self) {
            categories = cat.cats
            apps = cat.apps
        }
        if let ag = Self.loadJSON("agents", as: [Agent].self) {
            agents = ag
        }
        loaded = !apps.isEmpty
    }

    private static func loadJSON<T: Decodable>(_ name: String, as: T.Type) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            print("[Catalog] 找不到 \(name).json")
            return nil
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("[Catalog] 解析 \(name).json 失败: \(error)")
            return nil
        }
    }

    // MARK: 查询

    func apps(in cat: String) -> [MicroApp] {
        apps.filter { $0.cat == cat }
    }

    /// 除 AIFun（原生功能）以外的网页微应用
    var webApps: [MicroApp] {
        apps.filter { $0.cat != "AIFun" }
    }

    var hotApps: [MicroApp] { apps(in: "hot") }

    /// 工具类分类（不含 hot / AIFun）
    var toolCategories: [AppCategory] {
        categories.filter { $0.key != "hot" && $0.key != "AIFun" }
    }

    func search(_ kw: String) -> [MicroApp] {
        let k = kw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !k.isEmpty else { return webApps }
        return webApps.filter {
            $0.name.lowercased().contains(k) ||
            $0.info.lowercased().contains(k) ||
            $0.catTitle.contains(k)
        }
    }

    func searchAgents(_ kw: String) -> [Agent] {
        let k = kw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !k.isEmpty else { return agents }
        return agents.filter {
            $0.name.lowercased().contains(k) || $0.desc.lowercased().contains(k)
        }
    }
}
