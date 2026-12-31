import qs
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import qs

// home screen widgets: clock + weather, calendar, player, system, toggles, search
Scope {
    PanelWindow {
        id: root
        readonly property var t: ShellState.theme
        readonly property bool atHome: ShellState.homeOpen || !Hyprland.toplevels.values.some(w => w.workspace?.id === Hyprland.focusedWorkspace?.id)
        readonly property var player: Mpris.players.values.find(p => p.identity.toLowerCase().includes("spotify")) ?? Mpris.players.values[0] ?? null
        readonly property var sink: Pipewire.defaultAudioSink
        readonly property var bt: Bluetooth.defaultAdapter
        property date now: new Date()
        property int month: 0 // months away from the current one
        property string weather: "Weather unavailable"
        property real cpu: 0
        property var lastCpu: [0, 0]
        property var mem: ({ ramUsed: 0, ramTotal: 1, swapUsed: 0, swapTotal: 0 })
        property bool wifiOn: true

        function g(code) { return String.fromCodePoint(code) }
        function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
        function readCpu() {
            let n = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
            let total = n.reduce((a, b) => a + b, 0)
            let idle = n[3] + n[4]
            if (total > lastCpu[0]) cpu = 1 - (idle - lastCpu[1]) / (total - lastCpu[0])
            lastCpu = [total, idle]
        }
        function readMem() {
            let get = key => Number((meminfo.text().match(new RegExp(key + ":\\s+(\\d+)")) || [0, 0])[1]) / 1048576
            mem = { ramTotal: get("MemTotal"), ramUsed: get("MemTotal") - get("MemAvailable"),
                    swapTotal: get("SwapTotal"), swapUsed: get("SwapTotal") - get("SwapFree") }
        }

        Component.onCompleted: Hyprland.refreshToplevels()
        visible: atHome && ShellState.cfg.home.enabled
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        property var todos: []
        function saveTodos(list) { todos = list; todoFile.setText(list.join("\n")) }
        FileView { id: todoFile; path: Quickshell.env("HOME") + "/.config/arkeko/todo.txt"; onLoaded: root.todos = text().split("\n").filter(t => t) }
        WlrLayershell.namespace: "arkeko-home"

        PwObjectTracker { objects: [root.sink] }
        FileView { id: stat; path: "/proc/stat"; onLoaded: root.readCpu() }
        FileView { id: meminfo; path: "/proc/meminfo"; onLoaded: root.readMem() }
        Process {
            id: otdCheck
            command: ["systemctl", "--user", "is-active", "--quiet", "opentabletdriver"]
            onExited: code => ShellState.otdRunning = code === 0
        }
        Process {
            id: wifiCheck
            command: ["nmcli", "radio", "wifi"]
            stdout: StdioCollector { onStreamFinished: root.wifiOn = text.trim() === "enabled" }
        }
        Process {
            id: weatherGet
            command: ["curl", "-sf", "--max-time", "10", "https://wttr.in/" + encodeURIComponent(root.t.weatherCity ?? "Birmingham,Alabama") + "?u&format=%t  •  %C"]
            stdout: StdioCollector { onStreamFinished: if (text.trim()) root.weather = text.trim().replace("+", "") }
        }
        Timer {
            interval: 2000; running: root.visible; repeat: true; triggeredOnStart: true
            onTriggered: {
                root.now = new Date()
                stat.reload(); meminfo.reload()
                otdCheck.running = true; wifiCheck.running = true
                root.player?.positionChanged()
            }
        }
        Timer { id: smooth; interval: 100; repeat: true; running: root.visible && (root.player?.isPlaying ?? false); onTriggered: root.player.positionChanged() }
        Timer { interval: 900000; running: true; repeat: true; triggeredOnStart: true; onTriggered: weatherGet.running = true }

        component Card: Rectangle {
            id: card
            property string key
            property real homeX
            property real homeY
            readonly property bool editing: ShellState.theme.editHome === true
            readonly property bool shown: ShellState.theme["show_" + key] !== false
            function place() {
                let saved = ShellState.theme.layout?.[key]
                x = saved ? saved[0] : homeX
                y = saved ? saved[1] : homeY
            }
            Component.onCompleted: place()
            Connections { target: ShellState; function onThemeChanged() { if (!drag.pressed) card.place() } }
            opacity: shown ? 1 : editing ? 0.35 : 0
            enabled: shown || editing
            MouseArea { // on top of everything while editing
                id: drag
                z: 10
                anchors.fill: parent
                visible: card.editing
                drag.target: card
                cursorShape: Qt.SizeAllCursor
                onReleased: {
                    let layout = Object.assign({}, ShellState.theme.layout ?? {})
                    layout[card.key] = [Math.round(card.x), Math.round(card.y)]
                    Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/.config/arkeko/skins/cozy-warmth/set.py", "layout", JSON.stringify(layout)])
                }
            }
            radius: ShellState.theme.largeRadius
            color: ShellState.theme.glass
            border.width: 0
            Glow { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                width: parent.width * 0.7 }
        }
        component Label: Text {
            color: ShellState.theme.text
            font.pixelSize: 13
        }
        component Button: Rectangle {
            property alias text: icon.text
            property bool active: false
            signal tapped()
            width: 44; height: 44; radius: 12
            color: active ? ShellState.theme.highlight : ShellState.theme.card
            scale: area.pressed ? 0.9 : area.containsMouse ? 1.06 : 1
            Behavior on scale { NumberAnimation { duration: 160 * ShellState.theme.animScale; easing.type: Easing.OutBack } }
            Text { id: icon; anchors.centerIn: parent; font.family: "Symbols Nerd Font"; font.pixelSize: 20; color: parent.active ? ShellState.theme.highlightText : ShellState.theme.text }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.tapped() }
        }
        component Meter: Rectangle {
            property string name
            property string info
            property real value: 0
            width: 64; height: 58; radius: 10
            color: ShellState.theme.card
            Label { x: 8; y: 6; text: parent.name }
            Label { x: 8; y: 24; text: parent.info; font.pixelSize: 10; opacity: 0.75 }
            Rectangle {
                x: 8; y: 44; width: 48; height: 5; radius: 3; color: ShellState.theme.cardHover
                Rectangle { width: parent.width * Math.max(0, Math.min(1, parent.parent.value)); height: 5; radius: 3; color: ShellState.theme.accent }
            }
        }

        Item { // drawn for a 1344 wide screen, then scaled to fit yours
            scale: root.width / 1344
            transformOrigin: Item.TopLeft

            Card { // clock and weather
                visible: ShellState.cfg.home.showClock
                key: "clock"; homeX: 95; homeY: 82; width: 236; height: 206
                Label { x: 17; y: 20; text: Qt.formatDateTime(root.now, "h:mm AP").split(" ")[0]; font.pixelSize: 58; font.bold: true }
                Label { x: 160; y: 58; text: Qt.formatDateTime(root.now, "AP"); font.pixelSize: 18 }
                Label { x: 17; y: 90; text: Qt.formatDateTime(root.now, "dddd, MMMM d"); font.pixelSize: 15 }
                Rectangle { x: 17; y: 128; width: 202; height: 1; color: root.t.border }
                Label { x: 17; y: 146; width: 202; elide: Text.ElideRight; text: root.weather; font.pixelSize: 15 }
                Label { x: 17; y: 170; text: (root.t.weatherCity ?? "Birmingham,Alabama").split(",")[0]; opacity: 0.7 }
            }

            Card { // calendar
                id: calendar
                key: "calendar"; homeX: 345; homeY: 82; width: 236; height: 206
                readonly property date first: new Date(root.now.getFullYear(), root.now.getMonth() + root.month, 1)
                Label { x: 15; y: 17; text: Qt.formatDate(calendar.first, "MMMM yyyy"); font.pixelSize: 15 }
                Label { x: 180; y: 12; text: "‹"; font.pixelSize: 22; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.month-- } }
                Label { x: 208; y: 12; text: "›"; font.pixelSize: 22; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.month++ } }
                Grid {
                    x: 10; y: 46; columns: 7
                    Repeater {
                        model: 49
                        Rectangle {
                            required property int index
                            readonly property int day: index - 6 - calendar.first.getDay()
                            readonly property int last: new Date(calendar.first.getFullYear(), calendar.first.getMonth() + 1, 0).getDate()
                            readonly property bool today: root.month === 0 && day === root.now.getDate()
                            width: 31; height: 22; radius: 11
                            color: today ? root.t.highlight : "transparent"
                            Label {
                                anchors.centerIn: parent
                                text: parent.index < 7 ? "SMTWTFS"[parent.index] : parent.day >= 1 && parent.day <= parent.last ? parent.day : ""
                                color: parent.today ? root.t.highlightText : root.t.text
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }

            Card { // now playing
                visible: ShellState.cfg.home.showSpotify
                key: "player"; homeX: 95; homeY: 303; width: 236; height: 234
                Label { x: 16; y: 16; text: "Now Playing" }
                ClippingRectangle {
                    x: 16; y: 44; width: 68; height: 68; radius: 8; color: root.t.card
                    Image { anchors.fill: parent; source: root.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop }
                }
                Label { x: 97; y: 48; width: 126; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; font.pixelSize: 15; text: root.player?.trackTitle || "Nothing playing" }
                Label { x: 97; y: 92; width: 126; elide: Text.ElideRight; opacity: 0.7; text: root.player?.trackArtist ?? "" }
                Item { // wiggly progress bar: waves while it plays
                    id: seek
                    x: 16; y: 124; width: 204; height: 20
                    readonly property real done: root.player?.length > 0 ? Math.min(1, root.player.position / root.player.length) : 0
                    property real phase: 0
                    onDoneChanged: wave.requestPaint()
                    onPhaseChanged: wave.requestPaint()
                    NumberAnimation on phase {
                        from: 0; to: 2 * Math.PI; duration: 1200; loops: Animation.Infinite
                        running: root.visible && (root.player?.isPlaying ?? false)
                    }
                    Canvas {
                        id: wave
                        anchors.fill: parent
                        onPaint: {
                            let c = getContext("2d")
                            let end = seek.done * width
                            c.reset()
                            c.lineWidth = 4
                            c.lineCap = "round"
                            c.strokeStyle = root.t.cardHover // not played yet: flat
                            c.beginPath(); c.moveTo(end, 10); c.lineTo(width - 2, 10); c.stroke()
                            c.strokeStyle = root.t.accent // played: wiggle
                            c.beginPath(); c.moveTo(2, 10 + 3 * Math.sin(-seek.phase))
                            for (let x = 3; x <= end; x += 2) c.lineTo(x, 10 + 3 * Math.sin(x / 5 - seek.phase))
                            c.stroke()
                        }
                    }
                    Rectangle { x: seek.done * parent.width - 7; y: 3; width: 14; height: 14; radius: 7; color: root.t.highlight }
                    MouseArea { anchors.fill: parent; onClicked: mouse => { if (root.player?.canSeek) root.player.position = mouse.x / width * root.player.length } }
                }
                Label { anchors { right: parent.right; rightMargin: 16 } y: 143; font.pixelSize: 10; text: root.clock(root.player?.position ?? 0) + " / " + root.clock(root.player?.length ?? 0) }
                Row {
                    x: 16; y: 172; spacing: 14
                    Button { text: root.g(0xF04AE); onTapped: root.player?.previous() }
                    Button { width: 86; active: true; text: root.g(root.player?.isPlaying ? 0xF03E4 : 0xF040A); onTapped: root.player?.togglePlaying() }
                    Button { text: root.g(0xF04AD); onTapped: root.player?.next() }
                }
            }

            Card { // system and tablet driver
                key: "system"; homeX: 345; homeY: 303; width: 236; height: 154
                Row {
                    x: 14; y: 16; spacing: 8
                    Meter { name: "CPU"; info: Math.round(root.cpu * 100) + "%"; value: root.cpu }
                    Meter { name: "RAM"; info: root.mem.ramUsed.toFixed(1) + "G / " + Math.round(root.mem.ramTotal) + "G"; value: root.mem.ramUsed / root.mem.ramTotal }
                    Meter { name: "SWAP"; info: root.mem.swapTotal > 0 ? Math.round(root.mem.swapUsed / root.mem.swapTotal * 100) + "%" : "none"; value: root.mem.swapTotal > 0 ? root.mem.swapUsed / root.mem.swapTotal : 0 }
                }
                Rectangle {
                    visible: ShellState.cfg.home.showTabletWidget
                    x: 14; y: 84; width: 208; height: 54; radius: 27
                    color: ShellState.otdRunning ? root.t.highlight : root.t.card
                    Label { x: 16; anchors.verticalCenter: parent.verticalCenter; font.family: "Symbols Nerd Font"; font.pixelSize: 20; text: root.g(0xF03EB); color: ShellState.otdRunning ? root.t.highlightText : root.t.text }
                    Label { x: 46; y: 10; text: "Tablet Driver • " + (ShellState.otdRunning ? "Connected" : "Off"); font.pixelSize: 11; color: ShellState.otdRunning ? root.t.highlightText : root.t.text }
                    Label { x: 46; y: 30; font.pixelSize: 10; visible: UPower.displayDevice?.isLaptopBattery ?? false; text: "Battery " + Math.round((UPower.displayDevice?.percentage ?? 0) * 100) + "%"; color: ShellState.otdRunning ? root.t.highlightText : root.t.text }
                    MouseArea { anchors.fill: parent; onClicked: ShellState.toggleOtd() }
                }
            }

            Card { // quick toggles
                key: "toggles"; homeX: 345; homeY: 471; width: 236; height: 66
                Row {
                    x: 12; y: 11; spacing: 12
                    Button { text: root.g(0xF05A9); active: root.wifiOn; onTapped: { root.wifiOn = !root.wifiOn; Quickshell.execDetached(["nmcli", "radio", "wifi", root.wifiOn ? "on" : "off"]) } }
                    Button { text: root.g(0xF00AF); active: root.bt?.enabled ?? false; onTapped: { if (root.bt) root.bt.enabled = !root.bt.enabled } }
                    Button { text: root.g(root.sink?.audio?.muted ? 0xF0581 : 0xF057E); active: !(root.sink?.audio?.muted ?? true); onTapped: { if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted } }
                    Button { text: root.g(0xF033E); onTapped: Quickshell.execDetached(["sh", "-c", "pidof hyprlock || hyprlock"]) }
                }
            }

            Card { // to-do list
                key: "todo"; homeX: 595; homeY: 82; width: 236; height: 206
                Label { x: 16; y: 14; text: "To do"; font.pixelSize: 15 }
                Column {
                    x: 16; y: 44; spacing: 6
                    Repeater {
                        model: root.todos.slice(0, 5)
                        Label {
                            required property string modelData
                            required property int index
                            width: 204; elide: Text.ElideRight
                            text: "○  " + modelData
                            MouseArea { anchors.fill: parent; onClicked: root.saveTodos(root.todos.filter((t, i) => i !== parent.index)) }
                        }
                    }
                }
                Rectangle {
                    x: 12; y: 164; width: 212; height: 30; radius: 10; color: ShellState.theme.card
                    TextInput {
                        id: entry
                        anchors { fill: parent; margins: 7 }
                        color: ShellState.theme.text; clip: true
                        onAccepted: { if (text.trim()) root.saveTodos(root.todos.concat(text.trim())); text = "" }
                        Text { visible: entry.text === ""; text: "Add, then Enter. Click to finish."; color: ShellState.theme.textMuted; font.pixelSize: 11 }
                    }
                }
            }
            Card { // search button, opens the launcher
                key: "search"; homeX: 95; homeY: 551; width: 50; height: 50; radius: 25
                Label { anchors.centerIn: parent; font.family: "Symbols Nerd Font"; font.pixelSize: 22; text: root.g(0xF0349) }
                MouseArea { anchors.fill: parent; onClicked: ShellState.launcher() }
            }
        }
    }
}
