import SwiftUI

// MARK: - 智能体列表（712 个）

struct AgentListView: View {
    @ObservedObject private var catalog = Catalog.shared
    @EnvironmentObject var favorites: Favorites
    @State private var search = ""

    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header

                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundColor(Theme.textDim)
                            TextField("搜索 \(catalog.agents.count) 个智能体", text: $search)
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

                        if favorites.agentIDs.isEmpty == false && search.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("我的智能体")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Theme.text)
                                    .padding(.horizontal, 16)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(catalog.agents.filter { favorites.agentIDs.contains($0.id) }) { a in
                                            NavigationLink(destination: AgentChatView(agent: a)) {
                                                VStack(spacing: 6) {
                                                    AgentAvatar(agent: a, size: 54)
                                                    Text(a.name)
                                                        .font(.system(size: 10))
                                                        .foregroundColor(Theme.textSub)
                                                        .lineLimit(1)
                                                        .frame(width: 62)
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                        }

                        let list = catalog.searchAgents(search)
                        Text("\(list.count) 个")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textDim)
                            .padding(.horizontal, 16)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(list) { a in
                                NavigationLink(destination: AgentChatView(agent: a)) {
                                    AgentCard(agent: a)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("智能体")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundColor(Theme.accent2)
                Text("全部来自官方接口，实时更新")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSub)
            }
            Text("首次使用需在「设置」里填大模型 API，否则聊天发不出去")
                .font(.system(size: 11))
                .foregroundColor(Theme.textDim)
        }
        .padding(.horizontal, 16)
    }
}

struct AgentAvatar: View {
    let agent: Agent
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Theme.stableGrad(agent.name)
            if let u = URL(string: agent.logo), agent.logo.lowercased().hasPrefix("http") {
                AsyncImage(url: u) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Text(String(agent.name.prefix(1)))
                            .font(.system(size: size * 0.4, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            } else {
                Text(String(agent.name.prefix(1)))
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

struct AgentCard: View {
    let agent: Agent

    var body: some View {
        HStack(spacing: 10) {
            AgentAvatar(agent: agent, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                Text(agent.desc.isEmpty ? "AI 智能体" : agent.desc)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textDim)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 58)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.04), lineWidth: 0.5)
        )
    }
}

// MARK: - 智能体对话

struct AgentChatView: View {
    let agent: Agent

    @EnvironmentObject var favorites: Favorites
    @Environment(\.presentationMode) var presentation

    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var sending = false
    @State private var systemPrompt = ""
    @State private var loadError = ""
    @State private var loadingDetail = true
    @State private var showSettings = false

    private let llm = LLMClient.shared

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                // 头部
                HStack(spacing: 12) {
                    Button { presentation.wrappedValue.dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Theme.text)
                    }
                    AgentAvatar(agent: agent, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(agent.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.text)
                            .lineLimit(1)
                        Text(headerSub)
                            .font(.system(size: 9))
                            .foregroundColor(loadError.isEmpty ? Theme.textDim : Theme.warn)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        favorites.toggleAgent(agent.id)
                    } label: {
                        Image(systemName: favorites.agentIDs.contains(agent.id) ? "star.fill" : "star")
                            .foregroundColor(favorites.agentIDs.contains(agent.id) ? Theme.warn : Theme.textSub)
                    }
                    Menu {
                        Button { showSettings = true } label: {
                            Label("模型设置", systemImage: "gearshape")
                        }
                        Button {
                            messages.removeAll()
                        } label: {
                            Label("清空对话", systemImage: "trash")
                        }
                        Button {
                            Task { await loadDetail(force: true) }
                        } label: {
                            Label("刷新角色设定", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundColor(Theme.textSub)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 54)
                .background(Theme.bgElev)

                // 消息
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            introCard

                            ForEach(messages) { m in
                                MessageBubble(msg: m)
                                    .id(m.id)
                            }

                            if sending && (messages.last?.text.isEmpty ?? true) {
                                TypingIndicator()
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last {
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                // 输入
                inputBar
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if messages.isEmpty { Task { await loadDetail() } }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private var headerSub: String {
        if loadingDetail { return "正在加载角色设定…" }
        if !loadError.isEmpty { return loadError }
        if !LLMClient.shared.isConfigured { return "未配置大模型，去设置里填" }
        return systemPrompt.isEmpty ? "自由对话" : "角色设定已加载"
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AgentAvatar(agent: agent, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(agent.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.text)
                    Text(agent.desc)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textSub)
                }
            }

            if !agent.samplePrompts.isEmpty {
                Text("试试这样问：")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textDim)
                FlowChips(items: Array(agent.samplePrompts.prefix(4))) { s in
                    input = s
                    send()
                }
            }

            if let notice = detailNotice, !notice.isEmpty {
                Text(notice)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textDim)
                    .lineLimit(3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
    }

    @State private var detailNotice: String? = nil

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("说点什么…", text: $input)
                .lineLimit(4)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
                .foregroundColor(Theme.text)

            Button {
                if sending {
                    llm.cancel()
                    sending = false
                } else {
                    send()
                }
            } label: {
                Image(systemName: sending ? "stop.fill" : "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(sending ? Theme.danger : Theme.accent))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.bgElev)
    }

    // MARK: 逻辑

    private func loadDetail(force: Bool = false) async {
        if !force && !systemPrompt.isEmpty { return }
        loadingDetail = true
        loadError = ""
        do {
            let d = try await AgentAPI.detail(aid: agent.aid)
            systemPrompt = d.cleanSystemPrompt
            detailNotice = d.data?.notice
            loadError = ""
        } catch {
            loadError = "角色设定没拉到（" + (error.localizedDescription) + "），先按通用助手聊"
        }
        loadingDetail = false
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }

        input = ""
        messages.append(ChatMessage(role: .user, text: text))

        var assistant = ChatMessage(role: .assistant, text: "", streaming: true)
        messages.append(assistant)
        let idx = messages.count - 1
        sending = true

        let history = Array(messages.dropLast())  // 去掉空助手占位
        let sys = systemPrompt

        _ = llm.stream(system: sys, messages: history, onDelta: { delta in
            if idx < self.messages.count {
                self.messages[idx].text += delta
            }
        }, onDone: { err in
            self.sending = false
            if idx < self.messages.count {
                self.messages[idx].streaming = false
                if let e = err, self.messages[idx].text.isEmpty {
                    self.messages[idx].text = "⚠️ " + e.localizedDescription
                }
            }
        })
    }
}

// MARK: - 气泡

struct MessageBubble: View {
    let msg: ChatMessage

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if msg.role == .assistant {
                Image(systemName: "sparkles")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.accent2)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Theme.cardHi))
            } else {
                Spacer(minLength: 40)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(msg.text.isEmpty && msg.streaming ? " " : msg.text)
                    .font(.system(size: 14))
                    .foregroundColor(msg.role == .user ? .white : Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                if msg.streaming && !msg.text.isEmpty {
                    Text("▌")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.accent)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(msg.role == .user ? Theme.accent : Theme.card)
            )

            if msg.role == .user { Spacer(minLength: 0) }
            else { Spacer(minLength: 40) }
        }
    }
}

struct TypingIndicator: View {
    @State private var phase = 0
    private let timer = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(Theme.textDim)
                    .frame(width: 6, height: 6)
                    .opacity(phase == i ? 1.0 : 0.3)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .frame(maxWidth: .infinity, alignment: .leading)
        .onReceive(timer) { _ in phase = (phase + 1) % 3 }
    }
}

// MARK: - 标签流

struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, s in
                Button { onTap(s) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.accent)
                        Text(s)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSub)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.bgElev))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
