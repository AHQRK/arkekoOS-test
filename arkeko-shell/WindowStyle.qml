import QtQuick
import Quickshell

// sends the active skin's window colors to Hyprland whenever the skin changes
Scope {
    id: root
    property var theme: ShellState.theme
    onThemeChanged: delay.restart()
    Component.onCompleted: delay.restart()

    // only accept real color and number values, skins can come from other people
    function rgba(value, fallback) { return /^rgba\([0-9a-fA-F]{8}\)$/.test(value) ? value : fallback }
    function hex(value, fallback) { return "0x" + (/^#[0-9a-fA-F]{8}$/.test(value) ? value : fallback).slice(1) }
    function num(value, fallback) { return Number.isFinite(value) ? Math.round(value) : fallback }

    function apply() {
        let t = root.theme
        let code = "hl.config({ general = { border_size = " + num(t.windowBorderSize, 2)
            + ", col = { active_border = { colors = { '" + rgba(t.windowBorderA, "rgba(dc143cee)") + "', '" + rgba(t.windowBorderB, "rgba(e5e4e2aa)") + "' }, angle = 45 }"
            + ", inactive_border = '" + rgba(t.windowBorderInactive, "rgba(2a2e38aa)") + "' } }"
            + ", decoration = { rounding = " + num(t.windowRounding, 10)
            + ", shadow = { range = " + num(t.windowGlowSize, 4)
            + ", color = " + hex(t.windowGlow, "#ee1a1a1a")
            + ", color_inactive = " + hex(t.windowShadow, "#ee1a1a1a") + " } } })"
        // saved to a file hyprland.lua loads, so a reload keeps these colors
        Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.config/arkeko && printf "%s" "$0" > ~/.config/arkeko/window.lua && hyprctl eval "$0"', code])
    }

    Timer { id: delay; interval: 200; onTriggered: root.apply() } //lets skin.json finish loading
}
