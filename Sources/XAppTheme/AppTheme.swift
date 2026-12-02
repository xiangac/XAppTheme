//
//  AppTheme.swift
//  XAppTheme
//
//  业务侧颜色入口：Color.themePrimary 等动态 token + 卡片 chrome 修饰符。
//

import Foundation
import SwiftUI

/// 历史命名空间占位；实际 API 在 `Color` / `View` 扩展上。
public enum AppTheme {}

// MARK: - Color tokens

extension Color {
    private static var tokens: ThemeColors { ThemeManager.shared.tokenColors }

    // MARK: 页面底

    /// 页面最底层背景色（主题色模式下渐变起点）。
    public static var customBackground: Color { Color(rgb: tokens.customBackground) }
    /// 画在 `customBackground` 上的文字/图标色。
    public static var onBackground: Color { Color(rgb: tokens.onBackground) }

    // MARK: 主色

    /// 主题主色（按钮、强调、选中态）。
    ///
    /// 不命名为 `Color.primary`，避免与 SwiftUI 系统标签色跨模块歧义。
    public static var themePrimary: Color { Color(rgb: tokens.primary) }
    /// 画在主色实心底上的文字/图标（主按钮用，勿一律 `.white`）。
    public static var onPrimary: Color { Color(rgb: tokens.onPrimary) }
    /// 主色容器底（芯片、浅色强调块）。
    public static var primaryContainer: Color { Color(rgb: tokens.primaryContainer) }
    /// 画在 `primaryContainer` 上的内容色。
    public static var onPrimaryContainer: Color { Color(rgb: tokens.onPrimaryContainer) }
    /// 更浅的主色固定阶（大面积浅底）。
    public static var primaryFixed: Color { Color(rgb: tokens.primaryFixed) }
    /// 略压暗的 fixed 阶。
    public static var primaryFixedDim: Color { Color(rgb: tokens.primaryFixedDim) }

    // MARK: 次要 / 静音

    /// 次要容器底。
    public static var secondaryContainer: Color { Color(rgb: tokens.secondaryContainer) }
    /// 画在 `secondaryContainer` 上的内容色。
    public static var onSecondaryContainer: Color { Color(rgb: tokens.onSecondaryContainer) }
    /// 弱化说明文字（不命名为系统 secondary）。
    public static var themeMuted: Color { Color(rgb: tokens.muted) }
    /// 主题次要色（不命名为 `Color.secondary`，避免与 SwiftUI 歧义）。
    public static var themeSecondary: Color { Color(rgb: tokens.secondary) }

    /// 收入 / 流入语义色：跟浅深，不跟主色板（避免和次要说明色混用）。
    public static var themeIncome: Color {
        ThemeManager.shared.isDark
            ? Color(rgb: 0x8fbf9a)
            : Color(rgb: 0x3d7a52)
    }

    // MARK: 点缀

    /// 第三色（图标点缀等）。
    public static var tertiary: Color { Color(rgb: tokens.tertiary) }
    /// 第三色浅底。
    public static var tertiaryFixed: Color { Color(rgb: tokens.tertiaryFixed) }

    // MARK: 表面

    /// 中等抬起表面。
    public static var surfaceContainer: Color { Color(rgb: tokens.surfaceContainer) }
    /// 最抬起表面（卡片实心底的语义色；半透明请用 `cardFill`）。
    public static var surfaceLowest: Color { Color(rgb: tokens.surfaceLowest) }
    /// 内容卡片半透明底，透出自定义主题图 / SVGA（Hero / 表单卡等）。
    public static var cardFill: Color { surfaceLowest.opacity(0.55) }
    /// 流水列表行底：比 `cardFill` 更透一点，再叠 `.list` 洗色，避免与顶部概览卡撞成同块。
    public static var listRowFill: Color { surfaceLowest.opacity(0.40) }
    /// 低抬起表面；主题色背景渐变终点。
    public static var surfaceLow: Color { Color(rgb: tokens.surfaceLow) }
    /// 更高表面。
    public static var surfaceHigh: Color { Color(rgb: tokens.surfaceHigh) }
    /// 表面变体（分割、弱底）。
    public static var surfaceVariant: Color { Color(rgb: tokens.surfaceVariant) }
    /// 表面上的主文字。
    public static var onSurface: Color { Color(rgb: tokens.onSurface) }
    /// 表面上的次级文字。
    public static var onSurfaceVariant: Color { Color(rgb: tokens.onSurfaceVariant) }

    // MARK: 轮廓 / 错误

    /// 描边、分割线。
    public static var outline: Color { Color(rgb: tokens.outline) }
    /// 错误强调色。
    public static var error: Color { Color(rgb: tokens.error) }
    /// 错误容器底。
    public static var errorContainer: Color { Color(rgb: tokens.errorContainer) }
    /// 画在 `errorContainer` 上的内容色。
    public static var onErrorContainer: Color { Color(rgb: tokens.onErrorContainer) }

    /// 图表多色序列，跟随当前 palette 的主 / 次 / 点缀色。
    public static var chartSeries: [Color] {
        [
            .themePrimary,
            .primaryContainer,
            .primaryFixedDim,
            .themeSecondary,
            .secondaryContainer,
            .tertiary,
            .tertiaryFixed
        ]
    }

    /// 十六进制字符串 → Color（兼容旧代码；新逻辑请走 token）。
    public init(hex: String) {
        let scanner = Scanner(string: hex)
        var rgbValue: UInt64 = 0
        scanner.scanHexInt64(&rgbValue)
        let r = Double((rgbValue & 0xFF0000) >> 16) / 255.0
        let g = Double((rgbValue & 0x00FF00) >> 8) / 255.0
        let b = Double(rgbValue & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Card chrome

extension View {
    /// 半透明卡片底（`Color.cardFill`），可透出底层 SVGA / 自定义图。
    ///
    /// 不要用 `ultraThinMaterial` 替代：磨砂会采样成近乎实心。
    public func zenCardBackground(cornerRadius: CGFloat = 16) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.cardFill)
        }
    }

    /// 轻量纸感阴影。
    public func paperShadow() -> some View {
        shadow(color: Color.black.opacity(0.03), radius: 20, x: 0, y: 10)
    }

    /// 首页月概览 / Glance 用 `.deep`；流水列表用 `.list`（更浅）；骨架等用默认轻罩。
    /// 不要用实心 `primaryContainer`——会把背景图盖死。
    ///
    /// - Parameters:
    ///   - shape: 裁切外形。
    ///   - depth: 洗色深浅。
    ///   - base: 底层半透明色；默认 `cardFill`，流水行可传 `listRowFill` 或共享 tint。
    public func themeGlassBackground<S: Shape>(
        _ shape: S,
        depth: ThemeGlassDepth = .standard,
        base: Color = .cardFill
    ) -> some View {
        background {
            ZStack {
                shape.fill(base)
                shape.fill(.themeContainerWash(depth: depth))
            }
        }
    }

    /// 圆角玻璃内容卡：与首页概览同系 `.deep` 洗色 + 细描边（月流等列表卡复用）。
    ///
    /// - Parameters:
    ///   - cornerRadius: 外轮廓圆角，默认 16。
    ///   - depth: 默认 `.deep`，与首页 Hero / Glance 同档。
    public func themeGlassCard(
        cornerRadius: CGFloat = 16,
        depth: ThemeGlassDepth = .deep
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return themeGlassBackground(shape, depth: depth)
            .overlay(shape.stroke(Color.onPrimaryContainer.opacity(0.10), lineWidth: 1))
    }
}

/// 主题玻璃罩深度：决定 `primaryContainer` 洗色有多实。
public enum ThemeGlassDepth: Sendable {
    /// 轻罩（骨架等）。
    case standard
    /// 流水日卡 / 行底：同系渐变但比 Hero 浅，避免与顶部概览卡同色同透。
    case list
    /// 首页月概览 / Glance：`primaryContainer` 0.45。
    case deep
}

extension ShapeStyle where Self == LinearGradient {
    /// 浅主题罩层：叠在半透明底上，不是实心底。
    ///
    /// - Parameter depth: `.deep` 最实；`.list` 介于 standard 与 deep 之间。
    public static func themeContainerWash(depth: ThemeGlassDepth = .standard) -> LinearGradient {
        let (container, fixed): (Double, Double) = {
            switch depth {
            case .standard: return (0.18, 0.10)
            // 比 deep（0.45 / 0.18）略淡，同方向渐变，列表不会抢过顶部卡
            case .list: return (0.30, 0.12)
            case .deep: return (0.45, 0.18)
            }
        }()
        return LinearGradient(
            colors: [
                Color.primaryContainer.opacity(container),
                Color.primaryFixed.opacity(fixed)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// 默认轻罩；保留静态入口，避免旧调用点改签名。
    public static var themeContainerWash: LinearGradient {
        .themeContainerWash(depth: .standard)
    }
}
