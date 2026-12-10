import Foundation
import SwiftUI

// MARK: - 通用错误

struct NetError: LocalizedError {
    let msg: String
    var errorDescription: String? { msg }
}

// MARK: - 1foo 智能体详情

struct AgentDetail: Decodable {
    struct DataPart: Decodable {
        var agent_id: String?
        var notice: String?
        var system_prompt: String?
    }
    var code: Int
    var msg: String?
    var data: DataPart?

    /// 从 system_prompt 里剥掉 ``` 包裹和 "System Prompt:" 前缀
    var cleanSystemPrompt: String {
        guard var s = data?.system_prompt else { return "" }
        s = s.replacingOccurrences(of: "System Prompt:", with: "")
        s = s.replacingOccurrences(of: "```", with: "")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum AgentAPI {
    static let base = "http://api.1foo.com/ai_agent"

    /// 拉单个智能体的详情（含 system_prompt）
    static func detail(aid: String) async throws -> AgentDetail {
        guard var c = URLComponents(string: "\(base)/details.php") else {
            throw NetError(msg: "URL 拼接失败")
        }
        c.queryItems = [URLQueryItem(name: "agent_id", value: aid)]
        guard let url = c.url else { throw NetError(msg: "URL 非法") }

        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.setValue(WebUA.mobile, forHTTPHeaderField: "User-Agent")

        let (data, _) = try await URLSession.shared.data(for: req)
        let d = try JSONDecoder().decode(AgentDetail.self, from: data)
        if d.code != 200 { throw NetError(msg: d.msg ?? "接口返回 \(d.code)") }
        return d
    }

    /// 实时搜索（备用：内置 712 条已够用，这个是补充）
    static func search(keyword: String, page: Int = 1) async throws -> [Agent] {
        var c = URLComponents(string: "\(base)/search.php")!
        c.queryItems = [
            URLQueryItem(name: "keyword", value: keyword),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "per_page", value: "100"),
        ]
        var req = URLRequest(url: c.url!)
        req.timeoutInterval = 20
        req.setValue(WebUA.mobile, forHTTPHeaderField: "User-Agent")

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dd = root["data"] as? [String: Any],
              let rows = dd["data"] as? [[String: Any]] else {
            return []
        }
        return rows.compactMap { r in
            guard let aid = r["aid"] as? String else { return nil }
            return Agent(aid: aid,
                         name: r["name"] as? String ?? "",
                         desc: r["description"] as? String ?? "",
                         logo: r["logo"] as? String ?? "",
                         created: r["created_at"] as? String,
                         prompts: r["sample_prompts"] as? String,
                         tag: r["tag"] as? String)
        }
    }
}

// MARK: - LLM 对话（OpenAI 兼容，流式）

struct ChatMessage: Identifiable, Equatable {
    enum Role: String { case system, user, assistant }
    var id = UUID()
    var role: Role
    var text: String
    var streaming: Bool = false
}

final class LLMClient: NSObject {
    static let shared = LLMClient()

    /// 配置是否齐备
    var isConfigured: Bool {
        let c = AppSettings.shared
        return !c.llmBase.isEmpty && !c.llmKey.isEmpty && !c.llmModel.isEmpty
    }

    private var buffer = ""
    private var onDelta: ((String) -> Void)?
    private var onDone: ((Error?) -> Void)?
    private var task: URLSessionDataTask?
    private var session: URLSession!
    private var acc = ""

    override init() {
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }

    /// 发起流式对话
    func stream(system: String, messages: [ChatMessage],
                onDelta: @escaping (String) -> Void,
                onDone: @escaping (Error?) -> Void) -> Bool {
        let s = AppSettings.shared
        guard s.llmReady else {
            onDone(NetError(msg: "还没配置大模型，去「我的 → 设置」里填 API"))
            return false
        }
        guard var base = URL(string: s.llmBase) else {
            onDone(NetError(msg: "API 地址格式不对"))
            return false
        }
        if !base.absoluteString.hasSuffix("/chat/completions") {
            base = base.appendingPathComponent("chat/completions")
        }

        var body: [String: Any] = [
            "model": s.llmModel,
            "messages": buildMessages(system: system, history: messages),
            "stream": true,
        ]
        // 部分模型需要显式温度
        body["temperature"] = 0.7

        var req = URLRequest(url: base)
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(s.llmKey)", forHTTPHeaderField: "Authorization")
        req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        self.onDelta = onDelta
        self.onDone = onDone
        self.buffer = ""
        self.acc = ""

        task = session.dataTask(with: req)
        task?.resume()
        return true
    }

    func cancel() {
        task?.cancel()
        task = nil
        onDone = nil
        onDelta = nil
    }

    private func buildMessages(system: String, history: [ChatMessage]) -> [[String: String]] {
        var arr: [[String: String]] = []
        if !system.isEmpty {
            arr.append(["role": "system", "content": system])
        }
        for m in history where m.role != .system {
            let t = m.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { continue }
            arr.append(["role": m.role.rawValue, "content": t])
        }
        return arr
    }

    /// 解析一行 SSE
    private func handleLine(_ line: String) {
        let l = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard l.hasPrefix("data:") else { return }
        let payload = l.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if payload == "[DONE]" { return }
        guard let d = payload.data(using: .utf8) else { return }
        guard let raw = try? JSONSerialization.jsonObject(with: d),
              let obj = raw as? [String: Any] else { return }

        // 标准 OpenAI 格式
        if let choices = obj["choices"] as? [[String: Any]],
           let first = choices.first {
            if let delta = first["delta"] as? [String: Any],
               let c = delta["content"] as? String {
                acc += c
                DispatchQueue.main.async { self.onDelta?(c) }
            }
            // 某些网关把内容放在 message 里
            if let msg = first["message"] as? [String: Any],
               let c = msg["content"] as? String, !c.isEmpty, acc.isEmpty {
                acc = c
                DispatchQueue.main.async { self.onDelta?(c) }
            }
        }
        // 错误体
        if let err = obj["error"] as? [String: Any],
           let m = err["message"] as? String {
            DispatchQueue.main.async { self.onDone?(NetError(msg: m)) }
            task?.cancel()
        }
    }
}

extension LLMClient: URLSessionDataDelegate {
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let chunk = String(data: data, encoding: .utf8) else { return }
        buffer += chunk
        while let idx = buffer.firstIndex(of: "\n") {
            let line = String(buffer[buffer.startIndex..<idx])
            buffer = String(buffer[buffer.index(after: idx)...])
            handleLine(line)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        // 处理残余
        if !buffer.isEmpty { handleLine(buffer); buffer = "" }

        DispatchQueue.main.async {
            if let e = error as NSError?, e.code == NSURLErrorCancelled {
                self.onDone?(nil)
            } else if let e = error {
                self.onDone?(e)
            } else {
                self.onDone?(nil)
            }
            self.onDone = nil
            self.onDelta = nil
        }
    }
}

// MARK: - 百度 AI（图像处理）

enum BaiduAI {
    static let tokenURL = "https://aip.baidubce.com/oauth/2.0/token"
    static let apiBase  = "https://aip.baidubce.com/rest/2.0"

    /// 取 access_token（缓存 25 天）
    static func token() async throws -> String {
        let s = AppSettings.shared
        let now = Date().timeIntervalSince1970
        if !s.baiduToken.isEmpty && s.baiduExpire > now + 60 {
            return s.baiduToken
        }
        guard var c = URLComponents(string: tokenURL) else { throw NetError(msg: "token URL 非法") }
        c.queryItems = [
            URLQueryItem(name: "grant_type", value: "client_credentials"),
            URLQueryItem(name: "client_id", value: s.baiduAK),
            URLQueryItem(name: "client_secret", value: s.baiduSK),
        ]
        var req = URLRequest(url: c.url!)
        req.httpMethod = "POST"
        req.timeoutInterval = 20

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NetError(msg: "token 返回无法解析")
        }
        if let err = obj["error_description"] as? String {
            throw NetError(msg: "百度凭证错误：\(err)")
        }
        guard let tk = obj["access_token"] as? String else {
            throw NetError(msg: "没拿到 access_token")
        }
        let exp = (obj["expires_in"] as? Double) ?? 2592000
        s.baiduToken = tk
        s.baiduExpire = now + exp
        return tk
    }

    enum ImageOp: String {
        case inpaint   = "image-process/v1/inpainting"              // 擦水印
        case upscale   = "image-process/v1/image_definition_enhance" // 无损放大
        case quality   = "image-process/v1/image_quality_enhance"    // 画质增强
        case deBlur    = "image-process/v1/stretch_restore"          // 去模糊
        case skySeg    = "image-process/v1/sky_seg"                  // 天空分割
        case dehaze    = "image-process/v1/dehaze"                   // 去雾
        case colorize  = "image-process/v1/colourize"                // 黑白上色
        case anime     = "image-process/v1/selfie_anime"             // 人像动漫化
        case style     = "image-process/v1/style_trans"              // 风格转换
        case contrast  = "image-process/v1/contrast_enhance"         // 对比度增强
        case colorEnh  = "image-process/v1/color_enhance"            // 色彩增强

        var title: String {
            switch self {
            case .inpaint:  return "擦除水印"
            case .upscale:  return "无损放大"
            case .quality:  return "画质增强"
            case .deBlur:   return "去模糊"
            case .skySeg:   return "天空抠图"
            case .dehaze:   return "去雾"
            case .colorize: return "黑白上色"
            case .anime:    return "动漫化"
            case .style:    return "风格转换"
            case .contrast: return "对比增强"
            case .colorEnh: return "色彩增强"
            }
        }
    }

    /// 调百度图像处理，返回结果图
    static func process(_ op: ImageOp, image: UIImage, extra: [String: String] = [:]) async throws -> UIImage {
        let tk = try await token()

        guard var c = URLComponents(string: "\(apiBase)/\(op.rawValue)") else {
            throw NetError(msg: "API URL 非法")
        }
        c.queryItems = [URLQueryItem(name: "access_token", value: tk)]

        guard let jpeg = image.jpegData(compressionQuality: 0.92) else {
            throw NetError(msg: "图片编码失败")
        }

        var body = "image=\(jpeg.base64EncodedString().urlEncoded())"
        for (k, v) in extra {
            body += "&\(k)=\(v.urlEncoded())"
        }

        var req = URLRequest(url: c.url!)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NetError(msg: "返回无法解析")
        }

        // 有 error 字段
        if let code = obj["error_code"] as? Int, code != 0 {
            let m = obj["error_msg"] as? String ?? "code \(code)"
            throw NetError(msg: baiduErrorHint(code, m))
        }

        // 结果可能直接是图片，也可能是 base64 字段
        if let b64 = obj["image"] as? String,
           let d = Data(base64Encoded: b64),
           let img = UIImage(data: d) {
            return img
        }
        if let b64 = obj["foreground"] as? String,
           let d = Data(base64Encoded: b64),
           let img = UIImage(data: d) {
            return img
        }
        if let b64 = obj["result"] as? String,
           let d = Data(base64Encoded: b64),
           let img = UIImage(data: d) {
            return img
        }

        // 如果返回的就是原始图片字节
        if let img = UIImage(data: data) { return img }

        throw NetError(msg: "接口没返回图片，可能这张图不被支持")
    }

    static func baiduErrorHint(_ code: Int, _ msg: String) -> String {
        switch code {
        case 216100: return "图片格式不支持或过大"
        case 216101: return "缺少参数"
        case 216201: return "图片尺寸不合规"
        case 216202: return "图片大小超限（建议 < 4MB）"
        case 216203: return "图片解码失败"
        case 216630: return "识别失败，换张图试试"
        case 17:     return "每天调用量超限"
        case 18:     return "QPS 超限，慢一点"
        case 19:     return "请求总量超限"
        case 110:    return "access_token 失效，重进页面"
        case 111:    return "access_token 过期"
        case 100:    return "AK 无效"
        case 6:      return "没有这个接口的权限，去百度智能云开通"
        default:     return "\(msg)（code \(code)）"
        }
    }
}

// MARK: - 人脸融合（face_merge）

extension BaiduAI {
    /// 百度人脸融合：把 target 的脸融到 template 上
    static func faceMerge(template: UIImage, target: UIImage, grade: Double) async throws -> UIImage {
        let tk = try await token()

        guard var c = URLComponents(string: "\(apiBase)/image-process/v1/face_merge") else {
            throw NetError(msg: "API URL 非法")
        }
        c.queryItems = [URLQueryItem(name: "access_token", value: tk)]

        guard let tData = template.jpegData(compressionQuality: 0.92),
              let gData = target.jpegData(compressionQuality: 0.92) else {
            throw NetError(msg: "图片编码失败")
        }

        var body = "image_template=\(tData.base64EncodedString().urlEncoded())"
        body += "&image_target=\(gData.base64EncodedString().urlEncoded())"
        body += "&merge_grade=\(String(format: "%.2f", grade))"
        body += "&quality=0.9"

        var req = URLRequest(url: c.url!)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NetError(msg: "返回无法解析")
        }

        if let code = obj["error_code"] as? Int, code != 0 {
            let m = obj["error_msg"] as? String ?? "code \(code)"
            // face_merge 特有的错误码
            switch code {
            case 216500: throw NetError(msg: "没检测到人脸，换张正脸清晰照")
            case 216501: throw NetError(msg: "模板图没检测到人脸")
            case 216502: throw NetError(msg: "目标图没检测到人脸")
            case 216503: throw NetError(msg: "人脸角度太偏，用正脸")
            case 216600: throw NetError(msg: "两张脸差异过大，融合失败")
            default: throw NetError(msg: baiduErrorHint(code, m))
            }
        }

        // 返回结构：{"result": {"merge_image": "..."}}
        if let result = obj["result"] as? [String: Any],
           let b64 = result["merge_image"] as? String,
           let d = Data(base64Encoded: b64),
           let img = UIImage(data: d) {
            return img
        }
        // 有些版本直接给 image
        if let b64 = obj["image"] as? String,
           let d = Data(base64Encoded: b64),
           let img = UIImage(data: d) {
            return img
        }

        throw NetError(msg: "接口没返回合成图")
    }
}

extension String {
    func urlEncoded() -> String {
        addingPercentEncoding(withAllowedCharacters: .alphanumerics
            .union(CharacterSet(charactersIn: "-._~"))) ?? self
    }
}
