# 小喵复刻 iOS · 无 Mac 构建指南

> 没有 Mac 也能出 IPA。GitHub 提供免费的 macOS 虚拟机，编译在云上跑，你只管下载。

---

## 全流程（3 步，约 10 分钟）

```
你的 Windows  ──push──▶  GitHub  ──Actions──▶  未签名 IPA
                                                    │
                            SideStore 自签 ◀─────────┘
                                    │
                                iPhone 桌面
```

---

## 第 0 步：准备三样东西

| 需要什么 | 怎么拿 |
|---|---|
| GitHub 账号 | https://github.com/signup |
| 一个**空仓库** | GitHub 右上角 + → New repository → 名字随意，**不要**勾 README |
| Personal Access Token | Settings → Developer settings → Personal access tokens → Tokens (classic) → Generate new token → 勾 `repo` + `workflow` → 复制 `ghp_xxx` |

> Token 只显示一次，先存记事本。

---

## 第 1 步：推代码

打开 PowerShell，粘贴（把两个尖括号内容换掉）：

```powershell
cd D:\A\scripts\xiaomiao-replica
.\push.ps1 -Repo "你的用户名/仓库名" -Token "ghp_你的token"
```

看到 `=== 完成 ===` 就成了。

---

## 第 2 步：等云编译

浏览器打开：

```
https://github.com/你的用户名/仓库名/actions
```

会看到一个黄色小圆点转圈，等 3~6 分钟变成 ✅。

- 第一次跑要下 5 个 SPM 包，慢一点正常
- 红了就点进去看 `编译（不签名）` 那步的日志，把报错贴给我

---

## 第 3 步：下载 IPA

**方式 A（推荐，手机能直接点）**

每次手动触发构建都会自动发一个 Release：

```
https://github.com/你的用户名/仓库名/releases
```

点最新的 `小喵复刻 build N`，下载 `XiaomiaoReplica-unsigned.ipa`。

**方式 B（Artifacts）**

Actions → 点进最新 run → 页面底部 `Artifacts` → 下载 `XiaomiaoReplica-ipa-N.zip` → 解压得 `.ipa`。

---

## 第 4 步：装到 iPhone

### 如果你有 SideStore（推荐）

1. iPhone 上把 `.ipa` 存到「文件」App
2. SideStore → `+` → 选文件 → 安装
3. 首次要信任证书：设置 → 通用 → VPN与设备管理 → 信任

### 如果你有 AltStore

AltServer（Windows 版）→ 托盘图标 → Install .ipa

### 如果你想用 Xcode 装（有 Mac 的朋友借一下）

```bash
ios-deploy --bundle Payload/XiaomiaoReplica.app
```

---

## 关键坑位

### ⚠️ 免费账号 7 天过期

用免费 Apple ID 签的 App，**7 天后打不开**。解决：

- SideStore 开「后台刷新」，每隔几天自动续签
- 或者每次构建完重新装一遍（IPA 一直在 Release 里）

### ⚠️ Bundle ID 冲突

`project.yml` 里的 `com.mydear.xiaomiao` 是你独一份。如果 SideStore 报重复，改这里：

```yaml
PRODUCT_BUNDLE_IDENTIFIER: com.你的名字.xiaomiao
```

改完重新 push，等新构建。

### ⚠️ 后台播放 entitlement

`UIBackgroundModes: audio` 在免费签名下可能被剥离。表现是：锁屏后白噪音停了。

这不是 bug，是限制。想要真后台，得用付费开发者账号（$99/年）。

### ⚠️ 首次打开闪退

大概率是 SPM 包没链上。检查 Actions 日志里有没有：

```
error: Unable to resolve package dependency
```

有的话把 `project.yml` 里对应的包删掉重推。

---

## 各个文件干什么

| 文件 | 作用 |
|---|---|
| `project.yml` | XcodeGen 配置，`.xcodeproj` 由它生成，**不要手动改工程文件** |
| `.github/workflows/build-ios.yml` | 云编译脚本 |
| `push.ps1` |（上一级目录）一键推送 |
| `XiaomiaoReplica/` | 全部 Swift 源码 |
| `XiaomiaoReplica/Resources/h5/` | 8 个小游戏，从 APK 直搬 |

---

## 本地预览（不装 iPhone 也能看）

装个 Xcode 都做不到的话，退而求其次：

1. 下载 [SwiftFiddle](https://swiftfiddle.com) 跑单文件逻辑验证
2. 或者只跑 BFF：

```powershell
cd D:\A\scripts\xiaomiao-replica\bff
node server.mjs
```

浏览器开 `http://127.0.0.1:8790/crypto/selftest` 看签名对不对。

---

## 备选方案（不想用 GitHub）

| 方案 | 成本 | 说明 |
|---|---|---|
| MacStadium | $99/月 | 真 Mac 云主机，SSH 进去随便搞 |
| Codemagic | 免费 500 分钟/月 | 图形化 CI，比 Actions 好调试，但要注册 |
| 借一台 Mac | 免费 | 装个 Xcode 就行，10 分钟出包 |
| 淘宝代编译 | 20~50 元 | 把工程打包发过去，人家帮你签好寄回来 |

---

## 出问题了怎么办

把这三样贴给我：

1. Actions 页面的失败日志（截 `编译（不签名）` 那一步）
2. `project.yml` 当前内容
3. 报错那一行的上下文

我直接给你改。
