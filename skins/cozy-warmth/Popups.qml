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

    property var history: [] // newest first, kept until you clear it
    property bool sideOpen: false
    property bool quiet: false // do not disturb: saved, not shown
    IpcHandler { target: "sidebar"; function toggle(): void { root.sideOpen = !root.sideOpen } }

    component Chip: Rectangle {
        property alias text: label.text
        signal tapped()
        width: 104; height: 38; radius: 12
        color: press.containsMouse ? ShellState.theme.cardHover : ShellState.theme.card
        Text { id: label; anchors.centerIn: parent; color: ShellState.theme.text; font.pixelSize: 13 }
        MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; onClicked: parent.tapped() }
    }

    PanelWindow {
        visible: root.sideOpen
        anchors { top: true; bottom: true; right: true }
        margins { top: 8; bottom: 8; right: 8 }
        implicitWidth: 360
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-sidebar"
        Rectangle {
            anchors.fill: parent
            radius: ShellState.theme.largeRadius
            color: ShellState.theme.surface
            border.width: 2; border.color: ShellState.theme.glassBorder
            Column {
                id: controls
                x: 16; y: 16; spacing: 10
                Row {
                    spacing: 8
                    Chip { text: "Wi-Fi"; onTapped: Quickshell.execDetached(["sh", "-c", "[ $(nmcli radio wifi) = enabled ] && nmcli radio wifi off || nmcli radio wifi on"]) }
                    Chip { text: "Bluetooth"; onTapped: Quickshell.execDetached(["sh", "-c", "bluetoothctl show | grep -q 'Powered: yes' && bluetoothctl power off || bluetoothctl power on"]) }
                    Chip { text: "Mute"; onTapped: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]) }
                }
                Row {
                    spacing: 8
                    Chip { text: "Wallpaper"; onTapped: { root.sideOpen = false; Quickshell.execDetached(["qs", "-p", "/arkeko-shell/Shell.qml", "ipc", "call", "wallpapers", "toggle"]) } }
                    Chip { text: "Clear all"; onTapped: root.history = [] }
                    Chip { text: root.quiet ? "Quiet: on" : "Quiet: off"; onTapped: root.quiet = !root.quiet }
                }
                Row {
                    spacing: 8
                    Chip { text: "Power"; onTapped: { root.sideOpen = false; Quickshell.execDetached(["qs", "-p", "/arkeko-shell/Shell.qml", "ipc", "call", "power", "toggle"]) } }
                    Chip { text: "Area shot"; onTapped: { root.sideOpen = false; Quickshell.execDetached(["sh", "-c", "sleep 0.4; grim -g \"$(slurp)\" - | wl-copy"]) } }
                    Chip { text: "Close"; onTapped: root.sideOpen = false }
                }
                Text { text: root.history.length ? "Notifications" : "No notifications"; color: ShellState.theme.text; font.bold: true }
            }
            ListView {
                anchors { fill: parent; margins: 16; topMargin: controls.height + 28 }
                clip: true
                spacing: 8
                model: root.history
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: entry.height + 20
                    radius: 12
                    color: ShellState.theme.card
                    Column {
                        id: entry
                        x: 12; y: 10; width: parent.width - 24; spacing: 2
                        Text { text: modelData.app + "  •  " + modelData.time; color: ShellState.theme.accent; font.pixelSize: 11 }
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.summary; color: ShellState.theme.text; font.bold: true }
                        Text { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.body; visible: text !== ""; color: ShellState.theme.textMuted }
                    }
                }
            }
        }
    }

    NotificationServer {
        id: server
        bodySupported: true
        imageSupported: true
        onNotification: n => {
            root.history = [{ app: n.appName || "System", summary: n.summary, body: n.body, time: Qt.formatTime(new Date(), "h:mm AP") }].concat(root.history).slice(0, 30)
            if (!ShellState.hideForFullscreen && !root.quiet) n.tracked = true
        }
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
