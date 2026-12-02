//
//  ThemeColors.swift
//  XAppTheme
//
//  单套主题的语义色 token 快照（UInt32 RGB）。
//

import SwiftUI

/// 一套完整的语义色（主色阶 / 表面 / 错误等），以 `0xRRGGBB` 存储。
///
/// - 便于在 `ThemePalette` 里用字面量定义多套色板
/// - 上屏时由 `Color(rgb:)` 或 `Color.themePrimary` 等扩展转换
public struct ThemeColors: Equatable, Sendable {
    // MARK: 页面底

    /// 页面最底层背景（主题色模式渐变起点；由主色相低饱和生成）。
    public var customBackground: UInt32
    /// 画在页面底上的内容色。
    public var onBackground: UInt32

    // MARK: 主色阶

    /// 主色（按钮、强调）。
    public var primary: UInt32
    /// 画在 `primary` 实心底上的内容色（主按钮文字/图标）。
    public var onPrimary: UInt32
    /// 主色容器。
    public var primaryContainer: UInt32
    /// 容器上的内容色。
    public var onPrimaryContainer: UInt32
    /// 浅主色固定阶。
    public var primaryFixed: UInt32
    /// 略深的 fixed 阶。
    public var primaryFixedDim: UInt32

    // MARK: 次要 / 静音

    /// 次要色。
    public var secondary: UInt32
    public var secondaryContainer: UInt32
    public var onSecondaryContainer: UInt32
    /// 弱化说明色。
    public var muted: UInt32

    // MARK: 点缀

    public var tertiary: UInt32
    public var tertiaryFixed: UInt32

    // MARK: 表面

    /// 最抬起表面（卡片语义实心色）。
    public var surfaceLowest: UInt32
    /// 主题色模式渐变终点 / 媒体蒙层底（随主色相，非死中性灰）。
    public var surfaceLow: UInt32
    public var surfaceContainer: UInt32
    public var surfaceHigh: UInt32
    public var surfaceVariant: UInt32
    public var onSurface: UInt32
    public var onSurfaceVariant: UInt32

    public var outline: UInt32

    // MARK: 错误

    public var error: UInt32
    public var errorContainer: UInt32
    public var onErrorContainer: UInt32

    public init(
        customBackground: UInt32,
        onBackground: UInt32,
        primary: UInt32,
        onPrimary: UInt32,
        primaryContainer: UInt32,
        onPrimaryContainer: UInt32,
        primaryFixed: UInt32,
        primaryFixedDim: UInt32,
        secondary: UInt32,
        secondaryContainer: UInt32,
        onSecondaryContainer: UInt32,
        muted: UInt32,
        tertiary: UInt32,
        tertiaryFixed: UInt32,
        surfaceLowest: UInt32,
        surfaceLow: UInt32,
        surfaceContainer: UInt32,
        surfaceHigh: UInt32,
        surfaceVariant: UInt32,
        onSurface: UInt32,
        onSurfaceVariant: UInt32,
        outline: UInt32,
        error: UInt32,
        errorContainer: UInt32,
        onErrorContainer: UInt32
    ) {
        self.customBackground = customBackground
        self.onBackground = onBackground
        self.primary = primary
        self.onPrimary = onPrimary
        self.primaryContainer = primaryContainer
        self.onPrimaryContainer = onPrimaryContainer
        self.primaryFixed = primaryFixed
        self.primaryFixedDim = primaryFixedDim
        self.secondary = secondary
        self.secondaryContainer = secondaryContainer
        self.onSecondaryContainer = onSecondaryContainer
        self.muted = muted
        self.tertiary = tertiary
        self.tertiaryFixed = tertiaryFixed
        self.surfaceLowest = surfaceLowest
        self.surfaceLow = surfaceLow
        self.surfaceContainer = surfaceContainer
        self.surfaceHigh = surfaceHigh
        self.surfaceVariant = surfaceVariant
        self.onSurface = onSurface
        self.onSurfaceVariant = onSurfaceVariant
        self.outline = outline
        self.error = error
        self.errorContainer = errorContainer
        self.onErrorContainer = onErrorContainer
    }
}

extension Color {
    /// `0xRRGGBB` → SwiftUI `Color`（主题解析入口之一）。
    public init(rgb hex: UInt32, opacity: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
