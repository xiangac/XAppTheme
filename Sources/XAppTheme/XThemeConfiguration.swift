//
//  XThemeConfiguration.swift
//  XAppTheme
//
//  注册入口：App 启动时通过 `XTheme.configure` 注入色板、SVGA、存储 key 与文案。
//  详见仓库根目录 README。
//

import Foundation

// MARK: - XTheme

/// 主题包全局入口。
///
/// ## 调用顺序（必须）
/// 1. `XTheme.configure(...)` —— 写 Registry
/// 2. 再访问 `ThemeManager.shared` / `BackgroundManager.shared`
/// 3. 根视图包 `ThemeHost`
///
/// 未 configure 就访问 shared 会触发 precondition。
public enum XTheme {
    nonisolated(unsafe) private static var configured = false

    /// 是否已成功调用过 `configure`。
    public static var isConfigured: Bool { configured }

    /// 注册整套主题系统。
    ///
    /// - Parameter configuration: 色板、SVGA、存储、文案等一次性注入项。
    /// - Important: 必须在主线程、且在首次使用 Manager 之前调用。
    /// - Note: 重复调用会覆盖 Registry，并清空 Manager 单例（便于测试换配置）。
    @MainActor
    public static func configure(_ configuration: XThemeConfiguration) {
        XThemeRegistry.shared.apply(configuration)
        ThemeManager.resetSharedForConfiguration()
        BackgroundManager.resetSharedForConfiguration()
        configured = true
    }
}

// MARK: - Configuration

/// `XTheme.configure` 的完整参数包。
///
/// 包内**不内置**任何业务色板或 SVGA 文件；全部由宿主 App 传入。
public struct XThemeConfiguration {
    /// UserDefaults 持久化策略（key 名与可选前缀）。
    public var storage: XThemeStorage
    /// 预设色板列表；不能为空，且须包含 `defaultPaletteId`。
    public var palettes: [ThemePalette]
    /// 无持久化记录或 id 非法时使用的色板 id。
    public var defaultPaletteId: String
    /// 是否开放「拖色相自定义」以及其 id / 展示名。
    public var customPalette: XThemeCustomPaletteConfig
    /// 内置 SVGA 背景预设（可空数组）。
    public var svgaPresets: [BackgroundSVGAPreset]
    /// 设置页等 UI 文案。
    public var strings: XThemeStrings

    /// - Parameters:
    ///   - storage: 默认 `.standard`。
    ///   - palettes: 至少一套色板。
    ///   - defaultPaletteId: 必须能在 `palettes` 中找到。
    ///   - customPalette: 默认开启自定义色相。
    ///   - svgaPresets: 默认无 SVGA。
    ///   - strings: 默认简体中文。
    public init(
        storage: XThemeStorage = .standard,
        palettes: [ThemePalette],
        defaultPaletteId: String,
        customPalette: XThemeCustomPaletteConfig = .init(),
        svgaPresets: [BackgroundSVGAPreset] = [],
        strings: XThemeStrings = .zhHans
    ) {
        self.storage = storage
        self.palettes = palettes
        self.defaultPaletteId = defaultPaletteId
        self.customPalette = customPalette
        self.svgaPresets = svgaPresets
        self.strings = strings
    }
}

/// 自定义色相主题的开关与元数据。
public struct XThemeCustomPaletteConfig: Sendable {
    /// `false` 时设置页隐藏色相条，且不可切入自定义 palette。
    public var enabled: Bool
    /// 写入 UserDefaults 的 palette id，默认 `"custom"`。
    public var id: String
    /// 设置行 / 预览标题，默认「自定义」。
    public var displayName: String

    public init(enabled: Bool = true, id: String = "custom", displayName: String = "自定义") {
        self.enabled = enabled
        self.id = id
        self.displayName = displayName
    }
}

// MARK: - Storage

/// 主题与背景状态在 UserDefaults 中的存储描述。
///
/// 用 `keyPrefix` 可在同一 App Group / 扩展里隔离不同产品，例如前缀 `"ledger"` → `ledger.theme_palette_id`。
public struct XThemeStorage: Sendable {
    /// 可选前缀；空字符串表示直接使用 `keys` 中的原始名。
    public var keyPrefix: String
    /// 各字段的原始 key 字符串。
    public var keys: XThemeStorageKeys

    public init(keyPrefix: String = "", keys: XThemeStorageKeys = .standard) {
        self.keyPrefix = keyPrefix
        self.keys = keys
    }

    /// 无前缀的默认存储布局。
    public static let standard = XThemeStorage(keyPrefix: "", keys: .standard)

    /// 把原始 key 拼上前缀。
    public func key(_ raw: String) -> String {
        keyPrefix.isEmpty ? raw : "\(keyPrefix).\(raw)"
    }

    /// 当前色板 id。
    public var paletteId: String { key(keys.paletteId) }
    /// 浅深色偏好（`ThemeAppearance.rawValue`）。
    public var appearance: String { key(keys.appearance) }
    /// 自定义色相 0…360。
    public var customHue: String { key(keys.customHue) }
    /// 背景模式：`themeColor` / `custom`。
    public var backgroundMode: String { key(keys.backgroundMode) }
    /// 自定义背景蒙层透明度。
    public var backgroundScrim: String { key(keys.backgroundScrim) }
    /// 高对比覆盖层开关。
    public var backgroundHighContrastOverlay: String { key(keys.backgroundHighContrastOverlay) }
    /// 媒体类型：`still` / `video` / `svga`。
    public var backgroundMediaKind: String { key(keys.backgroundMediaKind) }
    /// Application Support/Backgrounds 下的文件名。
    public var backgroundMediaFile: String { key(keys.backgroundMediaFile) }
    /// 当前内置 SVGA 预设 id。
    public var backgroundSVGAPreset: String { key(keys.backgroundSVGAPreset) }
}

/// UserDefaults 各字段的原始 key 名（未加前缀）。
public struct XThemeStorageKeys: Sendable {
    public var paletteId: String
    public var appearance: String
    public var customHue: String
    public var backgroundMode: String
    public var backgroundScrim: String
    public var backgroundHighContrastOverlay: String
    public var backgroundMediaKind: String
    public var backgroundMediaFile: String
    public var backgroundSVGAPreset: String

    public init(
        paletteId: String,
        appearance: String,
        customHue: String,
        backgroundMode: String,
        backgroundScrim: String,
        backgroundHighContrastOverlay: String,
        backgroundMediaKind: String,
        backgroundMediaFile: String,
        backgroundSVGAPreset: String
    ) {
        self.paletteId = paletteId
        self.appearance = appearance
        self.customHue = customHue
        self.backgroundMode = backgroundMode
        self.backgroundScrim = backgroundScrim
        self.backgroundHighContrastOverlay = backgroundHighContrastOverlay
        self.backgroundMediaKind = backgroundMediaKind
        self.backgroundMediaFile = backgroundMediaFile
        self.backgroundSVGAPreset = backgroundSVGAPreset
    }

    /// 包内默认 key 集合。
    public static let standard = XThemeStorageKeys(
        paletteId: "theme_palette_id",
        appearance: "theme_appearance",
        customHue: "theme_custom_hue",
        backgroundMode: "app_background_mode",
        backgroundScrim: "app_background_scrim",
        backgroundHighContrastOverlay: "app_background_high_contrast_overlay",
        backgroundMediaKind: "app_background_media_kind",
        backgroundMediaFile: "app_background_media_file",
        backgroundSVGAPreset: "app_background_svga_preset"
    )
}

// MARK: - Strings

/// 设置页等 UI 文案；可整体替换以实现本地化。
public struct XThemeStrings: Sendable {
    /// 自定义色板展示名（与 `XThemeCustomPaletteConfig.displayName` 可保持一致）。
    public var customPaletteDisplayName: String
    /// 主题色设置页导航标题。
    public var themeColorNavTitle: String
    /// 页面背景设置页导航标题。
    public var backgroundNavTitle: String
    /// 「跟随主题色」选项文案。
    public var followThemeColor: String
    /// 「自定义背景」文案。
    public var customBackground: String
    /// 未选择自定义背景时的状态文案。
    public var noBackgroundSelected: String
    /// 色相分段标题。
    public var hueSection: String
    /// 预设色板分段标题。
    public var presetSection: String
    /// SVGA 预设分段标题。
    public var svgaSection: String

    public init(
        customPaletteDisplayName: String = "自定义",
        themeColorNavTitle: String = "主题色",
        backgroundNavTitle: String = "页面背景",
        followThemeColor: String = "跟随主题色",
        customBackground: String = "自定义背景",
        noBackgroundSelected: String = "未选择背景",
        hueSection: String = "色相",
        presetSection: String = "预设",
        svgaSection: String = "SVGA 预设"
    ) {
        self.customPaletteDisplayName = customPaletteDisplayName
        self.themeColorNavTitle = themeColorNavTitle
        self.backgroundNavTitle = backgroundNavTitle
        self.followThemeColor = followThemeColor
        self.customBackground = customBackground
        self.noBackgroundSelected = noBackgroundSelected
        self.hueSection = hueSection
        self.presetSection = presetSection
        self.svgaSection = svgaSection
    }

    /// 简体中文默认文案。
    public static let zhHans = XThemeStrings()
}
