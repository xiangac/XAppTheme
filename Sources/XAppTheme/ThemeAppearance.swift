//
//  ThemeAppearance.swift
//  XAppTheme
//

import SwiftUI

/// 外观模式（与色板正交：任意 palette × appearance）。
///
/// `.system` 时 `preferredColorScheme == nil`，由系统决定深浅；
/// `ThemeHost` 会把环境 `colorScheme` 写回 `ThemeManager.systemColorScheme`。
public enum ThemeAppearance: String, CaseIterable, Identifiable, Sendable {
    /// 跟随设备外观。
    case system
    /// 强制浅色 token。
    case light
    /// 强制深色 token。
    case dark

    public var id: String { rawValue }

    /// 设置页展示文案（默认中文）。
    public var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    /// 交给 SwiftUI `.preferredColorScheme`；`.system` 返回 `nil`。
    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
