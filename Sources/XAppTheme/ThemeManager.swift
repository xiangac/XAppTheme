//
//  ThemeManager.swift
//  XAppTheme
//
//  色板 id + 自定义色相 + 浅深色偏好；持久化到 UserDefaults。
//  视图通过 Color.themePrimary 等读 tokenColors；ThemeHost 观察本对象换肤。
//

import SwiftUI

/// 主题运行时状态（色板 / 色相 / 外观）。
///
/// 通过 `ThemeManager.shared` 使用；须先 `XTheme.configure`。
/// 推荐经 `ThemeHost` 注入后用 `@Environment(ThemeManager.self)` 读写。
@Observable
public final class ThemeManager {
    nonisolated(unsafe) private static var _shared: ThemeManager?

    /// 全局单例。首次访问时从 UserDefaults 恢复状态。
    public static var shared: ThemeManager {
        if let existing = _shared { return existing }
        precondition(XTheme.isConfigured, "XTheme: call XTheme.configure before ThemeManager.shared")
        let created = ThemeManager()
        _shared = created
        return created
    }

    /// `XTheme.configure` 时清空单例，下次 `shared` 按新配置重建。
    static func resetSharedForConfiguration() {
        _shared = nil
    }

    /// 当前色板 id（注册表中的预设，或 `customPalette.id`）。
    /// 变更会立即写入 UserDefaults。
    public var paletteId: String {
        didSet { UserDefaults.standard.set(paletteId, forKey: storage.paletteId) }
    }

    /// 自定义色相，单位度，范围按 0…360 归一化。
    /// 仅当 `paletteId == customId` 时参与 `tokenColors` 生成。
    public var customHue: Double {
        didSet { UserDefaults.standard.set(customHue, forKey: storage.customHue) }
    }

    /// 浅 / 深 / 跟随系统；与色板正交，可任意组合。
    public var appearance: ThemeAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: storage.appearance) }
    }

    /// 由 `ThemeHost` 同步的环境 `colorScheme`；仅 `appearance == .system` 时影响 `isDark`。
    public var systemColorScheme: ColorScheme = .light

    /// 是否处于「自定义色相」模式。
    public var isCustomPalette: Bool {
        XThemeRegistry.shared.customPalette.enabled && paletteId == ThemePalettes.customId
    }

    /// 当前预设色板元数据。自定义模式下回退到默认色板（仅用于取展示相关信息）。
    public var currentPalette: ThemePalette {
        ThemePalettes.palette(id: isCustomPalette ? ThemePalettes.defaultPalette.id : paletteId)
    }

    /// 设置行展示名：自定义用 `customPalette.displayName`，否则用色板 `name`。
    public var paletteDisplayName: String {
        if isCustomPalette {
            return XThemeRegistry.shared.customPalette.displayName
        }
        return ThemePalettes.palette(id: paletteId).name
    }

    /// 当前是否应使用 dark 那套 `ThemeColors`。
    public var isDark: Bool {
        switch appearance {
        case .light: return false
        case .dark: return true
        case .system: return systemColorScheme == .dark
        }
    }

    /// 当前应上屏的语义色 token（`Color.*` 扩展的真相源）。
    public var tokenColors: ThemeColors {
        ThemePalettes.resolve(paletteId: paletteId, dark: isDark, customHue: customHue)
    }

    /// 交给根视图 `.preferredColorScheme`；`.system` 时为 `nil`。
    public var preferredColorScheme: ColorScheme? {
        appearance.preferredColorScheme
    }

    private var storage: XThemeStorage { XThemeRegistry.shared.storage }

    /// 拖动色相条时调用：写入色相并切入自定义 palette。
    /// - Precondition: `customPalette.enabled == true`
    public func applyCustomHue(_ hue: Double) {
        precondition(XThemeRegistry.shared.customPalette.enabled, "XTheme: custom palette disabled")
        customHue = Self.normalizedHue(hue)
        if !isCustomPalette {
            paletteId = ThemePalettes.customId
        }
    }

    /// 选中某个预设色板，并把色相条同步到该板浅色主色，便于「基于此微调」。
    public func selectPreset(_ palette: ThemePalette) {
        paletteId = palette.id
        customHue = ThemePaletteGenerator.hue(fromRGB: palette.light.primary)
    }

    private static func normalizedHue(_ hue: Double) -> Double {
        var h = hue.truncatingRemainder(dividingBy: 360)
        if h < 0 { h += 360 }
        return h
    }

    private init() {
        XThemeRegistry.shared.requireConfigured()
        let defaults = UserDefaults.standard
        let keys = XThemeRegistry.shared.storage

        let storedPalette = defaults.string(forKey: keys.paletteId)
        if let storedPalette, ThemePalettes.isKnownPalette(id: storedPalette) {
            paletteId = storedPalette
        } else {
            paletteId = ThemePalettes.defaultPalette.id
        }

        if defaults.object(forKey: keys.customHue) != nil {
            customHue = defaults.double(forKey: keys.customHue)
        } else {
            customHue = ThemePaletteGenerator.hue(fromRGB: ThemePalettes.defaultPalette.light.primary)
        }

        if let raw = defaults.string(forKey: keys.appearance),
           let value = ThemeAppearance(rawValue: raw) {
            appearance = value
        } else {
            appearance = .system
        }

        #if DEBUG
        ThemeResolveCheck.run()
        #endif
    }
}
