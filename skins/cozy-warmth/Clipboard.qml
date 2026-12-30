import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    property bool open: false
    property var items: []
    onOpenChanged: if (open) list.running = true
    Process { id: list; command: ["cliphist", "list"]; stdout: StdioCollector { onStreamFinished: root.items = text.split("\n").filter(l => l).slice(0, 40) } }

    IpcHandler { target: "clipboard"; function toggle(): void { root.open = !root.open } }

    PanelWindow {
        visible: root.open
        implicitWidth: 480
        implicitHeight: 420
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-clipboard"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: ShellState.theme.surface
            border.width: 2; border.color: ShellState.theme.glassBorder
            focus: true
            Keys.onEscapePressed: root.open = false
            ListView {
                anchors { fill: parent; margins: 14 }
                clip: true; spacing: 6
                model: root.items
                delegate: Rectangle {
                    required property string modelData
                    width: ListView.view.width; height: 34; radius: 10
                    color: area.containsMouse ? ShellState.theme.cardHover : ShellState.theme.card
                    Text { x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; color: ShellState.theme.text; text: parent.modelData.slice(parent.modelData.indexOf("\t") + 1) }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: { root.open = false; Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$0" | cliphist decode | wl-copy', parent.modelData]) } }
                }
            }
        }
    }
}
