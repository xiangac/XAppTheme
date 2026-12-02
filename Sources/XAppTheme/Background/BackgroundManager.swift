//
//  BackgroundManager.swift
//  XAppTheme
//
//  全局页面背景：主题色渐变 / 静图 / 循环视频 / SVGA + 蒙层。
//  媒体落盘于 Application Support/Backgrounds/；状态写入 UserDefaults。
//  SVGA 内置预设只持久化预设 id，大文件从 Bundle 播放，不复制到 Backgrounds。
//

import AVFoundation
import Foundation
import Observation
import UIKit

/// 背景来源模式。
public enum AppBackgroundMode: String, CaseIterable, Identifiable, Sendable {
    /// 使用当前主题的淡渐变底（`customBackground` → `surfaceLow`，随主色相）。
    case themeColor
    /// 使用用户选择的自定义媒体。
    case custom

    public var id: String { rawValue }

    /// 设置页展示文案（来自 `XThemeStrings`）。
    public var title: String {
        switch self {
        case .themeColor: return XThemeRegistry.shared.strings.followThemeColor
        case .custom: return XThemeRegistry.shared.strings.customBackground
        }
    }
}

/// 自定义背景下的媒体种类。
public enum AppBackgroundMediaKind: String, CaseIterable, Identifiable, Sendable {
    case still
    case video
    case svga

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .still: return "静态图片"
        case .video: return "实况循环"
        case .svga: return "SVGA 动画"
        }
    }

    /// 落盘默认扩展名。
    public var fileExtension: String {
        switch self {
        case .still: return "jpg"
        case .video: return "mov"
        case .svga: return "svga"
        }
    }
}

/// App 通过 `XTheme.configure` 注册的 SVGA 预设描述。
///
/// 实际 `.svga` 从 `bundle` + `subdirectory` + `fileName`.svga 加载；大文件不落盘复制，只记预设 id。
public struct BackgroundSVGAPreset: Identifiable, Hashable {
    /// 稳定 id，写入 UserDefaults。
    public let id: String
    /// UI 展示名。
    public let name: String
    /// 资源文件名（不含 `.svga`）。
    public let fileName: String
    /// 资源所在 Bundle，默认 `.main`。
    public let bundle: Bundle
    /// Bundle 子目录，默认 `"SVGA"`；`nil` 表示根目录。
    public let subdirectory: String?

    public init(
        id: String,
        name: String,
        fileName: String,
        bundle: Bundle = .main,
        subdirectory: String? = "SVGA"
    ) {
        self.id = id
        self.name = name
        self.fileName = fileName
        self.bundle = bundle
        self.subdirectory = subdirectory
    }
}

/// 页面背景运行时状态与导入 API。
///
/// `@MainActor` 单例；须先 `XTheme.configure`。经 `ThemeHost` 注入后可用
/// `@Environment(BackgroundManager.self)`。
@Observable
@MainActor
public final class BackgroundManager {
    private static var _shared: BackgroundManager?

    /// 全局单例；首次访问时从磁盘 / UserDefaults 恢复。
    public static var shared: BackgroundManager {
        if let existing = _shared { return existing }
        precondition(XTheme.isConfigured, "XTheme: call XTheme.configure before BackgroundManager.shared")
        let created = BackgroundManager()
        _shared = created
        return created
    }

    /// `XTheme.configure` 时清空单例。
    static func resetSharedForConfiguration() {
        _shared = nil
    }

    private static let maxImageSide: CGFloat = 2048
    private static let jpegQuality: CGFloat = 0.72
    private static let defaultScrim: Double = 0.62
    private static let maxMediaBytes = 12 * 1024 * 1024
    private static let maxVideoBytes = 40 * 1024 * 1024

    private var storage: XThemeStorage { XThemeRegistry.shared.storage }

    /// 当前背景来源：主题色或自定义媒体。
    public var mode: AppBackgroundMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: storage.backgroundMode)
        }
    }

    /// 自定义媒体种类（仅 `mode == .custom` 时有意义）。
    public var mediaKind: AppBackgroundMediaKind {
        didSet {
            UserDefaults.standard.set(mediaKind.rawValue, forKey: storage.backgroundMediaKind)
        }
    }

    /// 自定义媒体上的可读性蒙层，自动钳制到 0.35…0.85。
    public var scrimOpacity: Double {
        didSet {
            let clamped = Self.clampScrim(scrimOpacity)
            if clamped != scrimOpacity {
                scrimOpacity = clamped
                return
            }
            UserDefaults.standard.set(scrimOpacity, forKey: storage.backgroundScrim)
        }
    }

    /// 设置页开关：复杂背景下为相机/扫码等提供更强遮罩。
    public var highContrastOverlayEnabled: Bool {
        didSet {
            UserDefaults.standard.set(
                highContrastOverlayEnabled,
                forKey: storage.backgroundHighContrastOverlay
            )
        }
    }

    /// 业务侧判断：是否应使用高对比覆盖（自定义媒体生效或设置开启）。
    public var prefersHighContrastOverlay: Bool {
        (mode == .custom && hasCustomMedia) || highContrastOverlayEnabled
    }

    /// 静图 / 视频封面。
    public private(set) var customImage: UIImage?
    /// Backgrounds 目录下的文件名。
    public private(set) var mediaFileName: String?
    /// 内置 SVGA 预设 id；大文件只记 id，播放时从 Bundle 读。
    public private(set) var svgaPresetId: String?
    /// 变更计数，拼进 `renderToken` 强制背景层刷新。
    public private(set) var mediaRevision = 0

    /// 是否已有可用的自定义媒体文件/缓存。
    public var hasCustomMedia: Bool {
        if mediaKind == .svga {
            if let id = svgaPresetId,
               XThemeRegistry.shared.svgaPresets.contains(where: { $0.id == id }) {
                return true
            }
            guard let mediaFileName else { return false }
            return FileManager.default.fileExists(
                atPath: Self.backgroundsDirectory.appendingPathComponent(mediaFileName).path
            )
        }
        guard let mediaFileName else { return false }
        if mediaKind == .video {
            return FileManager.default.fileExists(
                atPath: Self.backgroundsDirectory.appendingPathComponent(mediaFileName).path
            )
        }
        return customImage != nil
    }

    /// `hasCustomMedia` 的旧名兼容。
    public var hasCustomImage: Bool { hasCustomMedia }

    /// 设置入口行展示的状态文案。
    public var statusText: String {
        let strings = XThemeRegistry.shared.strings
        switch mode {
        case .themeColor:
            return strings.followThemeColor
        case .custom:
            guard hasCustomMedia else { return strings.noBackgroundSelected }
            if mediaKind == .svga,
               let id = svgaPresetId,
               let preset = XThemeRegistry.shared.svgaPresets.first(where: { $0.id == id }) {
                return preset.name
            }
            return mediaKind.title
        }
    }

    /// 背景层 `.id` 用：mode / 文件 / 蒙层等变化时强制重建。
    public var renderToken: String {
        "\(mode.rawValue)-\(mediaKind.rawValue)-\(mediaFileName ?? "none")-\(svgaPresetId ?? "")-\(mediaRevision)-\(Int(scrimOpacity * 100))-\(highContrastOverlayEnabled ? 1 : 0)"
    }

    private init() {
        XThemeRegistry.shared.requireConfigured()
        let defaults = UserDefaults.standard
        let keys = XThemeRegistry.shared.storage

        if let raw = defaults.string(forKey: keys.backgroundMode),
           let value = AppBackgroundMode(rawValue: raw) {
            mode = value
        } else {
            mode = .themeColor
        }

        if let raw = defaults.string(forKey: keys.backgroundMediaKind) {
            // 旧版 gif 统一迁成静图
            if raw == "gif" {
                mediaKind = .still
            } else if let value = AppBackgroundMediaKind(rawValue: raw) {
                mediaKind = value
            } else {
                mediaKind = .still
            }
        } else {
            mediaKind = .still
        }

        if defaults.object(forKey: keys.backgroundScrim) != nil {
            scrimOpacity = Self.clampScrim(defaults.double(forKey: keys.backgroundScrim))
        } else {
            scrimOpacity = Self.defaultScrim
        }
        highContrastOverlayEnabled = defaults.bool(forKey: keys.backgroundHighContrastOverlay)

        mediaFileName = defaults.string(forKey: keys.backgroundMediaFile)
        svgaPresetId = defaults.string(forKey: keys.backgroundSVGAPreset)
        migrateLegacyStillIfNeeded()
        reloadMediaFromDisk()
        migrateLegacyGIFIfNeeded()

        if mode == .custom, !hasCustomMedia {
            mode = .themeColor
        }
    }

    /// 从相册等来的图片 Data：压缩为静态 JPEG 并设为当前背景。
    public func setCustomMediaFromImageData(_ data: Data) throws {
        guard data.count <= Self.maxMediaBytes else {
            throw BackgroundImageError.tooLarge
        }
        guard let image = UIImage(data: data) else {
            throw BackgroundImageError.encodeFailed
        }
        try setCustomStillImage(image)
    }

    /// 直接设置静态图（会降采样并 JPEG 落盘）。
    public func setCustomStillImage(_ image: UIImage) throws {
        let prepared = Self.downscale(image, maxSide: Self.maxImageSide)
        guard let data = prepared.jpegData(compressionQuality: Self.jpegQuality) else {
            throw BackgroundImageError.encodeFailed
        }
        try persist(data: data, kind: .still, fileName: "custom.jpg")
        customImage = prepared
        mediaKind = .still
        clearSVGAPreset()
        mode = .custom
        mediaRevision += 1
    }

    /// 导入可循环视频（实况运动轨等）；复制到 Backgrounds，封面帧作缩略图。
    public func setCustomVideo(from sourceURL: URL) throws {
        let attrs = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        guard size > 0, size <= Self.maxVideoBytes else {
            throw BackgroundImageError.tooLarge
        }

        clearAllMediaFiles()
        let fileName = "custom.mov"
        let dest = Self.backgroundsDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: sourceURL, to: dest)

        mediaFileName = fileName
        UserDefaults.standard.set(fileName, forKey: storage.backgroundMediaFile)
        mediaKind = .video
        customImage = Self.videoPoster(from: dest)
        clearSVGAPreset()
        mode = .custom
        mediaRevision += 1
    }

    /// 应用已注册的 Bundle SVGA 预设（不复制大文件，只持久化预设 id）。
    public func applySVGAPreset(_ preset: BackgroundSVGAPreset) throws {
        _ = try Self.resolveSVGAPresetURL(preset)
        clearAllMediaFiles()
        customImage = nil
        mediaFileName = nil
        UserDefaults.standard.removeObject(forKey: storage.backgroundMediaFile)
        mediaKind = .svga
        setSVGAPreset(preset.id)
        mode = .custom
        mediaRevision += 1
    }

    /// 解析 Bundle 内 SVGA 文件 URL（预览 / 播放用），不改当前背景。
    public static func resolveSVGAPresetURL(_ preset: BackgroundSVGAPreset) throws -> URL {
        let url: URL?
        if let subdirectory = preset.subdirectory {
            url = preset.bundle.url(
                forResource: preset.fileName,
                withExtension: "svga",
                subdirectory: subdirectory
            ) ?? preset.bundle.url(forResource: preset.fileName, withExtension: "svga")
        } else {
            url = preset.bundle.url(forResource: preset.fileName, withExtension: "svga")
        }
        guard let url else {
            throw BackgroundImageError.missingPreset
        }
        return url
    }

    /// 删除自定义媒体并回到主题色背景。
    public func clearCustomImage() {
        clearAllMediaFiles()
        customImage = nil
        mediaFileName = nil
        mediaKind = .still
        clearSVGAPreset()
        UserDefaults.standard.removeObject(forKey: storage.backgroundMediaFile)
        mode = .themeColor
        mediaRevision += 1
    }

    /// 仅切到主题色模式（保留已保存媒体，便于再切回）。
    public func useThemeColor() {
        mode = .themeColor
    }

    /// 若已有自定义媒体，切回 `custom` 模式。
    public func useCustomIfAvailable() {
        guard hasCustomMedia else { return }
        mode = .custom
    }

    /// 当前媒体文件 URL（视频播放等）。
    public var mediaFileURL: URL? {
        guard let mediaFileName else { return nil }
        return Self.backgroundsDirectory.appendingPathComponent(mediaFileName)
    }

    private func persist(data: Data, kind: AppBackgroundMediaKind, fileName: String) throws {
        clearAllMediaFiles()
        let url = Self.backgroundsDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        mediaFileName = fileName
        UserDefaults.standard.set(fileName, forKey: storage.backgroundMediaFile)
        mediaKind = kind
    }

    private func reloadMediaFromDisk() {
        guard let mediaFileName else { return }
        let url = Self.backgroundsDirectory.appendingPathComponent(mediaFileName)
        guard FileManager.default.fileExists(atPath: url.path) else {
            customImage = nil
            return
        }

        if mediaKind == .video {
            customImage = Self.videoPoster(from: url)
            return
        }

        if mediaKind == .svga {
            // 预设 / 文件路径播放：不把整包 Data 常驻内存
            customImage = nil
            return
        }

        guard let data = try? Data(contentsOf: url) else {
            customImage = nil
            return
        }

        switch mediaKind {
        case .still:
            customImage = UIImage(data: data)
        case .video:
            customImage = Self.videoPoster(from: url)
        case .svga:
            customImage = nil
        }
    }

    private func migrateLegacyStillIfNeeded() {
        let legacy = Self.backgroundsDirectory.appendingPathComponent("custom.jpg")
        guard mediaFileName == nil,
              FileManager.default.fileExists(atPath: legacy.path) else { return }
        mediaFileName = "custom.jpg"
        mediaKind = .still
        UserDefaults.standard.set(mediaFileName, forKey: storage.backgroundMediaFile)
        UserDefaults.standard.set(AppBackgroundMediaKind.still.rawValue, forKey: storage.backgroundMediaKind)
    }

    /// 旧版 `custom.gif` → 抽首帧落成静图 JPEG，并删掉 gif 文件。
    private func migrateLegacyGIFIfNeeded() {
        let gifURL = Self.backgroundsDirectory.appendingPathComponent("custom.gif")
        guard mediaFileName == "custom.gif" else {
            // 非当前背景时清掉残留 gif
            try? FileManager.default.removeItem(at: gifURL)
            return
        }
        let image = customImage
            ?? (try? Data(contentsOf: gifURL)).flatMap(UIImage.init(data:))
        if let image {
            try? setCustomStillImage(image)
        } else {
            mediaFileName = nil
            customImage = nil
            UserDefaults.standard.removeObject(forKey: storage.backgroundMediaFile)
        }
        try? FileManager.default.removeItem(at: gifURL)
    }

    private func clearAllMediaFiles() {
        let names = ["custom.jpg", "custom.gif", "custom.mov", "custom.json", "custom.svga", mediaFileName].compactMap { $0 }
        for name in Set(names) {
            let url = Self.backgroundsDirectory.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func setSVGAPreset(_ id: String?) {
        svgaPresetId = id
        if let id {
            UserDefaults.standard.set(id, forKey: storage.backgroundSVGAPreset)
        } else {
            UserDefaults.standard.removeObject(forKey: storage.backgroundSVGAPreset)
        }
    }

    private func clearSVGAPreset() {
        setSVGAPreset(nil)
    }

    private static var backgroundsDirectory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = dir.appendingPathComponent("Backgrounds", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }

    private static func clampScrim(_ value: Double) -> Double {
        min(max(value, 0.35), 0.85)
    }

    private static func downscale(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return image }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    public static func videoPoster(from url: URL) -> UIImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 240, height: 240)
        let time = CMTime(seconds: 0.05, preferredTimescale: 600)
        guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// 背景导入 / 预设加载失败原因。
public enum BackgroundImageError: LocalizedError {
    /// 图片解码或 JPEG 编码失败。
    case encodeFailed
    /// 超过体积上限。
    case tooLarge
    /// Bundle 中找不到预设文件。
    case missingPreset

    public var errorDescription: String? {
        switch self {
        case .encodeFailed: return "图片处理失败，请换一张再试"
        case .tooLarge: return "文件过大，请选择较小的图片或实况图"
        case .missingPreset: return "未找到内置动画资源"
        }
    }
}
