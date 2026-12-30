import Qt5Compat.GraphicalEffects
import qs
import QtQuick
import qs
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

// top pills + "arkeko control" panel
Scope {
    id: root
    readonly property var t: ShellState.theme
    property bool open: false
    property var now: new Date()
    property real cpu: 0
    property var lastCpu: [0, 0]
    property real light: 0.5
    property bool wifiOn: true
    property bool night: false
    property bool armed: false
    readonly property var bt: Bluetooth.defaultAdapter
    property string page: "main" // main, wifi or bt
    property var nets: []
    property string wanted: "" // network waiting for a password
    property bool locked: false
    property string note: ""

    function scan() { netList.running = true }
    function show(name) {
        page = name
        wanted = ""; note = ""
        if (name === "wifi") scan()
        if (bt) bt.discovering = name === "bt" && bt.enabled
    }
    function connectWifi(name, secured, password) {
        if (joiner.running) return
        wanted = name; locked = secured; note = "Connecting..."
        let cmd = ["nmcli", "dev", "wifi", "connect", name]
        joiner.command = password ? cmd.concat("password", password) : cmd
        joiner.running = true
    }
    property string shot: ""
    function shoot() {
        preview.visible = false
        shot = Quickshell.env("HOME") + "/Pictures/arkeko_" + Date.now() + ".png"
        open = false
        shotDelay.restart()
    }
    onOpenChanged: if (!open) show("main")

    IpcHandler { target: "shot"; function take(): void { root.shoot() } }
    Timer { id: shotDelay; interval: 250; onTriggered: grim.running = true } // lets the menu close first
    Process {
        id: grim
        command: ["sh", "-c", "mkdir -p ~/Pictures && grim \"$0\"", root.shot]
        onExited: code => { if (code === 0) { flashAnim.restart(); preview.visible = true; hideShot.restart() } }
    }
    Process {
        id: netList
        command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "dev", "wifi", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let seen = {}
                root.nets = text.trim().split("\n").map(line => {
                    let f = line.split(":")
                    return { used: f[0] === "*", signal: f[1], secured: !!f[2], name: f.slice(3).join(":").replace(/\\/g, "") }
                }).filter(n => n.name && !seen[n.name] && (seen[n.name] = true)).slice(0, 7)
            }
        }
    }
    Process {
        id: joiner
        onExited: code => {
            root.note = code === 0 ? "Connected" : root.locked ? "Type the password, then press Enter" : "Could not connect"
            if (code === 0) root.wanted = ""
            root.scan()
        }
    }
    Timer { id: hideShot; interval: 5000; onTriggered: preview.visible = false }
    PanelWindow { // screenshot preview, click to open
        id: preview
        visible: false
        anchors { bottom: true; right: true }
        margins { bottom: 16; right: 16 }
        implicitWidth: 260
        implicitHeight: 170
        color: "transparent"
        WlrLayershell.namespace: "arkeko-shot"
        Pill {
            width: parent.width; height: parent.height
            y: preview.visible ? 0 : height
            Behavior on y { NumberAnimation { duration: 320 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
            Image {
                anchors.fill: parent; anchors.margins: 10
                source: preview.visible ? "file://" + root.shot : ""
                sourceSize.width: 480; fillMode: Image.PreserveAspectFit
            }
            MouseArea { anchors.fill: parent; onClicked: { Quickshell.execDetached(["xdg-open", root.shot]); preview.visible = false } }
        }
    }
    PanelWindow { // screenshot flash, clicks pass through it
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        visible: flashAnim.running
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        Rectangle {
            id: flash
            anchors.fill: parent
            color: ShellState.theme.flash
            NumberAnimation { id: flashAnim; target: flash; property: "opacity"; from: 0.85; to: 0; duration: 350 * ShellState.theme.animScale; easing.type: Easing.OutQuad }
        }
    }
    readonly property bool charging: UPower.displayDevice?.state === UPowerDeviceState.Charging
    readonly property bool low: (UPower.displayDevice?.isLaptopBattery ?? false) && !charging && battery <= 0.2
    readonly property int batteryIcon: charging ? 0xF0084 : low ? 0xF0083 : battery >= 0.95 ? 0xF0079 : 0xF0079 + Math.max(1, Math.floor(battery * 10))
    onLowChanged: if (low) Quickshell.execDetached(["notify-send", "-a", "Arkeko", "-u", "critical", "-i", "battery-caution", "Low battery", "Plug in soon"])
    function g(code) { return String.fromCodePoint(code) }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var player: Mpris.players.values[0] ?? null
    readonly property real battery: UPower.displayDevice?.percentage ?? 0

    function readCpu() {
        let n = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
        let total = n.reduce((a, b) => a + b, 0)
        let idle = n[3] + n[4]
        if (total > lastCpu[0]) cpu = 1 - (idle - lastCpu[1]) / (total - lastCpu[0])
        lastCpu = [total, idle]
    }

    PwObjectTracker { objects: [root.sink] }
    FileView { id: stat; path: "/proc/stat"; onLoaded: root.readCpu() }
    Process {
        id: lightRead
        running: true
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: root.light = parseInt(text.split(",")[3]) / 100 || 0.5 }
    }
    Process {
        id: wifiRead
        running: true
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiOn = text.trim() === "enabled" }
    }
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { root.now = new Date(); stat.reload() }
    }

    component Pill: Rectangle {
        height: ShellState.theme.pillHeight
        radius: ShellState.theme.panelRadius
        color: root.t.surface
        border.width: 0; border.color: root.t.border
        Glow { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: parent.width * 0.7 }
    }
    component Card: Rectangle {
        width: 308
        radius: ShellState.theme.panelRadius
        color: root.t.card
        border.width: 0; border.color: root.t.border
    }
    component Label: Text {
        color: root.t.text
        font.pixelSize: 14
    }
    component Icon: Label {
        property int code
        text: root.g(code)
        font.family: "Symbols Nerd Font"
        font.pixelSize: 18
    }
    component Button: Rectangle {
        property alias text: label.text
        property bool active: false
        signal tapped()
        width: 34
        height: 34
        radius: 10
        color: active ? ShellState.theme.highlight : area.containsMouse ? root.t.cardHover : "transparent"
        scale: area.pressed ? 0.88 : area.containsMouse ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: 180 * ShellState.theme.animScale; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: 160 * ShellState.theme.animScale } }
        Label { id: label; anchors.centerIn: parent; font.family: "Symbols Nerd Font"; font.pixelSize: 18; color: parent.active ? ShellState.theme.highlightText : root.t.text }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.tapped() }
    }
    component Bar: Rectangle {
        id: bar
        property real value: 0
        signal moved(real v)
        width: 244
        height: 6
        radius: 3
        color: root.t.cardHover
        Rectangle { width: parent.width * Math.max(0, Math.min(1, bar.value)); height: 6; radius: 3; color: root.t.accent }
        Glow { x: parent.width * Math.max(0, Math.min(1, bar.value)) - 14; y: 2; width: 28 }
        Rectangle {
            x: parent.width * Math.max(0, Math.min(1, bar.value)) - 8; y: -5
            width: 16; height: 16; radius: 8
            color: ShellState.theme.glow; border.width: 0; border.color: root.t.accent
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            function send(x) { bar.moved(Math.max(0, Math.min(1, (x - 8) / bar.width))) }
            onPressed: mouse => send(mouse.x)
            onPositionChanged: mouse => send(mouse.x)
        }
    }
    component Entry: Rectangle { // one row in the wifi and bluetooth lists
        property alias text: name.text
        property alias info: state.text
        signal tapped()
        width: 308; height: 40; radius: 10
        color: hover.containsMouse ? root.t.cardHover : root.t.card
        Label { id: name; x: 12; width: 190; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
        Label { id: state; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            color: root.t.accent }
        MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; onClicked: parent.tapped() }
    }
    component Head: Item { // back, title, rescan, power
        property string title
        property bool on: false
        signal rescan()
        signal power()
        width: 308; height: 34
        Button { text: "‹"; onTapped: root.show("main") }
        Label { x: 44; text: parent.title; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
        Row {
            anchors.right: parent.right
            Button { text: root.g(0xF0709); onTapped: parent.parent.rescan() }
            Button { text: root.g(0xF0425); active: parent.parent.on; onTapped: parent.parent.power() }
        }
    }
    component Ring: Item {
        id: ring
        property real value: 0
        property int code
        width: 52; height: 52
        Behavior on value { NumberAnimation { duration: 600 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
        onValueChanged: canvas.requestPaint()
        Canvas {
            id: canvas
            anchors.fill: parent
            onPaint: {
                let c = getContext("2d")
                c.reset()
                c.lineWidth = 4
                c.lineCap = "round"
                c.strokeStyle = ShellState.theme.track
                c.beginPath(); c.arc(26, 26, 23, 0, 2 * Math.PI); c.stroke()
                c.strokeStyle = root.t.accent
                c.beginPath(); c.arc(26, 26, 23, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * ring.value); c.stroke()
            }
        }
        Icon { anchors.centerIn: parent; code: ring.code }
    }

    HyprlandFocusGrab { // closes the menu when you click anywhere else
        active: root.open
        windows: [topBar, menuWindow]
        onCleared: root.open = false
    }

    PanelWindow {
        id: topBar
        anchors { top: true; left: true; right: true }
        implicitHeight: 56
        color: "transparent"
        visible: !ShellState.hideForFullscreen
        WlrLayershell.namespace: "arkeko-top"

        Pill {
            x: 12; y: 12
            width: spaces.width + 24
            Row {
                id: spaces
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        readonly property bool on: Hyprland.focusedWorkspace?.id === index + 1
                        width: 30; height: 30; radius: 9
                        color: on ? root.t.cardHover : "transparent"
                        Glow { visible: parent.on; anchors.bottom: parent.bottom; width: parent.width }
                        Label { anchors.centerIn: parent; text: parent.index + 1; color: parent.on ? root.t.accent : root.t.text }
                        MouseArea { anchors.fill: parent; onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = '" + (parent.index + 1) + "' })") }
                    }
                }
                Label { text: "  |  A"; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Pill {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            width: clock.width + 36
            Label { id: clock; anchors.centerIn: parent; text: Qt.formatDateTime(root.now, "ddd MMM d  •  h:mm AP") }
        }

        Pill {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 12
            width: status.width + 28
            Row {
                id: status
                anchors.centerIn: parent
                spacing: 14
                Icon { code: 0xF05A9; opacity: root.wifiOn ? 1 : 0.35 }
                Icon { code: 0xF00AF; opacity: root.bt?.enabled ? 1 : 0.35 }
                Row {
                    spacing: 4
                    Icon { code: root.batteryIcon; color: root.low ? root.t.warning : root.t.text }
                    Label { text: Math.round(root.battery * 100) + "%" }
                }
                Icon { code: 0xF057E }
                Icon { code: 0xF0425 }
            }
            MouseArea { anchors.fill: parent; onClicked: { root.open = !root.open; root.armed = false; lightRead.running = true; wifiRead.running = true } }
        }
    }

    PanelWindow {
        id: menuWindow
        anchors { top: true; right: true }
        margins { top: 8; right: 12 }
        implicitWidth: 340
        implicitHeight: (root.page === "wifi" ? wifiPage.height : root.page === "bt" ? btPage.height : column.height) + 32
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        exclusiveZone: 0
        color: "transparent"
        visible: (root.open || menuBody.opacity > 0) && !ShellState.hideForFullscreen
        WlrLayershell.namespace: "arkeko-control"
        WlrLayershell.layer: WlrLayer.Overlay

        Pill {
            id: menuBody
            anchors.fill: parent
            radius: ShellState.theme.largeRadius
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 * ShellState.theme.animScale } }
            transform: Translate {
                x: root.open ? 0 : 40
                Behavior on x { NumberAnimation { duration: 280 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
            }
            Column {
                id: column
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220 * ShellState.theme.animScale } }
                visible: root.page === "main"
                x: 16; y: 16
                width: 308
                spacing: 12

                Item {
                    width: 308; height: 34
                    Row { // logo badge + title
                        spacing: 10
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            width: 30; height: 30; radius: 9; color: root.t.accent
                            Label { anchors.centerIn: parent; text: "A"; font.bold: true; font.pixelSize: 17; color: root.t.highlightText }
                        }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: "ARKEKO"; font.pixelSize: 13; font.bold: true; font.letterSpacing: 4 }
                    }
                    Row {
                        anchors.right: parent.right
                        Button { text: root.g(0xF0709); onTapped: Quickshell.reload(true) }
                        Button { // tap twice to shut down
                            text: root.g(0xF0425)
                            active: root.armed
                            onTapped: { if (root.armed) Quickshell.execDetached(["systemctl", "poweroff"]); else root.armed = true }
                        }
                    }
                }

                Card {
                    height: 84
                    Column { // small greeting, big name
                        x: 16; spacing: 2
                        anchors.verticalCenter: parent.verticalCenter
                        Label {
                            opacity: 0.7; font.pixelSize: 13
                            text: root.now.getHours() < 12 ? "Good morning" : root.now.getHours() < 18 ? "Good afternoon" : "Good evening"
                        }
                        Label {
                            width: 160; elide: Text.ElideRight
                            text: Quickshell.env("USER"); color: root.t.accent; font.pixelSize: 28; font.bold: true
                        }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        spacing: 12
                        Ring { value: root.battery; code: root.batteryIcon }
                        Ring { value: root.cpu; code: 0xF061A }
                    }
                }

                Card {
                    height: 108
                    ClippingRectangle {
                        x: 16; y: 16; width: 76; height: 76; radius: 8
                        color: root.t.cardHover
                        Image { anchors.fill: parent; source: root.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop }
                    }
                    Column {
                        x: 108; y: 14; spacing: 6
                        Label { width: 184; elide: Text.ElideRight; text: root.player?.trackTitle || "Nothing playing" }
                        Row {
                            spacing: 4
                            Button { text: root.g(0xF04AE); onTapped: root.player?.previous() }
                            Button { text: root.g(root.player?.isPlaying ? 0xF03E4 : 0xF040A); onTapped: root.player?.togglePlaying() }
                            Button { text: root.g(0xF04AD); onTapped: root.player?.next() }
                        }
                        Bar {
                            width: 184
                            value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                            onMoved: v => { if (root.player?.canSeek) root.player.position = v * root.player.length }
                        }
                    }
                    Timer { interval: 1000; repeat: true; running: root.open && (root.player?.isPlaying ?? false); onTriggered: root.player.positionChanged() }
                }

                Card {
                    height: 140
                    Row {
                        x: 16; y: 14; spacing: 12
                        Button {
                            width: 60; text: root.g(0xF05A9); active: root.wifiOn
                            onTapped: root.show("wifi")
                        }
                        Button {
                            width: 60; text: root.g(0xF00AF); active: root.bt?.enabled ?? false
                            onTapped: root.show("bt")
                        }
                        Button {
                            width: 60; text: root.g(0xF0594); active: root.night
                            onTapped: { root.night = !root.night; Quickshell.execDetached(["sh", "-c", root.night ? "hyprsunset -t 4000" : "pkill -x hyprsunset"]) }
                        }
                        Button { width: 60; text: root.g(0xF0100); onTapped: root.shoot() }
                    }
                    Icon { x: 16; y: 62; code: 0xF057E }
                    Bar { x: 48; y: 70; value: root.sink?.audio?.volume ?? 0; onMoved: v => { if (root.sink?.audio) root.sink.audio.volume = v } }
                    Icon { x: 16; y: 98; code: 0xF00E0 }
                    Bar {
                        x: 48; y: 106
                        value: root.light
                        onMoved: v => { root.light = Math.max(0.05, v); Quickshell.execDetached(["brightnessctl", "set", Math.round(root.light * 100) + "%"]) }
                    }
                }
            }

            Column {
                id: wifiPage
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220 * ShellState.theme.animScale } }
                visible: root.page === "wifi"
                x: 16; y: 16; width: 308; spacing: 8
                Head {
                    title: "Wi-Fi"; on: root.wifiOn
                    onRescan: root.scan()
                    onPower: { root.wifiOn = !root.wifiOn; Quickshell.execDetached(["nmcli", "radio", "wifi", root.wifiOn ? "on" : "off"]) }
                }
                Repeater {
                    model: root.wifiOn ? root.nets : []
                    Entry {
                        required property var modelData
                        text: modelData.name
                        info: modelData.used ? "Connected" : modelData.signal + "%"
                        onTapped: root.connectWifi(modelData.name, modelData.secured, "")
                    }
                }
                Rectangle {
                    visible: root.wanted !== "" && root.locked
                    width: 308; height: 36; radius: 10; color: root.t.card; border.width: 0; border.color: root.t.border
                    TextInput {
                        anchors.fill: parent; anchors.margins: 9
                        color: root.t.text; echoMode: TextInput.Password; clip: true
                        onVisibleChanged: { text = ""; if (visible) forceActiveFocus() }
                        onAccepted: root.connectWifi(root.wanted, true, text)
                    }
                }
                Label { text: root.note; visible: text !== "" }
            }

            Column {
                id: btPage
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220 * ShellState.theme.animScale } }
                visible: root.page === "bt"
                x: 16; y: 16; width: 308; spacing: 8
                Head {
                    title: "Bluetooth"; on: root.bt?.enabled ?? false
                    onRescan: { if (root.bt?.enabled) root.bt.discovering = true }
                    onPower: { if (root.bt) root.bt.enabled = !root.bt.enabled }
                }
                Repeater {
                    model: root.bt?.enabled ? Bluetooth.devices.values.slice().sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)).slice(0, 7) : []
                    Entry {
                        required property var modelData
                        text: modelData.name || modelData.address
                        info: modelData.connected ? "Connected" : modelData.pairing ? "Pairing..." : modelData.paired ? "Saved" : "Pair"
                        onTapped: {
                            if (modelData.connected) modelData.disconnect()
                            else if (modelData.paired) modelData.connect()
                            else { modelData.trusted = true; modelData.pair() }
                        }
                    }
                }
            }
        }
    }
}
