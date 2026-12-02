//
//  AppBackgroundLayer.swift
//  XAppTheme
//
//  全局页面底渲染：主题色淡渐变（随主色相）或 自定义媒体 + 蒙层。
//

import AVFoundation
import SwiftSVGAPlayer
import SwiftUI

/// 全屏背景层（不接收点击）。读 `@Environment` 的 Background / Theme。
///
/// 通常由 `ThemeHost` 或 `.appChromeBackground()` 自动挂载，业务页很少直接使用。
public struct AppBackgroundLayer: View {
    @Environment(BackgroundManager.self) private var background
    /// 订主题：换色板 / 色相时重算淡渐变两端。
    @Environment(ThemeManager.self) private var theme

    public init() {}

    public var body: some View {
        Group {
            if background.mode == .custom, background.hasCustomMedia {
                customMediaBackground
            } else {
                themeColorBackground
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .id(background.renderToken)
    }

    /// 跟随主题：顶亮底沉的同色相渐变；斜向 + 中段插值，比两端竖向更容易扫到过渡。
    private var themeColorBackground: some View {
        let colors = theme.tokenColors
        let top = Color(rgb: colors.customBackground)
        let bottom = Color(rgb: colors.surfaceLow)
        // 中间档略偏 bottom，拉长下半屏的「沉下去」感
        let mid = Color(
            rgb: Self.blendRGB(colors.customBackground, colors.surfaceLow, t: 0.42)
        )
        return LinearGradient(
            colors: [top, mid, bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        // 换色板 / 自定义色相 / 深浅时强制刷新，避免静态 Color token 订阅漏订
        .id("page-\(theme.paletteId)-\(theme.isDark)-\(Int(theme.customHue))")
    }

    /// 两枚 `0xRRGGBB` 按 `t`（0…1）线性插值，供渐变中段。
    private static func blendRGB(_ a: UInt32, _ b: UInt32, t: Double) -> UInt32 {
        let t = min(1, max(0, t))
        func channel(_ hex: UInt32, shift: UInt32) -> Double {
            Double((hex >> shift) & 0xFF)
        }
        func mix(_ x: Double, _ y: Double) -> UInt32 {
            UInt32((x + (y - x) * t).rounded())
        }
        let r = mix(channel(a, shift: 16), channel(b, shift: 16))
        let g = mix(channel(a, shift: 8), channel(b, shift: 8))
        let bl = mix(channel(a, shift: 0), channel(b, shift: 0))
        return (r << 16) | (g << 8) | bl
    }

    @ViewBuilder
    private var customMediaBackground: some View {
        GeometryReader { geo in
            ZStack {
                switch background.mediaKind {
                case .still:
                    if let image = background.customImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                case .video:
                    if let url = background.mediaFileURL {
                        LoopingVideoBackgroundView(url: url)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                case .svga:
                    // 不套 `.clipped()`：外层 clipsToBounds 会让 SwiftSVGAPlayer 误判「不可见」
                    // 而永久停在首帧（见 SVGABackgroundView 注释）。
                    if let source = Self.svgaSource(for: background) {
                        SVGABackgroundView(source: source)
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }

                Color.surfaceLow.opacity(background.scrimOpacity)
            }
        }
    }

    /// 优先 Bundle 预设；否则落盘文件。
    private static func svgaSource(for background: BackgroundManager) -> SVGASource? {
        if let id = background.svgaPresetId,
           let preset = XThemeRegistry.shared.svgaPresets.first(where: { $0.id == id }),
           let url = try? BackgroundManager.resolveSVGAPresetURL(preset) {
            return .fileURL(url)
        }
        if let url = background.mediaFileURL {
            return .fileURL(url)
        }
        return nil
    }
}

extension View {
    /// 在当前页背后铺全局背景，用于穿透 `NavigationStack` 默认不透明底。
    ///
    /// Push / 独立导航栈页面请加上本修饰符，并建议配合：
    /// `.toolbarBackground(.hidden, for: .navigationBar)`。
    public func appChromeBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                AppBackgroundLayer()
            }
    }
}

/// 静音循环播放本地视频（实况运动轨等）作为背景。
public struct LoopingVideoBackgroundView: UIViewRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public final class PlayerContainerView: UIView {
        public override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    public final class Coordinator {
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
        var currentURL: URL?
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.backgroundColor = .clear
        view.playerLayer.videoGravity = .resizeAspectFill
        installPlayer(on: view, context: context)
        return view
    }

    public func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        if context.coordinator.currentURL != url {
            installPlayer(on: uiView, context: context)
        }
    }

    public static func dismantleUIView(_ uiView: PlayerContainerView, coordinator: Coordinator) {
        coordinator.player?.pause()
        coordinator.looper = nil
        coordinator.player = nil
        uiView.playerLayer.player = nil
    }

    private func installPlayer(on view: PlayerContainerView, context: Context) {
        context.coordinator.player?.pause()
        context.coordinator.looper = nil

        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        queue.isMuted = true
        let looper = AVPlayerLooper(player: queue, templateItem: item)
        context.coordinator.player = queue
        context.coordinator.looper = looper
        context.coordinator.currentURL = url
        view.playerLayer.player = queue
        queue.play()
    }
}

/// 全屏循环 SVGA 背景（SwiftSVGAPlayer）。
///
/// 不用库自带的 `SVGAPlayerView`：它在 `updateUIView` 里立刻 `play`，此时
/// GeometryReader / 外层 `clipsToBounds` 常让 `isFrameRenderableInHierarchy == false`，
/// 播放被推迟到 `needsPlaybackOnWindowAttach`，而 window 已挂上时不会再回调 → **只剩首帧静态图**。
///
/// 本封装：
/// - `usesExternalVisibilityControl = true`：背景层由我们保证可见，跳过层级裁剪判断
/// - `layoutSubviews` 里在有尺寸时 `resume()`：补上「加载完成时尚未 layout」的 deferred 播放
public struct SVGABackgroundView: UIViewRepresentable {
    public let source: SVGASource

    public init(source: SVGASource) {
        self.source = source
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public func makeUIView(context: Context) -> HostView {
        let host = HostView()
        host.player.contentMode = .scaleAspectFill
        host.player.isMuted = true
        host.player.displayLinkRunLoopMode = .common
        host.player.usesExternalVisibilityControl = true
        host.player.backgroundColor = .clear
        host.backgroundColor = .clear
        host.isUserInteractionEnabled = false
        return host
    }

    public func updateUIView(_ host: HostView, context: Context) {
        let player = host.player
        player.contentMode = .scaleAspectFill
        player.isMuted = true
        player.displayLinkRunLoopMode = .common
        player.usesExternalVisibilityControl = true

        if context.coordinator.lastSource != source {
            context.coordinator.lastSource = source
            player.play(source, loop: .forever)
        } else if player.window != nil, player.bounds.width > 0, player.bounds.height > 0 {
            // SwiftUI 反复 update 时：若上次 play 被 deferred，这里补 resume。
            player.resume()
        }
    }

    public static func dismantleUIView(_ host: HostView, coordinator: Coordinator) {
        host.player.pause()
        host.player.stop(then: .clearLayers)
    }

    public final class Coordinator {
        var lastSource: SVGASource?
    }

    /// 包一层：在自身 layout 完成后再驱动 player 尺寸与 resume。
    public final class HostView: UIView {
        let player = SwiftSVGAPlayerView()

        override init(frame: CGRect) {
            super.init(frame: frame)
            clipsToBounds = true
            addSubview(player)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override public func layoutSubviews() {
            super.layoutSubviews()
            player.frame = bounds
            // 尺寸从 0 → 有效时，把 deferred pause 拉起来
            guard bounds.width > 0, bounds.height > 0, player.window != nil else { return }
            player.resume()
        }
    }
}
