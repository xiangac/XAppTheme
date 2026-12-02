//
//  ThemeHost.swift
//  XAppTheme
//
//  挂在 WindowGroup 根上：注入环境、落实浅深色、铺根级背景、同步系统 colorScheme。
//

import SwiftUI

/// 主题系统的根容器。每个 Window 场景应包一层。
///
/// 完成的工作：
/// 1. 底层 `AppBackgroundLayer`（无 NavigationStack 的页面也能看到背景）
/// 2. `.environment(ThemeManager)` / `.environment(BackgroundManager)`
/// 3. `.preferredColorScheme` 落实浅深色
/// 4. `.tint` 跟主色，并让 `@Observable` 变化触发整树刷新
/// 5. 把环境 `colorScheme` 写回 `theme.systemColorScheme`（供「跟随系统」）
///
/// ```swift
/// ThemeHost(theme: ThemeManager.shared, background: BackgroundManager.shared) {
///     ContentView()
/// }
/// ```
public struct ThemeHost<Content: View>: View {
    @Bindable public var theme: ThemeManager
    @Bindable public var background: BackgroundManager
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder public var content: () -> Content

    /// - Parameters:
    ///   - theme: 通常传 `ThemeManager.shared`（经 `@State` 持有以驱动刷新）。
    ///   - background: 通常传 `BackgroundManager.shared`。
    ///   - content: 业务根视图。
    public init(
        theme: ThemeManager,
        background: BackgroundManager,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.theme = theme
        self.background = background
        self.content = content
    }

    public var body: some View {
        ZStack {
            AppBackgroundLayer()
                .id(background.renderToken)
            content()
        }
        .environment(theme)
        .environment(background)
        .preferredColorScheme(theme.preferredColorScheme)
        .tint(Color(rgb: theme.tokenColors.primary))
        .onAppear { theme.systemColorScheme = colorScheme }
        .onChange(of: colorScheme) { _, newValue in
            theme.systemColorScheme = newValue
        }
    }
}
