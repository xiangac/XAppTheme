//
//  ThemePaletteGenerator.swift
//  XAppTheme
//
//  由用户色相（0…360°）生成完整 ThemeColors；中性色复用 ThemePalettes 共享色。
//  页面底渐变两端（customBackground → surfaceLow）按主色相低饱和生成，换主题时底色可见变化。
//

import Foundation

/// 自定义色相 → 完整 token 的生成器。
public enum ThemePaletteGenerator {
    /// 无持久化色相时的默认值（约对齐鼠尾草气质）。
    public static let defaultHue: Double = 127

    /// 从 0…360° 色相生成浅或深一套 `ThemeColors`。
    ///
    /// 饱和度有上限，避免荧光色（见实现内 `ponytail` 注释）。
    public static func generate(hue: Double, dark: Bool) -> ThemeColors {
        let h = hue.truncatingRemainder(dividingBy: 360) / 360
        if dark {
            return ThemePalettes.assembleCustom(
                dark: true,
                primary: hslHex(h: h, s: 0.18, l: 0.61),
                primaryContainer: hslHex(h: h, s: 0.15, l: 0.34),
                onPrimaryContainer: hslHex(h: h, s: 0.35, l: 0.80),
                primaryFixed: hslHex(h: h, s: 0.15, l: 0.28),
                primaryFixedDim: hslHex(h: h, s: 0.12, l: 0.22)
            )
        }
        return ThemePalettes.assembleCustom(
            dark: false,
            primary: hslHex(h: h, s: 0.15, l: 0.34),
            primaryContainer: hslHex(h: h, s: 0.18, l: 0.61),
            onPrimaryContainer: hslHex(h: h, s: 0.28, l: 0.19),
            primaryFixed: hslHex(h: h, s: 0.35, l: 0.80),
            primaryFixedDim: hslHex(h: h, s: 0.28, l: 0.75)
        )
    }

    /// 页面底渐变两端：同色相；顶亮底沉，饱和够看出色板，仍淡于卡片 `.deep` 洗色。
    ///
    /// - Parameters:
    ///   - hue: 0…360°，通常取自 `primary`。
    ///   - dark: 深色模式。
    /// - Returns: `top` → `AppBackgroundLayer` 顶部（`customBackground`）；
    ///   `bottom` → 渐变底部兼媒体蒙层（`surfaceLow`）。
    public static func pageBackgroundStops(
        hue: Double,
        dark: Bool
    ) -> (top: UInt32, bottom: UInt32) {
        let h = hue.truncatingRemainder(dividingBy: 360) / 360
        if dark {
            // ΔL≈0.08，顶略亮、底更沉，色相可读
            return (
                top: hslHex(h: h, s: 0.16, l: 0.14),
                bottom: hslHex(h: h, s: 0.12, l: 0.06)
            )
        }
        // 浅色：ΔL≈0.12 + S≈0.2，顶到底能扫出渐变，换主题色相也够明显
        return (
            top: hslHex(h: h, s: 0.20, l: 0.97),
            bottom: hslHex(h: h, s: 0.22, l: 0.85)
        )
    }

    /// 从主色 RGB 反推色相后生成页面底两端（预设 / `withShared*` 共用）。
    public static func pageBackgroundStops(
        fromPrimary primary: UInt32,
        dark: Bool
    ) -> (top: UInt32, bottom: UInt32) {
        pageBackgroundStops(hue: hue(fromRGB: primary), dark: dark)
    }

    /// 从 RGB hex 反算色相（0…360），供预设「基于此自定义」或初始化色相条。
    public static func hue(fromRGB hex: UInt32) -> Double {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC
        guard delta > 0.0001 else { return defaultHue }
        let h: Double
        if maxC == r {
            h = (g - b) / delta + (g < b ? 6 : 0)
        } else if maxC == g {
            h = (b - r) / delta + 2
        } else {
            h = (r - g) / delta + 4
        }
        return (h / 6 * 360).truncatingRemainder(dividingBy: 360)
    }

    // MARK: - HSL → 0xRRGGBB

    private static func hslHex(h: Double, s: Double, l: Double) -> UInt32 {
        let clampedS = min(s, 0.35) // ponytail: 饱和度上限，避免荧光色
        let (r, g, b) = hslToRGB(h: h, s: clampedS, l: l)
        return (UInt32(r * 255) << 16) | (UInt32(g * 255) << 8) | UInt32(b * 255)
    }

    private static func hslToRGB(h: Double, s: Double, l: Double) -> (Double, Double, Double) {
        guard s > 0 else {
            return (l, l, l)
        }
        func hue2rgb(_ p: Double, _ q: Double, _ t: Double) -> Double {
            var t = t
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1 / 6 { return p + (q - p) * 6 * t }
            if t < 1 / 2 { return q }
            if t < 2 / 3 { return p + (q - p) * (2 / 3 - t) * 6 }
            return p
        }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q
        return (
            hue2rgb(p, q, h + 1 / 3),
            hue2rgb(p, q, h),
            hue2rgb(p, q, h - 1 / 3)
        )
    }
}
