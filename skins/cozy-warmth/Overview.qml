import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs
import QtQuick
import Quickshell
import Quickshell.Wayland //needed for PanelWindow and ScreencopyView
import Quickshell.Hyprland //needed for Hyprland.toplevels
import qs

PanelWindow { //full screen app switcher with live window cards
    id: root

    visible: ShellState.overviewOpen && ShellState.cfg.overview.enabled
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "arkeko-overview"

    onVisibleChanged: {
        if (!root.visible) return
        Hyprland.refreshToplevels() //makes sure every window has a capture handle
        search.text = ""
        search.forceActiveFocus()
    }

    Rectangle {
        opacity: root.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 * ShellState.theme.animScale; easing.type: Easing.OutCubic } }
        id: background
        anchors.fill: parent
        color: ShellState.theme.surfaceDim
        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea { //clicking empty space closes
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Text {
            anchors.centerIn: parent
            visible: cards.count === 0
            text: "No open windows"
            color: ShellState.theme.textMuted
            font.pixelSize: 16
        }

        Column { // search, calculator and command runner
            z: 10
            anchors { top: parent.top; topMargin: 24; horizontalCenter: parent.horizontalCenter }
            width: 520
            spacing: 6

            readonly property string q: search.text.trim()
            readonly property var results: {
                if (q === "") return []
                if (q.startsWith(">")) return [{ label: "Run:  " + q.slice(1).trim(), run: () => Quickshell.execDetached(["sh", "-c", q.slice(1)]) }]
                if (/^[0-9+\-*/(). %]+$/.test(q) && /[0-9]/.test(q)) {
                    let value
                    try { value = Function("return (" + q + ")")() } catch (e) { return [] }
                    return [{ label: "=  " + value + "   (Enter copies)", run: () => Quickshell.execDetached(["wl-copy", String(value)]) }]
                }
                return ShellState.allApps.filter(a => a.name.toLowerCase().includes(q.toLowerCase())).slice(0, 6)
                    .map(a => ({ label: a.name, run: () => ShellState.launchApp(a) }))
            }
            function choose(item) { if (item) { item.run(); ShellState.closeAll() } }

            Rectangle {
                width: parent.width; height: 48; radius: 24
                color: ShellState.theme.glass
                border.width: 2; border.color: ShellState.theme.glassBorder
                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: ShellState.theme.text
                    font.pixelSize: 16
                    clip: true
                    onAccepted: parent.parent.choose(parent.parent.results[0])
                    Keys.onEscapePressed: ShellState.closeAll()
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: search.text === ""; text: "Search apps, do math, or > run a command"; color: ShellState.theme.textMuted; font.pixelSize: 16 }
                }
            }
            Repeater {
                model: parent.results
                Rectangle {
                    required property var modelData
                    width: 520; height: 38; radius: 12
                    color: hit.containsMouse ? ShellState.theme.cardHover : ShellState.theme.surface
                    Text { x: 20; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.label; color: ShellState.theme.text; font.pixelSize: 14 }
                    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: parent.parent.choose(parent.modelData) }
                }
            }
        }

        GridView {
            id: cards
            anchors {
                fill: parent
                topMargin: 120
                bottomMargin: 32
                leftMargin: parent.width * 0.07
                rightMargin: parent.width * 0.07
            }
            clip: true
            cellWidth: width / 3
            cellHeight: cellWidth * 0.6 + 36
            boundsBehavior: Flickable.StopAtBounds
            model: Hyprland.toplevels

            delegate: Item {
                id: card
                required property var modelData
                readonly property string appId: modelData.wayland?.appId ?? ""
                readonly property string icon: DesktopEntries.heuristicLookup(appId)?.icon || appId
                width: cards.cellWidth
                height: cards.cellHeight

                Rectangle { //glass card
                    id: glass
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
                    height: parent.height - 56
                    radius: ShellState.theme.largeRadius
                    Glow { visible: card.modelData.activated; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: parent.width * 0.8 }
                    color: ShellState.theme.glass
                    border.width: 0; border.color: card.modelData.activated ? ShellState.theme.accent : ShellState.theme.glassBorder
                    scale: tap.pressed ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: 90 * ShellState.theme.animScale } }

                    ClippingRectangle { // rounded corners
                        anchors.centerIn: parent
                        width: preview.implicitWidth
                        height: preview.implicitHeight
                        radius: 12
                        color: "transparent"
                        ScreencopyView { //live thumbnail, only captures while overview is open
                        id: preview
                        constraintSize: Qt.size(glass.width - 24, glass.height - 24)
                        captureSource: root.visible ? card.modelData.wayland : null
                        live: true
                        }
                    }
                    Image { //shown until the first frame arrives
                        anchors.centerIn: parent
                        visible: !preview.hasContent
                        width: 68
                        height: 68
                        sourceSize: Qt.size(136, 136)
                        source: Quickshell.iconPath(card.icon, "application-x-executable")
                    }
                }

                Text {
                    anchors { top: glass.bottom; topMargin: 8; left: glass.left; right: glass.right }
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: card.modelData.title
                    color: ShellState.theme.text
                    style: Text.Raised
                    styleColor: "#80000000"
                    font.pixelSize: 13
                }

                MouseArea {
                    id: tap
                    anchors.fill: glass
                    onClicked: {
                        if (card.modelData.workspace?.name === "special:minimized") ShellState.restoreWindow(card.modelData.address)
                        else ShellState.focusWindow(card.modelData.address)
                    }
                }
            }
        }
    }
}
