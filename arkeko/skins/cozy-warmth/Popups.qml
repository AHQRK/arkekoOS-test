import Qt5Compat.GraphicalEffects
import qs
import QtQuick
import qs
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire

// notifications (top right) and the volume / brightness popup (bottom middle)
Scope {
    id: root
    readonly property var t: ShellState.theme
    readonly property var sink: Pipewire.defaultAudioSink
    property bool ready: false
    property bool shown: false
    property string kind: "Volume"
    property real value: 0

    function osd(name, amount) {
        if (!ready || ShellState.hideForFullscreen) return
        kind = name
        value = amount
        shown = true
        hide.restart()
    }
    function showVolume() {
        if (sink?.audio) osd(sink.audio.muted ? "Muted" : "Volume", sink.audio.volume)
    }

    PwObjectTracker { objects: [root.sink] }
    Connections {
        target: root.sink?.audio ?? null
        function onVolumesChanged() { root.showVolume() }
        function onMutedChanged() { root.showVolume() }
    }
    Timer { interval: 1500; running: true; onTriggered: root.ready = true } // stays quiet at startup
    Timer { id: hide; interval: 1200; onTriggered: root.shown = false }

    IpcHandler { target: "osd"; function light(): void { lightRead.running = true } }
    Process {
        id: lightRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: root.osd("Brightness", parseInt(text.split(",")[3]) / 100 || 0) }
    }

    NotificationServer {
        id: server
        bodySupported: true
        imageSupported: true
        onNotification: n => { if (!ShellState.hideForFullscreen) n.tracked = true }
    }

    PanelWindow {
        anchors { top: true; right: true }
        margins { top: 64; right: 12 }
        implicitWidth: 340
        implicitHeight: Math.max(1, list.height)
        exclusiveZone: 0
        color: "transparent"
        visible: server.trackedNotifications.values.length > 0 && !ShellState.hideForFullscreen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-notify"

        Column {
            id: list
            width: 340
            spacing: 8
            Repeater {
                model: server.trackedNotifications
                Rectangle {
                    id: card
                    required property var modelData
                    property bool inView: false
                    readonly property bool urgent: modelData.urgency === NotificationUrgency.Critical
                    width: 340
                    height: Math.max(40, words.height) + 24
                    radius: ShellState.theme.panelRadius
                    color: root.t.surface
                    border.width: 0; border.color: urgent ? ShellState.theme.warning : root.t.border
                    Component.onCompleted: inView = true
                    transform: Translate {
                        x: card.inView ? 0 : 360
                        Behavior on x { NumberAnimation { duration: 280 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
                    }
                    Image { // picture it sent, else the app's icon
                        x: 14; y: 12; width: 40; height: 40
                        sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectFit
                        source: card.modelData.image || Quickshell.iconPath(card.modelData.appIcon || card.modelData.desktopEntry, card.urgent ? "dialog-warning" : "dialog-information")
                    }
                    Column {
                        id: words
                        x: 66; y: 12; width: 260; spacing: 4
                        Text { width: 260; elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: 11; color: card.urgent ? ShellState.theme.warning : root.t.accent; text: (card.urgent ? "⚠ Warning  •  " : "") + (card.modelData.appName || "System") }
                        Text { width: 260; elide: Text.ElideRight; textFormat: Text.PlainText; color: root.t.text; font.bold: true; text: card.modelData.summary }
                        Text { width: 260; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText; color: root.t.textMuted; text: card.modelData.body; visible: text !== "" }
                    }
                    Glow { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: parent.width * 0.7 }
                    Timer { interval: card.urgent ? 10000 : 4000; running: true; onTriggered: card.inView = false }
                    Timer { interval: 300; running: !card.inView && card.width > 0; onTriggered: card.modelData.expire() }
                    MouseArea { anchors.fill: parent; onClicked: card.inView = false }
                }
            }
        }
    }

    PanelWindow {
        anchors.bottom: true
        implicitWidth: 260
        implicitHeight: 180
        exclusionMode: ExclusionMode.Ignore // sit on the real screen edge, under the slide
        color: "transparent"
        visible: !ShellState.hideForFullscreen && (root.shown || box.y < 180)
        mask: Region {} // clicks pass through
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-osd"

        Rectangle {
            id: box
            width: 260; height: 56
            y: root.shown ? 14 : 180
            Behavior on y { NumberAnimation { duration: 250 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
            radius: ShellState.theme.panelRadius
            color: root.t.surface
            border.width: 0; border.color: root.t.border
            Text { x: 16; y: 10; color: root.t.text; text: root.kind + "  " + Math.round(root.value * 100) + "%" }
            Rectangle {
                x: 16; y: 36; width: 228; height: 6; radius: 3; color: root.t.cardHover
                Rectangle { width: parent.width * Math.min(1, root.value); height: 6; radius: 3; color: root.t.accent }
            }
        }
    }
}
