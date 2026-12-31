import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Super + I : turn widgets on and off, tune the look, drag the home screen around
Scope {
    id: root
    property bool open: false
    readonly property var t: ShellState.theme
    readonly property bool editing: t.editHome === true
    readonly property var widgets: [["clock", "Clock"], ["calendar", "Calendar"], ["player", "Music"], ["system", "System"], ["toggles", "Toggles"], ["todo", "To do"], ["search", "Search"]]
    // name, key, step, lowest, highest, starting value
    readonly property var numbers: [["Corner rounding", "largeRadius", 2, 0, 32, 18], ["Animation time", "animScale", 0.25, 0, 3, 1], ["Window border", "windowBorderSize", 1, 0, 8, 2], ["Window glow", "windowGlowSize", 2, 0, 40, 18], ["Top pill height", "pillHeight", 2, 34, 56, 44]]

    function set(key, value) {
        Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/.config/arkeko/skins/cozy-warmth/set.py", key, JSON.stringify(value)])
    }
    function edit(on) {
        set("editHome", on)
        if (on) { open = false; Hyprland.dispatch("hl.dsp.focus({ workspace = 'name:home' })") }
    }
    IpcHandler { target: "customize"; function toggle(): void { root.open = !root.open } }

    component Chip: Rectangle {
        property alias text: label.text
        property bool on: false
        signal tapped()
        width: label.implicitWidth + 24; height: 32; radius: 10
        color: on ? ShellState.theme.highlight : ShellState.theme.card
        Text { id: label; anchors.centerIn: parent; color: parent.on ? ShellState.theme.highlightText : ShellState.theme.text; font.pixelSize: 13 }
        MouseArea { anchors.fill: parent; onClicked: parent.tapped() }
    }

    PanelWindow { // the settings panel
        visible: root.open
        implicitWidth: 460
        implicitHeight: body.height + 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-customize"
        Rectangle {
            anchors.fill: parent
            radius: 18
            color: root.t.surface
            border.width: 2; border.color: root.t.glassBorder
            Column {
                id: body
                x: 20; y: 20; width: 420; spacing: 12
                Text { text: "Customize"; color: root.t.text; font.pixelSize: 18; font.bold: true }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: root.widgets
                        Chip {
                            required property var modelData
                            text: modelData[1]
                            on: root.t["show_" + modelData[0]] !== false
                            onTapped: root.set("show_" + modelData[0], !on)
                        }
                    }
                }
                Repeater {
                    model: root.numbers
                    Item {
                        id: line
                        required property var modelData
                        readonly property real value: root.t[modelData[1]] ?? modelData[5]
                        function step(way) { root.set(modelData[1], Math.max(modelData[3], Math.min(modelData[4], value + way * modelData[2]))) }
                        width: 420; height: 32
                        Text { anchors.verticalCenter: parent.verticalCenter; text: line.modelData[0]; color: root.t.text }
                        Chip { x: 270; text: "−"; onTapped: line.step(-1) }
                        Text { x: 330; anchors.verticalCenter: parent.verticalCenter; text: line.value; color: root.t.accent }
                        Chip { x: 380; text: "+"; onTapped: line.step(1) }
                    }
                }
                Row {
                    spacing: 8
                    Chip { text: "Move home widgets"; onTapped: root.edit(true) }
                    Chip { text: "Reset layout"; onTapped: root.set("layout", {}) }
                    Chip { text: "Close"; onTapped: root.open = false }
                }
            }
        }
    }

    PanelWindow { // always reachable while moving widgets
        visible: root.editing
        anchors.top: true
        margins.top: 70
        implicitWidth: 380
        implicitHeight: 48
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-editbar"
        Rectangle {
            anchors.fill: parent
            radius: 14
            color: root.t.surface
            Row {
                anchors.centerIn: parent; spacing: 12
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Drag widgets where you want them"; color: root.t.text }
                Chip { text: "Done"; on: true; onTapped: root.edit(false) }
            }
        }
    }
}
