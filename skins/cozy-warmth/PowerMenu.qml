import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    property bool open: false
    property string armed: ""
    readonly property var actions: [["Lock", "pidof hyprlock || hyprlock"], ["Sleep", "systemctl suspend"], ["Log out", "hyprctl dispatch 'hl.dsp.exit()'"], ["Restart", "systemctl reboot"], ["Shut down", "systemctl poweroff"]]
    onOpenChanged: armed = ""
    function pick(action) { // everything but Lock asks twice
        if (action[0] !== "Lock" && armed !== action[0]) { armed = action[0]; return }
        open = false
        Quickshell.execDetached(["sh", "-c", action[1]])
    }

    IpcHandler { target: "power"; function toggle(): void { root.open = !root.open } }

    PanelWindow {
        visible: root.open
        implicitWidth: 560
        implicitHeight: 110
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-power"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: ShellState.theme.surface
            border.width: 2; border.color: ShellState.theme.glassBorder
            focus: true
            Keys.onEscapePressed: root.open = false
            Row {
                anchors.centerIn: parent; spacing: 8
                Repeater {
                    model: root.actions
                    Rectangle {
                        required property var modelData
                        width: 98; height: 70; radius: 14
                        color: root.armed === modelData[0] ? ShellState.theme.warning : area.containsMouse ? ShellState.theme.cardHover : ShellState.theme.card
                        Text { anchors.centerIn: parent; text: root.armed === parent.modelData[0] ? "Sure?" : parent.modelData[0]; color: ShellState.theme.text }
                        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.pick(parent.modelData) }
                    }
                }
            }
        }
    }
}
