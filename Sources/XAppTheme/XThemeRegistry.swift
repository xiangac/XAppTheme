//
//  XThemeRegistry.swift
//  XAppTheme
//
//  configure 后的配置落库；Manager / 设置页只读本对象。对 App 不可见（internal）。
//

import Foundation

/// 配置中心：`XTheme.configure` 写入，运行时只读。
final class XThemeRegistry: @unchecked Sendable {
    static let shared = XThemeRegistry()

    private let lock = NSLock()
    private var _storage: XThemeStorage = .standard
    private var _palettes: [ThemePalette] = []
    private var _defaultPaletteId: String = "sage"
    private var _customPalette: XThemeCustomPaletteConfig = .init()
    private var _svgaPresets: [BackgroundSVGAPreset] = []
    private var _strings: XThemeStrings = .zhHans

    /// 持久化 key 策略。
    var storage: XThemeStorage {
        lock.lock(); defer { lock.unlock() }
        return _storage
    }

    /// 已注册预设色板。
    var palettes: [ThemePalette] {
        lock.lock(); defer { lock.unlock() }
        return _palettes
    }

    /// 默认色板 id。
    var defaultPaletteId: String {
        lock.lock(); defer { lock.unlock() }
        return _defaultPaletteId
    }

    /// 自定义色相配置。
    var customPalette: XThemeCustomPaletteConfig {
        lock.lock(); defer { lock.unlock() }
        return _customPalette
    }

    /// 已注册 SVGA 预设。
    var svgaPresets: [BackgroundSVGAPreset] {
        lock.lock(); defer { lock.unlock() }
        return _svgaPresets
    }

    /// UI 文案。
    var strings: XThemeStrings {
        lock.lock(); defer { lock.unlock() }
        return _strings
    }

    private init() {}

    /// 由 `XTheme.configure` 调用；校验 palettes 非空且包含 defaultPaletteId。
    func apply(_ configuration: XThemeConfiguration) {
        precondition(!configuration.palettes.isEmpty, "XTheme: palettes must not be empty")
        precondition(
            configuration.palettes.contains(where: { $0.id == configuration.defaultPaletteId }),
            "XTheme: defaultPaletteId must exist in palettes"
        )
        lock.lock()
        _storage = configuration.storage
        _palettes = configuration.palettes
        _defaultPaletteId = configuration.defaultPaletteId
        _customPalette = configuration.customPalette
        _svgaPresets = configuration.svgaPresets
        _strings = configuration.strings
        lock.unlock()
    }

    /// 自定义 palette 的 id。
    var customId: String { customPalette.id }

    /// Manager 初始化前确认已 configure。
    func requireConfigured(_ callSite: String = #function) {
        precondition(
            XTheme.isConfigured,
            "XTheme: call XTheme.configure before \(callSite)"
        )
    }
}
