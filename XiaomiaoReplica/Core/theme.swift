import SwiftUI

// MARK: - 设计系统（对齐原版深色质感）

enum Theme {
    // 背景
    static let bg        = Color(hex: "#0F1115")
    static let bgElev    = Color(hex: "#171A21")
    static let card      = Color(hex: "#1E222B")
    static let cardHi    = Color(hex: "#262B36")

    // 文字
    static let text      = Color(hex: "#E8EAF0")
    static let textSub   = Color(hex: "#9AA1B0")
    static let textDim   = Color(hex: "#6B7280")

    // 强调
    static let accent    = Color(hex: "#63A0FF")
    static let accent2   = Color(hex: "#A78BFA")
    static let success   = Color(hex: "#4ADE80")
    static let danger    = Color(hex: "#F87171")
    static let warn      = Color(hex: "#FBBF24")

    // 品牌渐变
    static let brandGrad = LinearGradient(
        colors: [Color(hex: "#63A0FF"), Color(hex: "#A78BFA")],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let hotGrad = LinearGradient(
        colors: [Color(hex: "#FF6B6B"), Color(hex: "#FF8E53")],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static func grad(_ colors: [String]) -> LinearGradient {
        let cs = colors.isEmpty
            ? [Color(hex: "#63A0FF"), Color(hex: "#A78BFA")]
            : colors.map { Color(hex: $0) }
        return LinearGradient(colors: cs, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 根据字符串稳定生成渐变色（图标兜底用）
    static func stableGrad(_ seed: String) -> LinearGradient {
        var h: UInt32 = 2166136261
        for b in seed.utf8 {
            h ^= UInt32(b)
            h = h &* 16777619
        }
        let hue = Double(h % 360) / 360.0
        let c1 = Color(hue: hue, saturation: 0.55, brightness: 0.85)
        let c2 = Color(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1.0),
                       saturation: 0.70, brightness: 0.55)
        return LinearGradient(colors: [c1, c2],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 {
            s = s.map { "\($0)\($0)" }.joined()
        }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - 通用组件

struct IconBadge: View {
    let url: String
    let name: String
    var size: CGFloat = 48
    var radius: CGFloat = 12

    var body: some View {
        ZStack {
            Theme.stableGrad(name)
            if let u = URL(string: url), !url.isEmpty, url.lowercased().hasPrefix("http") {
                AsyncImage(url: u) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().scaledToFill()
                    default:
                        Text(String(name.prefix(1)))
                            .font(.system(size: size * 0.42, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            } else {
                Text(String(name.prefix(1)))
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
        )
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Theme.text)
            Spacer()
            if let t = trailing {
                Button(action: { action?() }) {
                    HStack(spacing: 2) {
                        Text(t).font(.system(size: 13))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(Theme.textSub)
                }
            }
        }
    }
}

/// 原版风格的卡片
struct SoftCard<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.05), lineWidth: 0.5)
            )
    }
}

/// 空状态
struct EmptyHint: View {
    let icon: String
    let title: String
    var sub: String? = nil

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .light))
                .foregroundColor(Theme.textDim)
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Theme.textSub)
            if let s = sub {
                Text(s)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.textDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }
}
