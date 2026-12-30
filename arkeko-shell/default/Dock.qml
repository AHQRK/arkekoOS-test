import QtQuick
import qs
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
        visible: ShellState.cfg.dock.enabled && !ShellState.hideForFullscreen && (atHome || minRepeater.count > 0)

        //turns pinned names into real installed apps so icons and launching match
        readonly property var pinned: {
            const apps = ShellState.allApps
            return ShellState.cfg.dock.pinnedApps
                .map(n => DesktopEntries.heuristicLookup(n)
                    ?? apps.find(a => a.name.toLowerCase().startsWith(n.split("-")[0])))
                .filter(e => e)
        }

        //minimized windows in special:minimized, ordered by ShellState.minimizedStack
        readonly property var minimizedWindows: {
            const stack = ShellState.minimizedStack ?? []
            const normalize = addr => String(addr ?? "").replace(/^0x/i, "").toLowerCase()
            const wins = ShellState.openWindows.filter(w => {
                const wsName = w.workspace?.name ?? ""
                return wsName === "special:minimized" || wsName === "minimized"
            })
            return wins.slice().sort((a, b) => {
                const ia = stack.map(normalize).indexOf(normalize(a.address))
                const ib = stack.map(normalize).indexOf(normalize(b.address))
                if (ia === -1 && ib === -1) return 0
                if (ia === -1) return -1
                if (ib === -1) return 1
                return ia - ib
            })
        }

        function resolveAppIcon(appId) {
            const clean = String(appId ?? "").trim()
            if (!clean) return "application-x-executable"
            const entry = DesktopEntries.heuristicLookup(clean)
                ?? ShellState.allApps.find(a =>
                    (a.id ?? "").toLowerCase() === clean.toLowerCase()
                    || (a.execString ?? "").toLowerCase().includes(clean.toLowerCase())
                    || (a.name ?? "").toLowerCase() === clean.toLowerCase()
                )
            return entry?.icon || clean
        }

        component Tile: Rectangle {
            id: tile
            property string icon
            signal tapped()
            width: 68
            height: 68
            radius: 16
            scale: area.pressed ? 0.9 : 1
            gradient: Gradient {
                GradientStop { position: 0; color: "#ffffff" }
                GradientStop { position: 1; color: "#dfe1e8" }
            }
            Image {
                anchors.centerIn: parent
                width: 52
                height: 52
                sourceSize: Qt.size(104, 104)
                source: Quickshell.iconPath(tile.icon || "application-x-executable", "application-x-executable")
            }
            MouseArea {
                id: area
                anchors.fill: parent
                onClicked: tile.tapped()
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 30
            color: ShellState.theme.glass ?? "#400d0f17"
            border.color: ShellState.theme.glassBorder ?? "#26ffffff"

            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: 14

                Repeater {
                    model: root.atHome ? root.pinned : []
                    delegate: Tile {
                        required property var modelData
                        icon: modelData.icon
                        onTapped: ShellState.launchApp(modelData)
                    }
                }

                Rectangle { //divider between pinned and minimized
                    visible: root.atHome && minRepeater.count > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 48
                    color: ShellState.theme.glassBorder ?? "#26ffffff"
                }

                Repeater {
                    id: minRepeater
                    model: root.minimizedWindows
                    delegate: Tile {
                        required property var modelData
                        readonly property string appId: modelData.wayland?.appId ?? modelData.class ?? ""
                        icon: root.resolveAppIcon(appId)
                        onTapped: ShellState.restoreWindow(modelData.address)
                    }
                }
            }
        }
    }
}