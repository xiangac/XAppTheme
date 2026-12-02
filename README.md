# XAppTheme

可注册的 SwiftUI 主题与页面背景系统，供多个 App 复用。

宿主 App **先注册**色板 / SVGA / 存储 key，再挂 `ThemeHost`；业务侧用 `Color.themePrimary` 等 token 与 `.appChromeBackground()` 即可跟随主题。

---

## 目录

1. [快速接入](#1-快速接入)
2. [架构与数据流](#2-架构与数据流)
3. [注册 API（XTheme.configure）](#3-注册-apixthemeconfigure)
4. [根容器 ThemeHost](#4-根容器-themehost)
5. [ThemeManager（色板 / 浅深色）](#5-thememanager色板--浅深色)
6. [BackgroundManager（页面背景）](#6-backgroundmanager页面背景)
7. [颜色 Token（Color 扩展）](#7-颜色-tokencolor-扩展)
8. [View 修饰符与背景层](#8-view-修饰符与背景层)
9. [内置设置页](#9-内置设置页)
10. [辅助类型](#10-辅助类型)
11. [常见坑](#11-常见坑)

---

## 1. 快速接入

### 1.1 依赖

`platforms: iOS 18+`，依赖 [SwiftSVGAPlayer](https://github.com/muskspace0806-prog/ZWB_SwiftSVGAPlayer)。

**远程 SPM（推荐）**

Xcode → Package Dependencies → Add Package：

```text
https://github.com/xiangac/XAppTheme.git
```

版本可选 `Up to Next Major` from `1.0.0`，或在 `Package.swift` 中：

```swift
.package(url: "https://github.com/xiangac/XAppTheme.git", from: "1.0.1")
```

**本地 SPM**

Xcode → Add Local：指向本仓库目录；或：

```swift
.package(path: "../XAppTheme")
```

```swift
import XAppTheme
```

### 1.2 启动时注册（必须最先）

在 `App.init` **最前面**调用，且必须在第一次访问 `ThemeManager.shared` / `BackgroundManager.shared` 之前：

```swift
@main
struct MyApp: App {
    @State private var theme: ThemeManager
    @State private var background: BackgroundManager

    init() {
        // ① 注册（色板 + SVGA + 存储）
        XTheme.configure(
            XThemeConfiguration(
                storage: .standard,
                palettes: Self.makePalettes(),
                defaultPaletteId: "sage",
                customPalette: .init(enabled: true, id: "custom", displayName: "自定义"),
                svgaPresets: Self.makeSVGAPresets(),
                strings: .zhHans
            )
        )
        // ② 再拿单例
        _theme = State(initialValue: ThemeManager.shared)
        _background = State(initialValue: BackgroundManager.shared)
    }

    var body: some Scene {
        WindowGroup {
            // ③ 根上包 ThemeHost
            ThemeHost(theme: theme, background: background) {
                ContentView()
            }
        }
    }
}
```

### 1.3 注册色板示例

可用 `ThemePalettes.withSharedLight` / `withSharedDark` 只填主色阶，中性色/错误色走共享默认：

```swift
ThemePalette(
    id: "sage",
    name: "鼠尾草",
    light: ThemePalettes.withSharedLight(
        customBackground: 0xfbf9f4,
        primary: 0x4a654e,
        primaryContainer: 0x8ba88e,
        onPrimaryContainer: 0x233d29,
        primaryFixed: 0xcceace,
        primaryFixedDim: 0xb0ceb2
    ),
    dark: ThemePalettes.withSharedDark(
        customBackground: 0x121410,
        primary: 0x8ba88e,
        primaryContainer: 0x4a654e,
        onPrimaryContainer: 0xcceace,
        primaryFixed: 0x3d5240,
        primaryFixedDim: 0x2f3f32
    )
)
```

### 1.4 注册 SVGA 预设

资源放在 App Bundle（例如 `SVGA/*.svga`）：

```swift
BackgroundSVGAPreset(
    id: "rain",
    name: "细雨绵绵",
    fileName: "rain",          // 不含扩展名
    bundle: .main,
    subdirectory: "SVGA"
)
```

### 1.5 业务页用法摘要

```swift
Text("标题")
    .foregroundColor(.themePrimary)

VStack { ... }
    .zenCardBackground(cornerRadius: 16)
    .paperShadow()

// Push 子页必须自铺背景，否则 NavigationStack 系统底会挡住 ThemeHost
SomeDetailView()
    .appChromeBackground()
    .toolbarBackground(.hidden, for: .navigationBar)

// 设置入口
NavigationLink { XThemePickerView() } label: { Text("主题色") }
NavigationLink { XBackgroundSettingsView() } label: { Text("页面背景") }
```

---

## 2. 架构与数据流

```
App.init
  └─ XTheme.configure(XThemeConfiguration)
        └─ XThemeRegistry（色板 / SVGA / key / 文案）

WindowGroup
  └─ ThemeHost
        ├─ AppBackgroundLayer（根级背景）
        ├─ .environment(ThemeManager / BackgroundManager)
        ├─ .preferredColorScheme / .tint
        └─ Content
              └─ Push 页 .appChromeBackground()（再铺一层，穿透导航栈底色）
```

| 组件 | 职责 |
|------|------|
| `XTheme.configure` | 一次性注入配置，之后 Manager 才可用 |
| `ThemeManager` | 色板 id、自定义色相、浅/深/跟随系统 |
| `BackgroundManager` | 主题色底 / 图 / GIF / 视频 / SVGA + 蒙层 |
| `Color.*` token | 读当前 `tokenColors`，换肤后随 `ThemeHost` 重绘 |
| `XThemePickerView` / `XBackgroundSettingsView` | 可选通用设置 UI |

---

## 3. 注册 API（`XTheme.configure`）

### `XTheme`

| 成员 | 作用 |
|------|------|
| `configure(_:)` | **主入口**。写入 Registry，并重置 `ThemeManager` / `BackgroundManager` 单例。`@MainActor`。重复调用会覆盖配置（适合测试）。 |
| `isConfigured` | 是否已 `configure`。未配置就访问 shared 会 precondition 失败。 |

### `XThemeConfiguration`

| 字段 | 作用 |
|------|------|
| `storage` | UserDefaults 的 key 前缀与字段名（默认 `.standard`） |
| `palettes` | 预设色板列表（**不能为空**；`defaultPaletteId` 必须在其中） |
| `defaultPaletteId` | 无持久化或非法 id 时的回退色板 |
| `customPalette` | 是否开放「自定义色相」；id / 展示名 |
| `svgaPresets` | 内置 SVGA 动画背景列表（可空） |
| `strings` | 设置页等文案（默认 `.zhHans`） |

### `XThemeCustomPaletteConfig`

| 字段 | 作用 |
|------|------|
| `enabled` | `false` 时隐藏色相条，且不可进入自定义 palette |
| `id` | 持久化用 id，默认 `"custom"` |
| `displayName` | 设置页展示名，默认「自定义」 |

### `XThemeStorage` / `XThemeStorageKeys`

| 成员 | 作用 |
|------|------|
| `keyPrefix` | 可选前缀，多 App 同容器时隔离，如 `"myapp"` → `myapp.theme_palette_id` |
| `keys` | 各字段的原始 key 字符串 |
| `.standard` | 包内默认 key 集 |
| `paletteId` / `appearance` / … | 计算后的最终 UserDefaults key |

### `XThemeStrings`

设置页标题与分段文案。默认中文；其它语言传入自定义 `XThemeStrings(...)`。

---

## 4. 根容器 `ThemeHost`

```swift
ThemeHost(theme: ThemeManager.shared, background: BackgroundManager.shared) {
    RootView()
}
```

| 行为 | 说明 |
|------|------|
| 铺 `AppBackgroundLayer` | 登录页、无 NavigationStack 的根场景也能看到背景 |
| `.environment(theme/background)` | 子树可用 `@Environment(ThemeManager.self)` 等 |
| `.preferredColorScheme` | 落实浅/深/跟随系统 |
| `.tint(主色)` | 控件 tint 跟主题；并驱动 `@Observable` 换肤重绘 |
| 同步 `systemColorScheme` | `appearance == .system` 时用来解析深浅 |

---

## 5. `ThemeManager`（色板 / 浅深色）

`@Observable` 单例：`ThemeManager.shared`（须先 `configure`）。

### 状态

| 属性 | 作用 |
|------|------|
| `paletteId` | 当前色板 id（含 `"custom"`）；写入 UserDefaults |
| `customHue` | 自定义色相 0…360；仅 custom 模式参与生成 |
| `appearance` | `.system` / `.light` / `.dark` |
| `systemColorScheme` | 由 `ThemeHost` 写入的环境色 |
| `isCustomPalette` | 是否处于自定义色相模式 |
| `currentPalette` | 当前预设 `ThemePalette`（custom 时回退展示默认板元数据） |
| `paletteDisplayName` | 设置行用的展示名 |
| `isDark` | 综合 appearance + 系统后的深浅 |
| `tokenColors` | **当前应上屏的** `ThemeColors`（Color token 真相源） |
| `preferredColorScheme` | 交给 `.preferredColorScheme` |

### 方法

| 方法 | 作用 |
|------|------|
| `applyCustomHue(_:)` | 进入自定义模式并设置色相（色相条拖拽） |
| `selectPreset(_:)` | 选中预设色板，并把色相条同步到该板主色 |

---

## 6. `BackgroundManager`（页面背景）

`@Observable` `@MainActor` 单例：`BackgroundManager.shared`。

### 模式与媒体

| 类型 / 属性 | 作用 |
|-------------|------|
| `AppBackgroundMode.themeColor` | 用主题渐变底（`customBackground` → `surfaceLow`） |
| `AppBackgroundMode.custom` | 使用自定义媒体 |
| `AppBackgroundMediaKind` | `still` / `gif` / `video` / `svga` |
| `mode` / `mediaKind` | 当前模式与媒体种类（持久化） |
| `scrimOpacity` | 媒体上的可读性蒙层，钳制在 0.35…0.85 |
| `highContrastOverlayEnabled` | 设置开关：复杂背景下加强遮罩 |
| `prefersHighContrastOverlay` | 业务侧（相机/扫码）可读性提示用 |
| `customImage` / `mediaData` / `mediaFileName` | 当前媒体缓存与文件名 |
| `svgaPresetId` | 内置 SVGA 预设 id；大文件只记 id，从 Bundle 播放 |
| `hasCustomMedia` | 是否有可用自定义媒体 |
| `statusText` | 设置行状态文案 |
| `renderToken` | 变化时强制背景层刷新的 id |
| `mediaFileURL` | 落盘文件 URL（视频等） |

### 写入方法

| 方法 | 作用 |
|------|------|
| `setCustomMediaFromImageData(_:)` | 相册 Data：自动识别 GIF，否则压 JPEG 静图 |
| `setCustomStillImage(_:)` | 直接设静态图 |
| `setCustomVideo(from:)` | 实况/视频循环，只落盘 |
| `applySVGAPreset(_:)` | 从注册的 Bundle 预设加载并应用（不复制大文件） |
| `resolveSVGAPresetURL(_:)` | 只读解析预设 URL（预览用，不改当前背景） |
| `clearCustomImage()` | 清媒体并回到主题色底 |
| `useThemeColor()` | 仅切 mode，保留已保存媒体 |
| `useCustomIfAvailable()` | 有媒体时切回 custom |

媒体落盘目录：`Application Support/Backgrounds/`。

### `BackgroundSVGAPreset`

| 字段 | 作用 |
|------|------|
| `id` | 稳定 id（持久化） |
| `name` | UI 展示名 |
| `fileName` | Bundle 内资源名（无 `.svga`） |
| `bundle` / `subdirectory` | 资源位置，默认 `Bundle.main` + `"SVGA"` |

---

## 7. 颜色 Token（`Color` 扩展）

全部为 **computed**，读 `ThemeManager.shared.tokenColors`。换肤后只要 `ThemeHost` 所在树重绘，调用点不用改写法。

### 为何叫 `themePrimary` / `themeSecondary` / `themeMuted`？

SwiftUI 已有 `Color.primary` / `Color.secondary`。若包内再定义同名，经 SPM 导出后会与系统色 **歧义**。因此：

| Token 字段（`ThemeColors`） | SwiftUI 入口 |
|-----------------------------|--------------|
| `primary` | `Color.themePrimary` |
| `secondary` | `Color.themeSecondary` |
| `muted` | `Color.themeMuted` |
| 其它（`primaryContainer`、`surfaceLowest`…） | 同名字段 `Color.primaryContainer` 等 |

### 常用 Token

| Color | 用途 |
|-------|------|
| `themePrimary` | 主色：按钮、强调、选中 |
| `primaryContainer` / `onPrimaryContainer` | 主色容器与其上文字 |
| `primaryFixed` / `primaryFixedDim` | 浅底 / 弱化主色 |
| `themeSecondary` / `secondaryContainer` | 次要信息 |
| `themeMuted` | 弱化说明文字 |
| `tertiary` / `tertiaryFixed` | 点缀 |
| `customBackground` / `onBackground` | 页面底与其上字 |
| `surfaceLowest` … `surfaceHigh` / `surfaceVariant` | 分层表面 |
| `onSurface` / `onSurfaceVariant` | 表面上的字 |
| `cardFill` | `surfaceLowest` 半透明，透出 SVGA/图 |
| `outline` | 描边 |
| `error` / `errorContainer` / `onErrorContainer` | 错误态 |
| `chartSeries` | 图表多色序列 |

### 其它

| API | 作用 |
|-----|------|
| `Color(rgb:opacity:)` | `0xRRGGBB` → SwiftUI Color |
| `Color(hex:)` | 十六进制字符串快捷初始化（业务尽量走 token） |

---

## 8. View 修饰符与背景层

| API | 作用 |
|-----|------|
| `.appChromeBackground()` | 当前页背后再铺 `AppBackgroundLayer`，用于 **Push / 独立 NavigationStack**，避免系统不透明底挡住主题 |
| `.zenCardBackground(cornerRadius:)` | 半透明卡片底（`cardFill`），透出自定义背景 |
| `.paperShadow()` | 轻纸感阴影 |
| `AppBackgroundLayer` | 背景渲染视图（主题渐变或媒体 + 蒙层） |
| `SVGABackgroundView(source:)` | 全屏循环 SVGA（SwiftSVGAPlayer） |
| `AnimatedGIFView` / `LoopingVideoBackgroundView` | GIF / 循环视频 |

Push 页推荐组合：

```swift
.content
.appChromeBackground()
.navigationBarTitleDisplayMode(.inline)
.toolbarBackground(.hidden, for: .navigationBar)
```

---

## 9. 内置设置页

均依赖 `ThemeHost` 注入的 Environment，请放在已配置主题的导航栈内。

### `XThemePickerView`

- 预览当前主色 swatch  
- 色相条（`customPalette.enabled` 时）→ `applyCustomHue`  
- 预设网格 → `selectPreset`  

```swift
NavigationLink { XThemePickerView() } label: { Text("主题色") }
```

### `XBackgroundSettingsView`

- 跟随主题色 / 相册（静图·GIF·实况）/ SVGA 预设  
- 选图与预设先进入 **预览草稿**，点「完成」才写入 `BackgroundManager`  
- 蒙层强度、高对比覆盖层开关  

```swift
NavigationLink { XBackgroundSettingsView() } label: { Text("页面背景") }
```

外观（浅/深）可用 `ThemeManager.appearance` 自行做 Menu；换 App Icon 等请留在宿主 App。

---

## 10. 辅助类型

### `ThemePalette` / `ThemePalettes`

| API | 作用 |
|-----|------|
| `ThemePalette(id:name:light:dark:)` | 一套可切换色板 |
| `colors(dark:)` | 取浅或深 token |
| `ThemePalettes.all` | 已注册预设 |
| `ThemePalettes.resolve(paletteId:dark:customHue:)` | 解析当前 token（含自定义色相） |
| `withSharedLight` / `withSharedDark` | 组装色板时复用中性色 |
| `assembleCustom` | 自定义色相生成时拼完整 `ThemeColors` |

### `ThemeAppearance`

`.system` / `.light` / `.dark`；`title` 为中文文案；`preferredColorScheme` 供根视图使用。

### `ThemePaletteGenerator`

| API | 作用 |
|-----|------|
| `generate(hue:dark:)` | 由色相生成整套 token |
| `hue(fromRGB:)` | 从主色反算色相（同步色相条） |
| `defaultHue` | 无持久化时的默认色相 |

### `BackgroundImageError`

`encodeFailed` / `tooLarge` / `missingPreset`。

---

## 11. 常见坑

1. **未 configure 就访问 shared** → 运行时 precondition。务必在 `App.init` 最前注册。  
2. **`@State private var theme = ThemeManager.shared`** → 属性默认值可能早于 `init` 执行。应先 `configure`，再 `_theme = State(initialValue: .shared)`。  
3. **Push 页发白** → 加 `.appChromeBackground()` + `.toolbarBackground(.hidden, for: .navigationBar)`。  
4. **卡片挡死 SVGA** → 用 `Color.cardFill` / `.zenCardBackground()`，不要用实心 Material 当卡片底。  
5. **不要用 `Color.primary` / `Color.secondary` 当主题色** → 用 `themePrimary` / `themeSecondary`。  
6. **List 仍发白** → 另加 `.scrollContentBackground(.hidden)`。

---

## 最低系统

- iOS 18+  
- Swift 工具链见 `Package.swift`（当前 `swift-tools-version: 6.2`，target 使用 Swift 5 language mode 以兼容 PhotosPicker 等并发边界）
