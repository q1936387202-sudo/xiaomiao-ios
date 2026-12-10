import SwiftUI

struct RootTabView: View {
    @State private var tab: Int = 0

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(0)

            ToolsView()
                .tabItem { Label("工具", systemImage: "square.grid.2x2.fill") }
                .tag(1)

            AgentListView()
                .tabItem { Label("智能体", systemImage: "sparkles") }
                .tag(2)

            MineView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(3)
        }
        .onAppear {
            let a = UITabBarAppearance()
            a.configureWithOpaqueBackground()
            a.backgroundColor = UIColor(Theme.bgElev)
            UITabBar.appearance().standardAppearance = a
            if #available(iOS 15.0, *) {
                UITabBar.appearance().scrollEdgeAppearance = a
            }
        }
    }
}

// MARK: - 首页：推荐 + 分类

struct HomeView: View {
    @ObservedObject private var catalog = Catalog.shared
    @EnvironmentObject var favorites: Favorites
    @State private var search = ""
    @State private var showSearch = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {

                        // 顶部品牌条
                        brandBar

                        // 搜索
                        searchBar

                        // 快捷入口（AI 原生功能）
                        quickAI

                        // 热门推荐
                        if !catalog.hotApps.isEmpty {
                            SectionHeader(title: "🔥 热门推荐")
                                .padding(.horizontal, 16)

                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(catalog.hotApps) { app in
                                    NavigationLink(destination: WebAppView(app: app)) {
                                        AppCard(app: app)
                                    }
                                    .buttonStyle(.plain)
                                    .simultaneousGesture(TapGesture().onEnded {
                                        favorites.markUsed(app.id)
                                    })
                                }
                            }
                            .padding(.horizontal, 16)
                        }

                        // 分类横滑
                        categoryStrip

                        // 分类内容
                        ForEach(catalog.toolCategories) { cat in
                            let list = catalog.apps(in: cat.key)
                            if !list.isEmpty {
                                SectionHeader(title: cat.title)
                                    .padding(.horizontal, 16)

                                LazyVGrid(columns: columns, spacing: 12) {
                                    ForEach(list) { app in
                                        NavigationLink(destination: WebAppView(app: app)) {
                                            AppCard(app: app)
                                        }
                                        .buttonStyle(.plain)
                                        .simultaneousGesture(TapGesture().onEnded {
                                            favorites.markUsed(app.id)
                                        })
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        // 本地游戏
                        SectionHeader(title: "🎮 本地游戏")
                        .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(LocalGame.all) { g in
                                    NavigationLink(destination: GameWebView(game: g)) {
                                        GameChip(game: g)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }

                        footer
                    }
                    .padding(.bottom, 30)
                }
            }
            .navigationBarHidden(true)
        }
    }

    // MARK: 组件

    private var brandBar: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.brandGrad)
                    .frame(width: 44, height: 44)
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("小喵工具大师")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(Theme.text)
                Text("\(catalog.webApps.count) 个微应用 · \(catalog.agents.count) 个智能体")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textDim)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.textDim)
            TextField("搜索 \(catalog.webApps.count) 个微应用", text: $search)
                .foregroundColor(Theme.text)
                .accentColor(Theme.accent)
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Theme.textDim)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .padding(.horizontal, 16)

        // 有输入时显示结果盖层
        .overlay(alignment: .top) {
            if !search.isEmpty {
                SearchOverlay(keyword: search)
                    .offset(y: 46)
                    .zIndex(10)
            }
        }
    }

    private var quickAI: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "✨ AI 功能")
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    NavigationLink(destination: AIImageView(mode: .inpaint)) {
                        AIQuickChip(title: "擦除水印", icon: "eraser.fill",
                                    colors: ["#FF6B6B", "#EE5A24"])
                    }.buttonStyle(.plain)

                    NavigationLink(destination: AIImageView(mode: .upscale)) {
                        AIQuickChip(title: "无损放大", icon: "arrow.up.left.and.arrow.down.right",
                                    colors: ["#4facfe", "#00f2fe"])
                    }.buttonStyle(.plain)

                    NavigationLink(destination: AIImageView(mode: .matting)) {
                        AIQuickChip(title: "智能抠图", icon: "person.crop.rectangle",
                                    colors: ["#43e97b", "#38f9d7"])
                    }.buttonStyle(.plain)

                    NavigationLink(destination: FaceSwapView()) {
                        AIQuickChip(title: "AI 换脸", icon: "face.smiling.fill",
                                    colors: ["#A78BFA", "#7C3AED"])
                    }.buttonStyle(.plain)

                    NavigationLink(destination: AgentListView()) {
                        AIQuickChip(title: "智能体", icon: "bubble.left.and.bubble.right.fill",
                                    colors: ["#63A0FF", "#3B82F6"])
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(catalog.toolCategories) { c in
                    NavigationLink(destination: CategoryView(cat: c)) {
                        HStack(spacing: 6) {
                            Text(c.title)
                                .font(.system(size: 13, weight: .medium))
                            Text("\(c.count)")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textDim)
                        }
                        .foregroundColor(Theme.text)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(
                            Capsule().fill(Theme.card)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("数据来自小喵工具大师 v1.3.7")
                .font(.system(size: 11))
                .foregroundColor(Theme.textDim)
            Text("微应用均为第三方网站，内容与可用性由其运营方决定")
                .font(.system(size: 10))
                .foregroundColor(Theme.textDim.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
        .padding(.horizontal, 40)
    }
}

// MARK: - 搜索盖层

struct SearchOverlay: View {
    let keyword: String
    @ObservedObject private var catalog = Catalog.shared

    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let results = catalog.search(keyword)
        VStack(alignment: .leading, spacing: 8) {
            if results.isEmpty {
                Text("没找到「\(keyword)」")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.textDim)
                    .padding(.vertical, 20)
            } else {
                Text("\(results.count) 个结果")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textDim)
                    .padding(.horizontal, 4)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(results.prefix(12)) { app in
                        NavigationLink(destination: WebAppView(app: app)) {
                            AppCard(app: app, compact: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Theme.bgElev)
                .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
        )
        .padding(.horizontal, 16)
    }
}

// MARK: - 卡片

struct AppCard: View {
    let app: MicroApp
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            IconBadge(url: app.image, name: app.name, size: compact ? 38 : 44, radius: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: compact ? 13 : 14, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                Text(app.host.isEmpty ? app.info : app.host)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textDim)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)

            if app.isVip {
                Text("VIP")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.hotGrad))
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.04), lineWidth: 0.5)
        )
    }
}

struct GameChip: View {
    let game: LocalGame

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.grad(game.gradient))
                    .frame(width: 120, height: 82)
                Text(game.emoji)
                    .font(.system(size: 34))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(game.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text)
                Text(game.subtitle)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textDim)
                    .lineLimit(1)
            }
        }
        .frame(width: 120)
    }
}

struct AIQuickChip: View {
    let title: String
    let icon: String
    let colors: [String]

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.grad(colors))
        )
    }
}
