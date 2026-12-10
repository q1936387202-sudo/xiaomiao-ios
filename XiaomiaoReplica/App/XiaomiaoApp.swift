import SwiftUI

@main
struct XiaomiaoApp: App {
    @StateObject private var favorites = Favorites()
    @ObservedObject private var settings = AppSettings.shared

    init() {
        // 全局外观
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(Theme.bg)
        nav.titleTextAttributes = [.foregroundColor: UIColor(Theme.text)]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor(Theme.text)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        UITableView.appearance().backgroundColor = .clear
        UITabBar.appearance().backgroundColor = UIColor(Theme.bgElev)
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(favorites)
                .environmentObject(settings)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

// MARK: - 收藏 / 最近使用

final class Favorites: ObservableObject {
    @Published var appIDs: Set<String> = []
    @Published var agentIDs: Set<String> = []
    @Published var recentApps: [String] = []

    private let appKey = "fav.apps"
    private let agentKey = "fav.agents"
    private let recentKey = "recent.apps"

    init() { load() }

    func load() {
        let d = UserDefaults.standard
        appIDs = Set(d.stringArray(forKey: appKey) ?? [])
        agentIDs = Set(d.stringArray(forKey: agentKey) ?? [])
        recentApps = d.stringArray(forKey: recentKey) ?? []
    }

    func toggleApp(_ id: String) {
        if appIDs.contains(id) { appIDs.remove(id) } else { appIDs.insert(id) }
        UserDefaults.standard.set(Array(appIDs), forKey: appKey)
    }

    func toggleAgent(_ id: String) {
        if agentIDs.contains(id) { agentIDs.remove(id) } else { agentIDs.insert(id) }
        UserDefaults.standard.set(Array(agentIDs), forKey: agentKey)
    }

    func markUsed(_ id: String) {
        var r = recentApps.filter { $0 != id }
        r.insert(id, at: 0)
        if r.count > 30 { r = Array(r.prefix(30)) }
        recentApps = r
        UserDefaults.standard.set(r, forKey: recentKey)
    }
}
