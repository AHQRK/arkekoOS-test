import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import qs //needed so default/Dock.qml can see ShellState
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    PanelWindow { //floating ipados glass dock
        id: root
        Component.onCompleted: Hyprland.refreshToplevels() //learns where already open windows are
        readonly property bool atHome: ShellState.homeOpen || !Hyprland.toplevels.values.some(w => w.workspace?.id === Hyprland.focusedWorkspace?.id) //also true when everything is closed or minimized
        anchors.bottom: true
        margins.bottom: 12
        implicitWidth: dockRow.implicitWidth + 28
        implicitHeight: 92
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "arkeko-dock"
        visible: ShellState.cfg.dock.enabled && !ShellState.hideForFullscreen 

        //turns pinned names into real installed apps so icons and launching match
        readonly property var pinned: ShellState.cfg.dock.pinnedApps
            .map(n => (ShellState.allApps.length, DesktopEntries.heuristicLookup(n)
                ?? ShellState.allApps.find(a => a.name.toLowerCase().startsWith(n.split("-")[0]))))
            .filter(e => e)

        // which icon a minimized window belongs to
        function iconOf(win) {
            // some windows only report their name in one of these places
            let appId = win.wayland?.appId || win.lastIpcObject?.class || win.lastIpcObject?.initialClass || ""
            let entry = DesktopEntries.heuristicLookup(appId) || DesktopEntries.heuristicLookup(appId.toLowerCase())
            return entry?.icon || appId.toLowerCase() || "application-x-executable"
        }
        Connections { // keeps window names and places up to date
            target: Hyprland
            function onRawEvent(event) { if (event.name === "openwindow" || event.name.startsWith("movewindow")) Hyprland.refreshToplevels() }
        }
        readonly property var stowed: Hyprland.toplevels.values.filter(w => w.workspace?.name === "special:minimized")
        function windowsFor(icon) { return stowed.filter(w => iconOf(w) === icon) }
        function openApp(icon, app) { // restore the latest minimized one, else launch
            let wins = windowsFor(icon)
            let order = ShellState.minimizedStack
            wins.sort((a, b) => order.indexOf(a.address) - order.indexOf(b.address))
            if (wins.length > 0) ShellState.restoreWindow(wins[wins.length - 1].address)
            else if (app) ShellState.launchApp(app)
        }
        // icons that are minimized but not pinned, each only once
        readonly property var extras: [...new Set(stowed.map(w => iconOf(w)))]
            .filter(icon => !pinned.some(app => app.icon === icon))

        property string peek: ""      // icon being previewed
        property real peekX: 0
        property var pointed: null    // preview under the mouse
        function windowsOf(icon) { return Hyprland.toplevels.values.filter(w => iconOf(w) === icon) }
        function hoverIcon(tile, on) {
            if (!on) { wait.stop(); fade.restart(); return }
            fade.stop()
            wait.icon = tile.icon
            wait.center = tile.mapToItem(null, tile.width / 2, 0).x
            wait.interval = peek === "" ? 700 : 250 // quicker once one is already open
            wait.restart()
        }
        Timer {
            id: wait
            property string icon
            property real center
            onTriggered: {
                if (root.peek === icon) return
                root.peek = "" // close first so the new one gets placed fresh
                root.peekX = center
                Qt.callLater(() => root.peek = root.windowsOf(icon).length > 0 ? icon : "")
            }
        }
        function goTo(win) {
            peek = ""
            if (win.workspace?.name === "special:minimized") ShellState.restoreWindow(win.address)
            else Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + win.address + "' })")
        }
        onPeekChanged: pointed = null
        Timer { id: fade; interval: 350; onTriggered: if (!keep.hovered) root.peek = "" }
        IpcHandler {
            target: "preview"
            function close(): string {
                if (root.peek === "" || !root.pointed) return "no"
                root.pointed.wayland?.close()
                return "closed"
            }
        }

        PopupWindow {
            id: popup
            readonly property var list: root.peek === "" ? [] : root.windowsOf(root.peek)
            anchor.window: root
            anchor.rect.x: root.peekX
            anchor.rect.y: 0
            anchor.rect.width: 1
            anchor.rect.height: 1
            anchor.edges: Edges.Top      // the point above the icon
            anchor.gravity: Edges.Top    // grow upward, centered on it
            implicitWidth: Math.max(1, cards.width + 16)
            implicitHeight: 176
            visible: list.length > 0
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: ShellState.theme.surface
                border.width: 2; border.color: ShellState.theme.glassBorder
                HoverHandler { id: keep; onHoveredChanged: if (!hovered) fade.restart() }
                Row {
                    id: cards
                    x: 8; y: 8; spacing: 8
                    Repeater {
                        model: popup.list
                        Rectangle {
                            required property var modelData
                            id: box
                            width: Math.max(120, shot.implicitWidth + 16); height: 160; radius: 14
                            color: over.hovered ? ShellState.theme.cardHover : ShellState.theme.card
                            HoverHandler { id: over; onHoveredChanged: { if (hovered) root.pointed = parent.modelData; else if (root.pointed === parent.modelData) root.pointed = null } }
                            MouseArea { anchors.fill: parent; onClicked: root.goTo(parent.modelData) }
                            Text { x: 10; y: 8; width: parent.width - 48; elide: Text.ElideRight; textFormat: Text.PlainText; text: parent.modelData.title; color: ShellState.theme.text; font.pixelSize: 12 }
                            ClippingRectangle { // rounded corners
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 12
                                width: shot.implicitWidth
                                height: shot.implicitHeight
                                radius: 12
                                color: "transparent"
                                ScreencopyView {
                                    id: shot
                                constraintSize: Qt.size(260, 116)
                                captureSource: popup.visible ? box.modelData.wayland : null
                                live: true
                                }
                            }
                            Rectangle {
                                anchors { right: parent.right; top: parent.top; margins: 5 }
                                width: 22; height: 22; radius: 11; color: ShellState.theme.warning
                                Text { anchors.centerIn: parent; text: "×"; color: "#ffffff" }
                                MouseArea { anchors.fill: parent; onClicked: parent.parent.modelData.wayland?.close() }
                            }
                        }
                    }
                }
            }
        }

        component Tile: Rectangle {
            property int count: 0
            Rectangle { // how many windows are stacked here
                visible: parent.count > 0
                z: 1
                anchors { right: parent.right; top: parent.top; margins: -4 }
                width: 20; height: 20; radius: 10
                color: ShellState.theme.accent
                Text { anchors.centerIn: parent; text: parent.parent.count; font.pixelSize: 11; font.bold: true; color: ShellState.theme.highlightText }
            }
            property string icon
            signal tapped()
            readonly property bool hovered: area.containsMouse
            onHoveredChanged: root.hoverIcon(this, hovered)
            function togglePin() {
                let names = [...ShellState.cfg.dock.pinnedApps]
                let at = names.findIndex(n => (DesktopEntries.heuristicLookup(n)?.icon ?? n) === icon)
                if (at >= 0) names.splice(at, 1); else names.push(icon)
                Quickshell.execDetached(["python3", "-c", "import json,os,sys;p=os.path.expanduser('~/.config/arkeko/settings.json');d=json.load(open(p)) if os.path.exists(p) else {};d.setdefault('dock',{})['pinnedApps']=json.loads(sys.argv[1]);json.dump(d,open(p,'w'),indent=2)", JSON.stringify(names)])
            }
            width: 68
            height: 68
            radius: 16
            scale: area.pressed ? 0.9 : area.containsMouse ? 1.14 : 1
            Behavior on scale { NumberAnimation { duration: 220 * ShellState.theme.animScale; easing.type: Easing.OutBack } }
            color: area.containsMouse ? ShellState.theme.card : "transparent"
            Text {
                anchors.centerIn: parent
                visible: picture.status !== Image.Ready
                text: parent.icon.split(".").pop().charAt(0).toUpperCase()
                color: ShellState.theme.text
                font.pixelSize: 28; font.bold: true
            }
            Image {
                id: picture
                anchors.centerIn: parent
                width: 58
                height: 58
                sourceSize: Qt.size(116, 116)
                source: Quickshell.iconPath(icon, "application-x-executable")
            }
            MouseArea {
                id: area
                hoverEnabled: true
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => mouse.button === Qt.RightButton ? parent.togglePin() : parent.tapped()
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: ShellState.theme.largeRadius
            Glow { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                width: parent.width * 0.8 }
            color: ShellState.theme.glass
            border.color: ShellState.theme.glassBorder

            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: 14

                Repeater {
                    model: root.pinned
                    delegate: Tile {
                        required property var modelData
                        icon: modelData.icon
                        count: root.windowsFor(modelData.icon).length
                        onTapped: root.openApp(modelData.icon, modelData)
                    }
                }

                Rectangle { //divider between pinned and minimized
                    visible: root.extras.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 48
                    color: ShellState.theme.glassBorder
                }

                Repeater {
                    model: root.extras
                    delegate: Tile {
                        required property string modelData
                        icon: modelData
                        count: root.windowsFor(modelData).length
                        onTapped: root.openApp(modelData, null)
                    }
                }
            }
        }
    }
}
