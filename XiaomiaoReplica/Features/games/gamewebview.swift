import SwiftUI
import WebKit

// MARK: - 本地 H5 游戏容器（完全离线）

struct GameWebView: View {
    let game: LocalGame
    @Environment(\.presentationMode) var presentation
    @State private var progress: Double = 0
    @State private var reloadToken = UUID()
    @State private var notFound = false

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Button { presentation.wrappedValue.dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Theme.text)
                    }
                    Spacer()
                    VStack(spacing: 1) {
                        Text(game.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.text)
                        Text(game.subtitle)
                            .font(.system(size: 9))
                            .foregroundColor(Theme.textDim)
                    }
                    Spacer()
                    Button {
                        reloadToken = UUID()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15))
                            .foregroundColor(Theme.text)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(Theme.bgElev)

                if progress > 0 && progress < 1 {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(Theme.grad(game.gradient))
                            .frame(width: geo.size.width * CGFloat(progress), height: 2)
                    }
                    .frame(height: 2)
                }

                if notFound {
                    VStack(spacing: 12) {
                        Image(systemName: "questionmark.folder")
                            .font(.system(size: 40))
                            .foregroundColor(Theme.textDim)
                        Text("找不到 \(game.folder)/\(game.entry)")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSub)
                        Text("资源没打进包里，检查 project.yml 的 resources 配置")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textDim)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    LocalGameContainer(game: game,
                                       progress: $progress,
                                       notFound: $notFound)
                        .id(reloadToken)
                }
            }
        }
        .navigationBarHidden(true)
        .statusBar(hidden: false)
    }
}

struct LocalGameContainer: UIViewRepresentable {
    let game: LocalGame
    @Binding var progress: Double
    @Binding var notFound: Bool

    func makeCoordinator() -> Coord { Coord(self) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true
        // 本地游戏不需要持久化数据
        cfg.websiteDataStore = .nonPersistent()

        // 不碰私有 KVC（allowFileAccessFromFileURLs 部分 iOS 会崩）
        // loadFileURL(_:allowingReadAccessTo:) 已能让同级资源可读

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.isOpaque = false
        wv.backgroundColor = .black
        wv.scrollView.backgroundColor = .black
        wv.scrollView.bounces = false
        wv.scrollView.isScrollEnabled = true
        wv.allowsBackForwardNavigationGestures = false
        // 禁用长按菜单，玩游戏时别弹出来
        wv.configuration.preferences.isFraudulentWebsiteWarningEnabled = false

        context.coordinator.obs = wv.observe(\.estimatedProgress, options: [.new]) { w, _ in
            DispatchQueue.main.async { self.progress = w.estimatedProgress }
        }

        load(into: wv)
        return wv
    }

    private func load(into wv: WKWebView) {
        // Bundle 里的 h5/<folder>/<entry>
        let subdir = "h5/\(game.folder)"
        let name = (game.entry as NSString).deletingPathExtension
        let ext  = (game.entry as NSString).pathExtension

        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdir) else {
            // 兜底：直接在 Resources 里找
            if let u2 = Bundle.main.url(forResource: name, withExtension: ext) {
                let dir = u2.deletingLastPathComponent()
                wv.loadFileURL(u2, allowingReadAccessTo: dir)
                return
            }
            DispatchQueue.main.async { self.notFound = true }
            return
        }

        let dir = url.deletingLastPathComponent()
        wv.loadFileURL(url, allowingReadAccessTo: dir)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coord) {
        coordinator.obs = nil
        // 停掉定时器 / 音频，防止退出后还在耗电
        uiView.evaluateJavaScript("try{window.__exit=true}catch(e){}")
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
    }

    final class Coord: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: LocalGameContainer
        var obs: NSKeyValueObservation?

        init(_ parent: LocalGameContainer) { self.parent = parent }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async { self.parent.progress = 1.0 }

            // 关闭长按选择、放大镜，避免影响游戏手感
            let js = """
            (function(){
              var s=document.createElement('style');
              s.textContent='*{-webkit-touch-callout:none!important;-webkit-user-select:none!important;user-select:none!important;}';
              document.head && document.head.appendChild(s);
              document.addEventListener('gesturestart', function(e){e.preventDefault();}, {passive:false});
              document.addEventListener('contextmenu', function(e){e.preventDefault();});
            })();
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
        }

        func webView(_ webView: WKWebView,
                     runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo,
                     completionHandler: @escaping () -> Void) {
            guard let vc = UIApplication.shared.windows.first?.rootViewController else {
                completionHandler(); return
            }
            let a = UIAlertController(title: parent.game.title, message: message, preferredStyle: .alert)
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
            let a = UIAlertController(title: parent.game.title, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
            vc.present(a, animated: true)
        }
    }
}
