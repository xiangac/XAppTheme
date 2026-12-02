//
//  ThemePalette.swift
//  XAppTheme
//
//  色板类型 + 仓库解析；具体预设由 App 经 XTheme.configure 注册。
//

import Foundation

/// 一套可切换的主题色板：稳定 id、展示名、浅色 / 深色两套 `ThemeColors`。
public struct ThemePalette: Identifiable, Sendable {
    /// 持久化用稳定 id（如 `"sage"`），勿轻易改以免用户偏好失效。
    public let id: String
    /// 设置页展示名。
    public let name: String
    /// 浅色模式 token。
    public let light: ThemeColors
    /// 深色模式 token。
    public let dark: ThemeColors

    public init(id: String, name: String, light: ThemeColors, dark: ThemeColors) {
        self.id = id
        self.name = name
        self.light = light
        self.dark = dark
    }

    /// 按深浅取对应 token 快照。
    public func colors(dark: Bool) -> ThemeColors {
        dark ? self.dark : light
    }
}

/// 已注册色板的查询与解析入口（数据来自 `XThemeRegistry`）。
public enum ThemePalettes {
    /// 自定义色相模式的 palette id（来自配置）。
    public static var customId: String { XThemeRegistry.shared.customId }

    /// 注册的全部预设色板（不含 custom 虚位）。
    public static var all: [ThemePalette] { XThemeRegistry.shared.palettes }

    /// `defaultPaletteId` 对应的色板。
    public static var defaultPalette: ThemePalette {
        palette(id: XThemeRegistry.shared.defaultPaletteId)
    }

    /// id 是否为已知预设，或（在开启时）自定义 id。
    public static func isKnownPalette(id: String) -> Bool {
        let reg = XThemeRegistry.shared
        if reg.customPalette.enabled, id == reg.customId { return true }
        return reg.palettes.contains { $0.id == id }
    }

    /// 按 id 取色板；找不到则回退 `defaultPalette`。
    public static func palette(id: String) -> ThemePalette {
        let reg = XThemeRegistry.shared
        return reg.palettes.first { $0.id == id } ?? defaultPalette
    }

    /// 解析当前应使用的 token（供 `ThemeManager` / 自检 / 预览共用）。
    ///
    /// 若 `paletteId == customId` 且开启自定义，则用 `ThemePaletteGenerator` 按色相生成。
    public static func resolve(
        paletteId: String,
        dark: Bool,
        customHue: Double = ThemePaletteGenerator.defaultHue
    ) -> ThemeColors {
        let reg = XThemeRegistry.shared
        if reg.customPalette.enabled, paletteId == reg.customId {
            return ThemePaletteGenerator.generate(hue: customHue, dark: dark)
        }
        return palette(id: paletteId).colors(dark: dark)
    }

    /// 自定义主题：只提供主色阶，页面底两端由主色相生成，其余中性 / 错误色用共享默认拼装。
    public static func assembleCustom(
        dark: Bool,
        primary: UInt32,
        primaryContainer: UInt32,
        onPrimaryContainer: UInt32,
        primaryFixed: UInt32,
        primaryFixedDim: UInt32
    ) -> ThemeColors {
        if dark {
            return withSharedDark(
                primary: primary,
                primaryContainer: primaryContainer,
                onPrimaryContainer: onPrimaryContainer,
                primaryFixed: primaryFixed,
                primaryFixedDim: primaryFixedDim
            )
        }
        return withSharedLight(
            primary: primary,
            primaryContainer: primaryContainer,
            onPrimaryContainer: onPrimaryContainer,
            primaryFixed: primaryFixed,
            primaryFixedDim: primaryFixedDim
        )
    }

    // MARK: - Shared neutrals（供 App 组装完整色板时复用）

    /// 浅色模式共享的中性 / 错误色（换主色时可复用，少抄 hex）。
    ///
    /// - Note: `surfaceLow` 不在此列——页面底渐变底部随主色相生成，见 `withSharedLight`。
    public static let sharedLightNeutrals = (
        onPrimary: UInt32(0xffffff),
        secondary: UInt32(0x4f6167),
        secondaryContainer: UInt32(0xd2e6ec),
        onSecondaryContainer: UInt32(0x55676d),
        muted: UInt32(0x55676d),
        tertiary: UInt32(0x6b5c4c),
        tertiaryFixed: UInt32(0xf4dfcb),
        surfaceLowest: UInt32(0xffffff),
        surfaceContainer: UInt32(0xf0eee9),
        surfaceHigh: UInt32(0xeae8e3),
        surfaceVariant: UInt32(0xe4e2dd),
        onSurface: UInt32(0x1b1c19),
        onSurfaceVariant: UInt32(0x424842),
        outline: UInt32(0x737972),
        error: UInt32(0xba1a1a),
        errorContainer: UInt32(0xffdad6),
        onErrorContainer: UInt32(0x93000a)
    )

    /// 深色模式共享的中性 / 错误色。
    ///
    /// - Note: `surfaceLow` 不在此列——随主色相生成，见 `withSharedDark`。
    public static let sharedDarkNeutrals = (
        onPrimary: UInt32(0x1a1b18),
        secondary: UInt32(0xb0c4ca),
        secondaryContainer: UInt32(0x3a484d),
        onSecondaryContainer: UInt32(0xd2e6ec),
        muted: UInt32(0xa8b5b0),
        tertiary: UInt32(0xd4c0ab),
        tertiaryFixed: UInt32(0x4a4036),
        surfaceLowest: UInt32(0x1a1b18),
        surfaceContainer: UInt32(0x232420),
        surfaceHigh: UInt32(0x2c2d29),
        surfaceVariant: UInt32(0x363733),
        onSurface: UInt32(0xe4e2dd),
        onSurfaceVariant: UInt32(0xc3c8c2),
        outline: UInt32(0x8d938c),
        error: UInt32(0xffb4ab),
        errorContainer: UInt32(0x93000a),
        onErrorContainer: UInt32(0xffdad6)
    )

    /// 浅色套：传入主色阶 + 可选点缀 tertiary；页面底两端由 `primary` 色相生成。
    public static func withSharedLight(
        primary: UInt32,
        primaryContainer: UInt32,
        onPrimaryContainer: UInt32,
        primaryFixed: UInt32,
        primaryFixedDim: UInt32,
        tertiary: UInt32? = nil,
        tertiaryFixed: UInt32? = nil
    ) -> ThemeColors {
        let n = sharedLightNeutrals
        let page = ThemePaletteGenerator.pageBackgroundStops(fromPrimary: primary, dark: false)
        return ThemeColors(
            customBackground: page.top,
            onBackground: n.onSurface,
            primary: primary,
            onPrimary: n.onPrimary,
            primaryContainer: primaryContainer,
            onPrimaryContainer: onPrimaryContainer,
            primaryFixed: primaryFixed,
            primaryFixedDim: primaryFixedDim,
            secondary: n.secondary,
            secondaryContainer: n.secondaryContainer,
            onSecondaryContainer: n.onSecondaryContainer,
            muted: n.muted,
            tertiary: tertiary ?? n.tertiary,
            tertiaryFixed: tertiaryFixed ?? n.tertiaryFixed,
            surfaceLowest: n.surfaceLowest,
            surfaceLow: page.bottom,
            surfaceContainer: n.surfaceContainer,
            surfaceHigh: n.surfaceHigh,
            surfaceVariant: n.surfaceVariant,
            onSurface: n.onSurface,
            onSurfaceVariant: n.onSurfaceVariant,
            outline: n.outline,
            error: n.error,
            errorContainer: n.errorContainer,
            onErrorContainer: n.onErrorContainer
        )
    }

    /// 深色套：传入主色阶 + 可选点缀；页面底两端由 `primary` 色相生成。
    public static func withSharedDark(
        primary: UInt32,
        primaryContainer: UInt32,
        onPrimaryContainer: UInt32,
        primaryFixed: UInt32,
        primaryFixedDim: UInt32,
        tertiary: UInt32? = nil,
        tertiaryFixed: UInt32? = nil
    ) -> ThemeColors {
        let n = sharedDarkNeutrals
        let page = ThemePaletteGenerator.pageBackgroundStops(fromPrimary: primary, dark: true)
        return ThemeColors(
            customBackground: page.top,
            onBackground: n.onSurface,
            primary: primary,
            onPrimary: n.onPrimary,
            primaryContainer: primaryContainer,
            onPrimaryContainer: onPrimaryContainer,
            primaryFixed: primaryFixed,
            primaryFixedDim: primaryFixedDim,
            secondary: n.secondary,
            secondaryContainer: n.secondaryContainer,
            onSecondaryContainer: n.onSecondaryContainer,
            muted: n.muted,
            tertiary: tertiary ?? n.tertiary,
            tertiaryFixed: tertiaryFixed ?? n.tertiaryFixed,
            surfaceLowest: n.surfaceLowest,
            surfaceLow: page.bottom,
            surfaceContainer: n.surfaceContainer,
            surfaceHigh: n.surfaceHigh,
            surfaceVariant: n.surfaceVariant,
            onSurface: n.onSurface,
            onSurfaceVariant: n.onSurfaceVariant,
            outline: n.outline,
            error: n.error,
            errorContainer: n.errorContainer,
            onErrorContainer: n.onErrorContainer
        )
    }
}
