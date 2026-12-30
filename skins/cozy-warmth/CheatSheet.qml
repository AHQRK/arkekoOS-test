import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Super + / shows the keyboard shortcuts
Scope {
    id: root
    property bool open: false
    readonly property var keys: [
        ["Super", "Home screen"], ["Super + Tab", "Overview"], ["Super + Z / X", "Minimize / restore"], ["Super + G", "Next skin"],
        ["Super + Q", "Terminal"], ["Super + C", "Close window"], ["Super + E", "Files"],
        ["Super + V", "Float window"], ["Super + J", "Flip split"], ["Super + 1-0", "Go to desktop"],
        ["Super + Shift + 1-0", "Send window there"], ["Super + S", "Scratchpad"], ["Super + Space", "Launcher"],
        ["Super + W", "Wallpapers"], ["Super + N", "Sidebar"], ["Super + /", "This list"], ["Super + Shift + P", "Power menu"], ["Super + I", "Customize"], ["Super + Shift + V", "Clipboard"], ["Print", "Screenshot"], ["Shift + Print", "Copy an area"]
    ]
    IpcHandler { target: "cheatsheet"; function toggle(): void { root.open = !root.open } }

    PanelWindow {
        visible: root.open
        implicitWidth: 440
        implicitHeight: list.height + 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-cheatsheet"
        Rectangle {
            anchors.fill: parent
            radius: ShellState.theme.largeRadius
            color: ShellState.theme.surface
            border.width: 2; border.color: ShellState.theme.glassBorder
            MouseArea { anchors.fill: parent; onClicked: root.open = false }
            Column {
                id: list
                x: 20; y: 20; width: 400; spacing: 8
                Text { text: "Shortcuts  (click to close)"; color: ShellState.theme.text; font.pixelSize: 16; font.bold: true }
                Repeater {
                    model: root.keys
                    Item {
                        required property var modelData
                        width: 400; height: 20
                        Text { text: parent.modelData[0]; color: ShellState.theme.accent; font.pixelSize: 14 }
                        Text { x: 200; text: parent.modelData[1]; color: ShellState.theme.text; font.pixelSize: 14 }
                    }
                }
            }
        }
    }
}
