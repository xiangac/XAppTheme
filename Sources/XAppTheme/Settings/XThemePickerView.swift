//
//  XThemePickerView.swift
//  XAppTheme
//
//  通用「主题色」设置页：预览 + 色相条 + 预设网格。
//

import SwiftUI

/// 主题色设置页。
///
/// 依赖 `ThemeHost` 注入的 `ThemeManager`。典型用法：
/// ```swift
/// NavigationLink { XThemePickerView() } label: { Text("主题色") }
/// ```
///
/// - 色相条：拖动只改本地 draft；松手再 `applyCustomHue`（避免每帧全局换肤）
/// - 预设：`selectPreset`
public struct XThemePickerView: View {
    @Environment(ThemeManager.self) private var theme
    /// 宿主提供的“会员弹墙 + 购买后续跑”入口。
    /// 若为 nil，则不做会员限制，直接应用自定义色相。
    private let premiumGate: ((@escaping () -> Void) -> Void)?
    /// 色相条拖动中的本地色相；松手前不写 `ThemeManager`。
    @State private var draftHue: Double = ThemePaletteGenerator.defaultHue
    @State private var isDraggingHue = false

    public init(premiumGate: ((@escaping () -> Void) -> Void)? = nil) {
        self.premiumGate = premiumGate
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                previewSection
                hueBarSection
                presetSection
            }
            .padding(20)
        }
        .navigationTitle(XThemeRegistry.shared.strings.themeColorNavTitle)
        .onAppear { draftHue = theme.customHue }
        .onChange(of: theme.customHue) { _, newValue in
            guard !isDraggingHue else { return }
            draftHue = newValue
        }
    }

    // MARK: - Preview

    /// 拖动或已在自定义色板时用 draft 生成预览；否则用当前全局 token。
    private var previewColors: ThemeColors {
        if isDraggingHue || theme.isCustomPalette {
            return ThemePaletteGenerator.generate(hue: draftHue, dark: theme.isDark)
        }
        return theme.tokenColors
    }

    private var previewTitle: String {
        if isDraggingHue || theme.isCustomPalette {
            return XThemeRegistry.shared.customPalette.displayName
        }
        return theme.paletteDisplayName
    }

    private var previewSection: some View {
        let colors = previewColors
        let primary = Color(rgb: colors.primary)
        return VStack(spacing: 16) {
            Circle()
                .fill(primary)
                .frame(width: 72, height: 72)
                .shadow(color: primary.opacity(0.25), radius: 12, y: 4)

            Text(previewTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.onSurface)

            HStack(spacing: 10) {
                tokenSwatch(Color(rgb: colors.primary), label: "主色")
                tokenSwatch(Color(rgb: colors.primaryContainer), label: "容器")
                tokenSwatch(Color(rgb: colors.primaryFixed), label: "浅底")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func tokenSwatch(_ color: Color, label: String) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 8)
                .fill(color)
                .frame(width: 44, height: 44)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.onSurfaceVariant)
        }
    }

    // MARK: - Hue bar

    @ViewBuilder
    private var hueBarSection: some View {
        if XThemeRegistry.shared.customPalette.enabled {
        VStack(alignment: .leading, spacing: 12) {
            Text(XThemeRegistry.shared.strings.hueSection)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.onSurface)

            HueSliderBar(
                hue: draftHue,
                onHueChange: { newHue in
                    if !isDraggingHue { isDraggingHue = true }
                    draftHue = newHue
                },
                onHueCommit: {
                    let hueToApply = draftHue
                    if let premiumGate {
                        // 先走宿主的“付费后续跑”，避免非订阅直接应用自定义色相。
                        premiumGate {
                            theme.applyCustomHue(hueToApply)
                            isDraggingHue = false
                        }
                    } else {
                        theme.applyCustomHue(hueToApply)
                        isDraggingHue = false
                    }
                }
            )
            .frame(height: 40)

            Text("\(Int(draftHue.rounded()))°")
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.onSurfaceVariant)
        }
        .padding(16)
        .zenCardBackground(cornerRadius: 16)
        }
    }

    // MARK: - Presets

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(XThemeRegistry.shared.strings.presetSection)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.onSurface)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 10)], spacing: 10) {
                ForEach(ThemePalettes.all) { palette in
                    presetChip(palette)
                }
            }
        }
    }

    private func presetChip(_ palette: ThemePalette) -> some View {
        let selected = !theme.isCustomPalette && theme.paletteId == palette.id
        return Button {
            theme.selectPreset(palette)
            draftHue = theme.customHue
            isDraggingHue = false
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(rgb: palette.light.primary))
                    .frame(width: 20, height: 20)
                Text(palette.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.onSurface)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.themePrimary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .zenCardBackground(cornerRadius: 12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Color.themePrimary.opacity(0.5) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Hue slider

private struct HueSliderBar: View {
    let hue: Double
    let onHueChange: (Double) -> Void
    let onHueCommit: () -> Void

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let thumbX = CGFloat(hue / 360) * width

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        LinearGradient(
                            colors: (0...11).map { Color(hue: Double($0) / 12, saturation: 0.75, brightness: 0.85) },
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                Circle()
                    .fill(Color(hue: hue / 360, saturation: 0.55, brightness: 0.75))
                    .frame(width: 28, height: 28)
                    .overlay(Circle().stroke(Color.surfaceLowest, lineWidth: 3))
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    .offset(x: min(max(thumbX - 14, 0), width - 28))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let x = min(max(value.location.x, 0), width)
                        onHueChange(Double(x / width) * 360)
                    }
                    .onEnded { _ in
                        onHueCommit()
                    }
            )
        }
    }
}
