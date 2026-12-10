import SwiftUI
import WebKit

// MARK: - 通用 WebView（加载远程微应用）

struct WebAppView: View {
    let app: MicroApp
    @EnvironmentObject var favorites: Favorites
    @Environment(\.presentationMode) var presentation
    @StateObject private var vm = WebViewModel()
    @State private var progress: Double = 0
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var title = ""
    @State private var showShare = false
    @State private var loadFailed = false
    @State private var errorText = ""

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                // 顶部工具条
                toolbar

                // 进度
                if progress > 0 && progress < 1 {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(Theme.brandGrad)
                            .frame(width: geo.size.width * CGFloat(progress), height: 2)
                    }
                    .frame(height: 2)
                }

                // 内容
                ZStack {
                    WebContainer(vm: vm,
                                 progress: $progress,
                                 canGoBack: $canGoBack,
                                 canGoForward: $canGoForward,
                                 title: $title,
                                 loadFailed: $loadFailed,
                                 errorText: $errorText)

                    if loadFailed {
                        errorView
                    }
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            vm.load(app.cleanURL, desktop: AppSettings.shared.desktopMode)
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [URL(string: app.cleanURL) ?? URL(string: "https://example.com")!])
        }
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            Button {
                presentation.wrappedValue.dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Theme.text)
            }

            Spacer()

            VStack(spacing: 1) {
                Text(title.isEmpty ? app.name : title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                Text(app.host)
                    .font(.system(size: 9))
                    .foregroundColor(Theme.textDim)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                if canGoBack { vm.goBack() }
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 15))
                    .foregroundColor(canGoBack ? Theme.text : Theme.textDim.opacity(0.4))
            }

            Button {
                if canGoForward { vm.goForward() }
            } label: {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 15))
                    .foregroundColor(canGoForward ? Theme.text : Theme.textDim.opacity(0.4))
            }

            Button {
                vm.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.text)
            }

            Menu {
                Button {
                    favorites.toggleApp(app.id)
                } label: {
                    Label(favorites.appIDs.contains(app.id) ? "取消收藏" : "收藏",
                          systemImage: favorites.appIDs.contains(app.id) ? "star.slash" : "star")
                }
                Button { vm.toggleDesktop() } label: {
                    Label("桌面版网站", systemImage: "desktopcomputer")
                }
                Button { showShare = true } label: {
                    Label("分享", systemImage: "square.and.arrow.up")
                }
                Button {
                    if let u = URL(string: app.cleanURL) {
                        UIApplication.shared.open(u)
                    }
                } label: {
                    Label("在 Safari 打开", systemImage: "safari")
                }
                Button { vm.reload() } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 17))
                    .foregroundColor(Theme.text)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(Theme.bgElev)
    }

    private var errorView: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundColor(Theme.warn)
            Text("这个网站打不开")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.text)
            Text(errorText.isEmpty ? "可能已下线、被墙，或需要登录" : errorText)
                .font(.system(size: 12))
                .foregroundColor(Theme.textSub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            HStack(spacing: 12) {
                Button {
                    loadFailed = false
                    vm.reload()
                } label: {
                    Text("重试")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 24)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.accent))
                }
                Button {
                    if let u = URL(string: app.cleanURL) {
                        UIApplication.shared.open(u)
                    }
                } label: {
                    Text("Safari")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Theme.text)
                        .padding(.horizontal, 24)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }
}

// MARK: - ViewModel

final class WebViewModel: ObservableObject {
    var webView: WKWebView?
    private var desktop = false

    func load(_ urlString: String, desktop: Bool = false) {
        self.desktop = desktop
        guard let url = URL(string: urlString) else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 25
        req.setValue(mobileUA, forHTTPHeaderField: "User-Agent")
        webView?.load(req)
    }

    func reload() { webView?.reload() }
    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }

    func toggleDesktop() {
        desktop.toggle()
        if let wv = webView {
            wv.customUserAgent = desktop ? desktopUA : mobileUA
            wv.reload()
        }
    }

    private var mobileUA: String { desktop ? desktopUA : WebUA.mobile }
    private var desktopUA: String { WebUA.desktop }
}

enum WebUA {
    /// 伪装成原版安卓机的 UA（很多国内站点对 iOS 给残废页面）
    static let mobile = "Mozilla/5.0 (Linux; Android 13; SM-G991B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
    static let desktop = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
}

// MARK: - UIViewRepresentable 包装

struct WebContainer: UIViewRepresentable {
    let vm: WebViewModel
    @Binding var progress: Double
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var title: String
    @Binding var loadFailed: Bool
    @Binding var errorText: String

    func makeCoordinator() -> Coord { Coord(self) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true

        // 持久化 Cookie / 登录态
        cfg.websiteDataStore = .default()

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = true
        wv.allowsLinkPreview = true
        wv.customUserAgent = WebUA.mobile
        wv.backgroundColor = UIColor(Theme.bg)
        wv.isOpaque = false
        wv.scrollView.backgroundColor = UIColor(Theme.bg)

        context.coordinator.progressObs = wv.observe(\.estimatedProgress, options: [.new]) { w, _ in
            DispatchQueue.main.async { self.progress = w.estimatedProgress }
        }
        context.coordinator.backObs = wv.observe(\.canGoBack, options: [.new]) { w, _ in
            DispatchQueue.main.async { self.canGoBack = w.canGoBack }
        }
        context.coordinator.fwdObs = wv.observe(\.canGoForward, options: [.new]) { w, _ in
            DispatchQueue.main.async { self.canGoForward = w.canGoForward }
        }
        context.coordinator.titleObs = wv.observe(\.title, options: [.new]) { w, _ in
            DispatchQueue.main.async { self.title = w.title ?? "" }
        }

        vm.webView = wv
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coord) {
        coordinator.progressObs = nil
        coordinator.backObs = nil
        coordinator.fwdObs = nil
        coordinator.titleObs = nil
    }

    final class Coord: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: WebContainer
        var progressObs: NSKeyValueObservation?
        var backObs: NSKeyValueObservation?
        var fwdObs: NSKeyValueObservation?
        var titleObs: NSKeyValueObservation?

        init(_ parent: WebContainer) { self.parent = parent }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.loadFailed = false
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.loadFailed = false
            parent.progress = 1.0
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handle(error)
        }

        private func handle(_ error: Error) {
            let ns = error as NSError
            // 用户主动取消不算错
            if ns.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.loadFailed = true
                self.parent.errorText = ns.localizedDescription
            }
        }

        // 新窗口用同一个 webView 打开
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        // alert / confirm / prompt
        func webView(_ webView: WKWebView,
                     runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo,
                     completionHandler: @escaping () -> Void) {
            guard let vc = UIApplication.shared.windows.first?.rootViewController else {
                completionHandler(); return
            }
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
            vc.present(a, animated: true)
        }

        func webView(_ webView: WKWebView,
                     runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo,
                     completionHandler: @escaping (Bool) -> Void) {
            guard let vc = UIApplication.shared.windows.first?.rootViewController else {
                completionHandler(false); return
            }
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
            vc.present(a, animated: true)
        }
    }
}

// MARK: - 分享面板

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
