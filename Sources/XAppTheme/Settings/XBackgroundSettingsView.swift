//
//  XBackgroundSettingsView.swift
//  XAppTheme
//
//  通用「页面背景」设置页：主题色 / 相册 / SVGA / 蒙层 / 高对比。
//

import Photos
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 页面背景设置页。
///
/// 依赖 `ThemeHost` 注入的 `BackgroundManager`。
/// 选图 / SVGA → 经 `onOpenPreview` 交给宿主 push 预览页（不在本页再套 destination）。
///
/// ```swift
/// XBackgroundSettingsView { draft in nav.pushPreview(draft) }
/// ```
@MainActor
public struct XBackgroundSettingsView: View {
    @Environment(BackgroundManager.self) private var background

    /// 打开预览；宿主应 push `XBackgroundPreviewPage`（同栈）。
    public var onOpenPreview: (XBackgroundPreviewDraft) -> Void

    public init(onOpenPreview: @escaping (XBackgroundPreviewDraft) -> Void) {
        self.onOpenPreview = onOpenPreview
    }

    @State private var pickerItem: PhotosPickerItem?
    @State private var isImporting = false
    @State private var toastMessage: String?

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                modeCard

                if !XThemeRegistry.shared.svgaPresets.isEmpty {
                    svgaCard
                }

                if background.hasCustomMedia {
                    scrimCard
                }

                contrastCard

                Text("支持静态图、实况图（循环播放）与内置 SVGA 动画。内容卡片半透明，可透出底层背景。")
                    .font(.system(size: 12))
                    .foregroundColor(.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }
            .padding(20)
        }
        .navigationTitle(XThemeRegistry.shared.strings.backgroundNavTitle)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await openImagePreview(item) }
        }
        .alert(
            toastMessage ?? "",
            isPresented: Binding(
                get: { toastMessage != nil },
                set: { if !$0 { toastMessage = nil } }
            )
        ) {
            Button("好的", role: .cancel) {}
        }
    }

    // MARK: - Mode

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("背景来源")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.onSurface)

            Button {
                background.useThemeColor()
            } label: {
                modeRow(
                    title: XThemeRegistry.shared.strings.followThemeColor,
                    subtitle: "使用当前主题的渐变底色",
                    selected: background.mode == .themeColor
                )
            }
            .buttonStyle(.plain)

            let albumSelected = background.mode == .custom
                && (background.mediaKind == .still || background.mediaKind == .video)
            // 必须传 `photoLibrary:`，否则 `itemIdentifier == nil`，无法导出实况配对视频
            PhotosPicker(
                selection: $pickerItem,
                matching: .any(of: [.images, .livePhotos]),
                photoLibrary: .shared()
            ) {
                modeRow(
                    title: isImporting ? "处理中…" : "从相册选择图片 / 实况",
                    subtitle: "实况默认循环播放，预览中可改为静态",
                    selected: albumSelected
                )
            }
            .disabled(isImporting)

            if background.hasCustomMedia {
                Button {
                    background.useCustomIfAvailable()
                } label: {
                    modeRow(
                        title: "使用已保存的背景",
                        subtitle: "切换回上次自定义背景",
                        selected: background.mode == .custom
                    )
                }
                .buttonStyle(.plain)

                Button(role: .destructive) {
                    background.clearCustomImage()
                } label: {
                    Text("清除自定义背景")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.error)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .zenCardBackground(cornerRadius: 16)
        .paperShadow()
    }

    private var svgaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(XThemeRegistry.shared.strings.svgaSection)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.onSurface)

            ForEach(XThemeRegistry.shared.svgaPresets) { preset in
                Button {
                    onOpenPreview(.svga(presetId: preset.id))
                } label: {
                    modeRow(title: preset.name, selected: isSVGAPresetSelected(preset))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .zenCardBackground(cornerRadius: 16)
        .paperShadow()
    }

    private var scrimCard: some View {
        @Bindable var background = background
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("蒙层强度")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.onSurface)
                Spacer()
                Text("\(Int((background.scrimOpacity * 100).rounded()))%")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(.onSurfaceVariant)
            }

            Slider(value: $background.scrimOpacity, in: 0.35...0.85, step: 0.01)
                .tint(Color.themePrimary)

            Text("动画与实况背景建议略提高蒙层，避免文字发花。")
                .font(.system(size: 12))
                .foregroundColor(.onSurfaceVariant)
        }
        .padding(16)
        .zenCardBackground(cornerRadius: 16)
        .paperShadow()
    }

    private var contrastCard: some View {
        @Bindable var background = background
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("高对比覆盖层")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.onSurface)
                    Text("用于相机/扫码页，复杂背景时让提示文案更清晰。")
                        .font(.system(size: 12))
                        .foregroundColor(.onSurfaceVariant)
                }
                Spacer()
                Toggle("", isOn: $background.highContrastOverlayEnabled)
                    .labelsHidden()
                    .tint(.themePrimary)
            }
        }
        .padding(16)
        .zenCardBackground(cornerRadius: 16)
        .paperShadow()
    }

    private func modeRow(title: String, subtitle: String? = nil, selected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundColor(selected ? .primary : .outline.opacity(0.5))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.onSurface)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.onSurfaceVariant)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func isSVGAPresetSelected(_ preset: BackgroundSVGAPreset) -> Bool {
        background.mode == .custom
            && background.mediaKind == .svga
            && background.svgaPresetId == preset.id
    }

    private func openImagePreview(_ item: PhotosPickerItem) async {
        isImporting = true
        defer {
            isImporting = false
            pickerItem = nil
        }
        do {
            let draft = try await BackgroundPickerLoader.draft(from: item)
            onOpenPreview(draft)
        } catch {
            toastMessage = error.localizedDescription
        }
    }
}

// MARK: - Preview draft

/// 背景预览草稿（宿主 path 应只带 id，经 staging 取本值，避免大 Data 进 NavigationPath）。
public enum XBackgroundPreviewDraft: Hashable {
    case image(Data)
    /// 实况：同时带静帧与运动轨；`playAsVideo` 由预览页切换写入。
    case livePhoto(still: Data, videoURL: URL, playAsVideo: Bool)
    case video(URL)
    case svga(presetId: String)
}

/// 页面背景“会员特权”类型：用于宿主（App）决定如何弹付费墙并在订阅后续跑。
public enum BackgroundPremiumFeature: Sendable, Hashable {
    /// 自定义图片 / 实况 / 视频（静图、实况循环、纯视频）。
    case customMedia
    /// 自定义 SVGA 动画背景。
    case svga
}

/// 草稿预览：全屏媒体 + 底部悬浮「完成」；点「完成」写入 `BackgroundManager` 后回调 `onFinished`。
@MainActor
public struct XBackgroundPreviewPage: View {
    @Environment(BackgroundManager.self) private var background

    private let onFinished: () -> Void
    private let premiumGate: ((BackgroundPremiumFeature, @escaping () -> Void) -> Void)?

    @State private var imageData: Data?
    @State private var liveStillData: Data?
    @State private var videoURL: URL?
    @State private var isLivePhoto: Bool
    @State private var playLiveAsVideo: Bool
    @State private var selectedPresetId: String
    @State private var pickerItem: PhotosPickerItem?
    @State private var isReloading = false
    @State private var toastMessage: String?

    private var isAnimationPresetMode: Bool {
        imageData == nil && liveStillData == nil && videoURL == nil
    }

    /// 从相册选图进入（含实况 / 纯视频），可在预览内更换。
    private var isAlbumPreviewMode: Bool { !isAnimationPresetMode }

    /// 导航标题：静态图 / 实况图 / 动画预设名（随预览类型与滑动切换）。
    private var titleText: String {
        if isLivePhoto {
            return "实况图片"
        }
        if imageData != nil {
            return "静态图片"
        }
        if videoURL != nil {
            return "循环视频"
        }
        return XThemeRegistry.shared.svgaPresets.first(where: { $0.id == selectedPresetId })?.name
            ?? "SVGA 动画"
    }

    public init(
        initial: XBackgroundPreviewDraft,
        premiumGate: ((BackgroundPremiumFeature, @escaping () -> Void) -> Void)? = nil,
        onFinished: @escaping () -> Void
    ) {
        self.onFinished = onFinished
        self.premiumGate = premiumGate
        switch initial {
        case .image(let data):
            _imageData = State(initialValue: data)
            _liveStillData = State(initialValue: nil)
            _videoURL = State(initialValue: nil)
            _isLivePhoto = State(initialValue: false)
            _playLiveAsVideo = State(initialValue: false)
            _selectedPresetId = State(initialValue: "")
        case .livePhoto(let still, let url, let playAsVideo):
            _imageData = State(initialValue: nil)
            _liveStillData = State(initialValue: still)
            _videoURL = State(initialValue: url)
            _isLivePhoto = State(initialValue: true)
            _playLiveAsVideo = State(initialValue: playAsVideo)
            _selectedPresetId = State(initialValue: "")
        case .video(let url):
            _imageData = State(initialValue: nil)
            _liveStillData = State(initialValue: nil)
            _videoURL = State(initialValue: url)
            _isLivePhoto = State(initialValue: false)
            _playLiveAsVideo = State(initialValue: true)
            _selectedPresetId = State(initialValue: "")
        case .svga(let presetId):
            _imageData = State(initialValue: nil)
            _liveStillData = State(initialValue: nil)
            _videoURL = State(initialValue: nil)
            _isLivePhoto = State(initialValue: false)
            _playLiveAsVideo = State(initialValue: false)
            _selectedPresetId = State(initialValue: presetId)
        }
    }

    public var body: some View {
        // 外层留在安全区内：底栏能读到真实 bottom inset（避免整页 ignoresSafeArea 后 inset=0）。
        // 媒体另开一层 ignoresSafeArea，铺满状态栏 / 导航栏背后，与 AppBackgroundLayer、扫码页一致。
        GeometryReader { safeGeo in
            let contentWidth = safeGeo.size.width
            let confirmWidth = contentWidth * (2.0 / 3.0)
            let sidePad: CGFloat = 20
            let gap: CGFloat = 12
            let changeWidth = max(56, contentWidth - sidePad * 2 - gap - confirmWidth)
            let bottomPad = max(safeGeo.safeAreaInsets.bottom, 16) + 8

            ZStack {
                GeometryReader { full in
                    let size = full.size
                    ZStack {
                        Group {
                            if isAnimationPresetMode {
                                // SVGA：不套外层 clipped（SwiftSVGAPlayer 可见性判断）；裁切在 HostView。
                                previewMedia(size: size)
                                    .frame(width: size.width, height: size.height)
                            } else {
                                previewMedia(size: size)
                                    .frame(width: size.width, height: size.height)
                                    .clipped()
                            }
                        }
                        .id(previewMediaToken)

                        Color.surfaceLow.opacity(background.scrimOpacity)
                            .frame(width: size.width, height: size.height)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()

                // 底部控件浮在媒体之上，不参与挤占布局；padding 用外层测得的安全区
                VStack(spacing: 12) {
                    if isLivePhoto {
                        Picker("展示方式", selection: $playLiveAsVideo) {
                            Text("静态").tag(false)
                            Text("循环").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                    }

                    HStack(spacing: gap) {
                        if !isAlbumPreviewMode {
                            Spacer(minLength: 0)
                        }

                        Button(action: confirm) {
                            Text("完成")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: confirmWidth)
                                .padding(.vertical, 14)
                                .background(Color.themePrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        if isAlbumPreviewMode {
                            PhotosPicker(
                                selection: $pickerItem,
                                matching: .any(of: [.images, .livePhotos]),
                                photoLibrary: .shared()
                            ) {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.themePrimary)
                                    .frame(width: changeWidth)
                                    .padding(.vertical, 14)
                                    .background(Color.cardFill)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(isReloading)
                            .accessibilityLabel(isReloading ? "加载中" : "更换照片")
                        } else {
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.horizontal, sidePad)
                }
                .padding(.bottom, bottomPad)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .navigationTitle(titleText)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await reloadFromPicker(item) }
        }
        .alert(
            toastMessage ?? "",
            isPresented: Binding(
                get: { toastMessage != nil },
                set: { if !$0 { toastMessage = nil } }
            )
        ) {
            Button("好的", role: .cancel) {}
        }
    }

    private var previewMediaToken: String {
        if isLivePhoto {
            return "live-\(playLiveAsVideo)-\(videoURL?.absoluteString ?? "")"
        }
        if let imageData {
            return "image-\(imageData.count)"
        }
        if let videoURL {
            return "video-\(videoURL.absoluteString)"
        }
        return "svga-\(selectedPresetId)"
    }

    @ViewBuilder
    private func previewMedia(size: CGSize) -> some View {
        if isLivePhoto, let liveStillData, let videoURL {
            if playLiveAsVideo {
                LoopingVideoBackgroundView(url: videoURL)
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else if let image = UIImage(data: liveStillData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                Color.surfaceLow.frame(width: size.width, height: size.height)
            }
        } else if let imageData, let image = UIImage(data: imageData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
        } else if let videoURL {
            LoopingVideoBackgroundView(url: videoURL)
                .frame(width: size.width, height: size.height)
                .clipped()
        } else if imageData != nil {
            Color.surfaceLow.frame(width: size.width, height: size.height)
        } else if isAnimationPresetMode {
            // Page TabView 默认会再缩进安全区；与外层全屏 GeometryReader 对齐，显式铺满。
            TabView(selection: $selectedPresetId) {
                ForEach(XThemeRegistry.shared.svgaPresets) { preset in
                    Group {
                        if let url = try? BackgroundManager.resolveSVGAPresetURL(preset) {
                            SVGABackgroundView(source: .fileURL(url))
                        } else {
                            Color.surfaceLow
                        }
                    }
                    .frame(width: size.width, height: size.height)
                    .ignoresSafeArea()
                    .tag(preset.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
        } else {
            Color.surfaceLow.frame(width: size.width, height: size.height)
        }
    }

    private func reloadFromPicker(_ item: PhotosPickerItem) async {
        isReloading = true
        defer {
            isReloading = false
            pickerItem = nil
        }
        do {
            apply(draft: try await BackgroundPickerLoader.draft(from: item))
        } catch {
            toastMessage = error.localizedDescription
        }
    }

    private func apply(draft: XBackgroundPreviewDraft) {
        switch draft {
        case .image(let data):
            imageData = data
            liveStillData = nil
            videoURL = nil
            isLivePhoto = false
            playLiveAsVideo = false
        case .livePhoto(let still, let url, let playAsVideo):
            imageData = nil
            liveStillData = still
            videoURL = url
            isLivePhoto = true
            playLiveAsVideo = playAsVideo
        case .video(let url):
            imageData = nil
            liveStillData = nil
            videoURL = url
            isLivePhoto = false
            playLiveAsVideo = true
        case .svga(let presetId):
            imageData = nil
            liveStillData = nil
            videoURL = nil
            isLivePhoto = false
            playLiveAsVideo = false
            selectedPresetId = presetId
        }
    }

    private func confirm() {
        let draft: XBackgroundPreviewDraft
        if isLivePhoto, let liveStillData, let videoURL {
            draft = .livePhoto(still: liveStillData, videoURL: videoURL, playAsVideo: playLiveAsVideo)
        } else if let imageData {
            draft = .image(imageData)
        } else if let videoURL {
            draft = .video(videoURL)
        } else {
            draft = .svga(presetId: selectedPresetId)
        }
        if case .svga(let presetId) = draft,
           XThemeRegistry.shared.svgaPresets.first(where: { $0.id == presetId }) == nil {
            toastMessage = "未找到该 SVGA 预设"
            return
        }
        // 非会员：保存点阻断，订阅后续跑 commit。
        if let premiumGate {
            let feature: BackgroundPremiumFeature = {
                switch draft {
                case .svga: return .svga
                default: return .customMedia
                }
            }()
            premiumGate(feature) {
                do {
                    try commit(draft)
                    onFinished()
                } catch {
                    toastMessage = error.localizedDescription
                }
            }
            return
        }

        do {
            try commit(draft)
            onFinished()
        } catch {
            toastMessage = error.localizedDescription
        }
    }

    private func commit(_ draft: XBackgroundPreviewDraft) throws {
        switch draft {
        case .image(let data):
            try background.setCustomMediaFromImageData(data)
        case .livePhoto(let still, let videoURL, let playAsVideo):
            if playAsVideo {
                try background.setCustomVideo(from: videoURL)
            } else {
                try background.setCustomMediaFromImageData(still)
            }
        case .video(let url):
            try background.setCustomVideo(from: url)
        case .svga(let presetId):
            let preset = XThemeRegistry.shared.svgaPresets.first(where: { $0.id == presetId })!
            try background.applySVGAPreset(preset)
        }
    }
}

// MARK: - PhotosPicker loaders

private enum BackgroundPickerLoader {
    /// 实况同时保留静帧 + 运动轨；否则走静图 / 纯视频。
    static func draft(from item: PhotosPickerItem) async throws -> XBackgroundPreviewDraft {
        let stillData = try await item.loadTransferable(type: PickedMediaPayload.self)?.data

        // 优先经 PHAsset 导出配对轨（需 PhotosPicker(photoLibrary:) 才有 itemIdentifier）
        if let videoURL = try await exportLivePhotoVideo(from: item) {
            if let stillData {
                // 选实况默认循环；预览里可切回静态
                return .livePhoto(still: stillData, videoURL: videoURL, playAsVideo: true)
            }
            return .video(videoURL)
        }

        // 无 identifier 时的兜底：部分实况仍能以 movie Transferable 交出运动轨
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }),
           let movie = try await item.loadTransferable(type: PickedMovieFile.self) {
            if let stillData, looksLikeLivePhoto(item) {
                return .livePhoto(still: stillData, videoURL: movie.url, playAsVideo: true)
            }
            return .video(movie.url)
        }

        guard let stillData else {
            throw BackgroundImageError.encodeFailed
        }
        return .image(stillData)
    }

    private static func looksLikeLivePhoto(_ item: PhotosPickerItem) -> Bool {
        item.supportedContentTypes.contains { type in
            type.conforms(to: .livePhoto)
                || type.identifier == "com.apple.live-photo"
                || type.identifier == "com.apple.live-photo-bundle"
        }
    }

    /// 从实况图导出配对视频到临时文件。
    ///
    /// 依赖 `item.itemIdentifier`；未绑定 `photoLibrary: .shared()` 时恒为 `nil`。
    private static func exportLivePhotoVideo(from item: PhotosPickerItem) async throws -> URL? {
        guard let identifier = item.itemIdentifier else { return nil }
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
        guard let asset = assets.firstObject,
              asset.mediaSubtypes.contains(.photoLive) else {
            return nil
        }

        let resources = PHAssetResource.assetResources(for: asset)
        guard let videoResource = resources.first(where: { $0.type == .pairedVideo }) else {
            return nil
        }

        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("bg-live-\(UUID().uuidString).mov")
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }

        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHAssetResourceManager.default().writeData(for: videoResource, toFile: dest, options: options) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
        return dest
    }
}

/// PhotosPicker → 原始 Data（静图）
private struct PickedMediaPayload: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            PickedMediaPayload(data: data)
        }
    }
}

/// PhotosPicker → 视频临时文件（部分实况 / 视频可选中）
private struct PickedMovieFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("bg-movie-\(UUID().uuidString).mov")
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedMovieFile(url: dest)
        }
    }
}

