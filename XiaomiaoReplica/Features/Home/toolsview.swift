import SwiftUI

// MARK: - 工具页：全部分类浏览

struct ToolsView: View {
    @ObservedObject private var catalog = Catalog.shared
    @State private var search = ""

    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundColor(Theme.textDim)
                            TextField("搜索微应用", text: $search)
                                .foregroundColor(Theme.text)
                            if !search.isEmpty {
                                Button { search = "" } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(Theme.textDim)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                        .padding(.horizontal, 16)

                        if search.isEmpty {
                            ForEach(catalog.toolCategories) { cat in
                                let list = catalog.apps(in: cat.key)
                                if !list.isEmpty {
                                    NavigationLink(destination: CategoryView(cat: cat)) {
                                        CategoryRow(cat: cat, preview: list)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, 16)
                                }
                            }
                        } else {
                            let r = catalog.search(search)
                            Text("\(r.count) 个结果")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textDim)
                                .padding(.horizontal, 16)

                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(r) { app in
                                    NavigationLink(destination: WebAppView(app: app)) {
                                        AppCard(app: app)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("全部工具")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

struct CategoryRow: View {
    let cat: AppCategory
    let preview: [MicroApp]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(cat.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.text)
                Text("\(cat.count)")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textDim)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.textDim)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(preview.prefix(8)) { app in
                        VStack(spacing: 6) {
                            IconBadge(url: app.image, name: app.name, size: 48, radius: 12)
                            Text(app.name)
                                .font(.system(size: 10))
                                .foregroundColor(Theme.textSub)
                                .lineLimit(1)
                                .frame(width: 56)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card)
        )
    }
}

// MARK: - 单分类页

struct CategoryView: View {
    let cat: AppCategory
    @ObservedObject private var catalog = Catalog.shared

    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(catalog.apps(in: cat.key)) { app in
                        NavigationLink(destination: WebAppView(app: app)) {
                            AppCard(app: app)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle(cat.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 我的

struct MineView: View {
    @ObservedObject private var catalog = Catalog.shared
    @EnvironmentObject var favorites: Favorites
    @State private var showSettings = false

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {

                        // 头部
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(Theme.brandGrad)
                                    .frame(width: 62, height: 62)
                                Image(systemName: "cat.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("小喵用户")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(Theme.text)
                                Text("收藏 \(favorites.appIDs.count) · 智能体 \(favorites.agentIDs.count)")
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.textSub)
                            }
                            Spacer()
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                        .padding(.horizontal, 16)

                        // 本地游戏
                        VStack(alignment: .leading, spacing: 12) {
                            Text("本地游戏 · 完全离线")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Theme.text)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                                GridItem(.flexible(), spacing: 10),
                                                GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                ForEach(LocalGame.all) { g in
                                    NavigationLink(destination: GameWebView(game: g)) {
                                        VStack(spacing: 6) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 12)
                                                    .fill(Theme.grad(g.gradient))
                                                    .frame(height: 62)
                                                Text(g.emoji).font(.system(size: 26))
                                            }
                                            Text(g.title)
                                                .font(.system(size: 11))
                                                .foregroundColor(Theme.textSub)
                                                .lineLimit(1)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                        .padding(.horizontal, 16)

                        // 收藏
                        if !favorites.appIDs.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("我的收藏")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(Theme.text)

                                ForEach(catalog.apps.filter { favorites.appIDs.contains($0.id) }) { app in
                                    NavigationLink(destination: WebAppView(app: app)) {
                                        HStack(spacing: 10) {
                                            IconBadge(url: app.image, name: app.name, size: 36, radius: 9)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(app.name)
                                                    .font(.system(size: 13, weight: .medium))
                                                    .foregroundColor(Theme.text)
                                                Text(app.catTitle)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(Theme.textDim)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 11))
                                                .foregroundColor(Theme.textDim)
                                        }
                                        .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(16)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                            .padding(.horizontal, 16)
                        }

                        // 设置入口
                        Button { showSettings = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "gearshape.fill")
                                    .foregroundColor(Theme.accent)
                                Text("设置")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(Theme.text)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.textDim)
                            }
                            .padding(16)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(.plain)

                        // 数据
                        VStack(spacing: 6) {
                            Text("微应用 \(catalog.webApps.count) · 智能体 \(catalog.agents.count) · 本地游戏 \(LocalGame.all.count)")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.textDim)
                            Text("复刻自小喵工具大师 v1.3.7")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.textDim.opacity(0.6))
                        }
                        .padding(.vertical, 20)
                    }
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }
}
