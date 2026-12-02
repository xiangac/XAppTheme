//
//  ThemeResolveCheck.swift
//  XAppTheme
//

import Foundation

#if DEBUG
/// DEBUG 启动自检：浅深有别、各预设主色互异、自定义色相可区分。
/// 由 `ThemeManager.init` 在 DEBUG 下调用。
public enum ThemeResolveCheck {
    public static func run() {
        let palettes = ThemePalettes.all
        guard let first = palettes.first else {
            assertionFailure("XTheme: no palettes registered")
            return
        }
        let light = ThemePalettes.resolve(paletteId: first.id, dark: false)
        let dark = ThemePalettes.resolve(paletteId: first.id, dark: true)
        assert(light.surfaceLowest != dark.surfaceLowest, "\(first.id) light/dark surfaceLowest must differ")
        assert(light.primary != dark.primary, "\(first.id) light/dark primary must differ")

        for palette in palettes.dropFirst() {
            let pLight = ThemePalettes.resolve(paletteId: palette.id, dark: false)
            let pDark = ThemePalettes.resolve(paletteId: palette.id, dark: true)
            assert(light.primary != pLight.primary, "\(palette.id) primary must differ from \(first.id)")
            assert(pLight.primary != pDark.primary, "\(palette.id) light/dark primary must differ")
            // 页面底须随预设主色相区分，否则换主题整页氛围不变
            assert(
                light.customBackground != pLight.customBackground
                    || light.surfaceLow != pLight.surfaceLow,
                "\(palette.id) page background must differ from \(first.id)"
            )
        }

        if XThemeRegistry.shared.customPalette.enabled {
            let customLight = ThemePalettes.resolve(
                paletteId: ThemePalettes.customId,
                dark: false,
                customHue: 200
            )
            let customDark = ThemePalettes.resolve(
                paletteId: ThemePalettes.customId,
                dark: true,
                customHue: 200
            )
            assert(customLight.primary != customDark.primary, "custom light/dark primary must differ")
            assert(customLight.primary != light.primary, "custom hue 200 must differ from default")
            assert(
                customLight.customBackground != light.customBackground,
                "custom page background must differ from default palette"
            )
        }
    }
}
#endif
