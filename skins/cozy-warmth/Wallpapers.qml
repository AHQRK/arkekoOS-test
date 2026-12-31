import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs

// wallpaper picker: click a picture to set it and recolor the shell from it
Scope {
    id: root
    property bool open: false
    readonly property string folder: Quickshell.env("HOME") + "/Wallpapers"

    function pick(path) {
        open = false
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/arkeko/skins/cozy-warmth/set-wallpaper.sh", path])
    }

    IpcHandler { target: "wallpapers"; function toggle(): void { root.open = !root.open } }
    FolderListModel { id: pictures; folder: "file://" + root.folder; showDirs: false }

    PanelWindow {
        visible: root.open
        implicitWidth: 720
        implicitHeight: 460
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "arkeko-wallpapers"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            radius: ShellState.theme.largeRadius
            color: ShellState.theme.surface
            border.width: 2
            border.color: ShellState.theme.glassBorder
            focus: true
            Keys.onEscapePressed: root.open = false

            Text { x: 20; y: 16; text: "Wallpapers"; color: ShellState.theme.text; font.pixelSize: 18; font.bold: true }
            Rectangle { // amber or Material 3 colors
                x: 160; y: 14; width: 150; height: 28; radius: 14
                color: ShellState.theme.card
                Text { anchors.centerIn: parent; text: "Switch amber / M3"; color: ShellState.theme.text; font.pixelSize: 12 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["bash", "-c", 'd="$HOME/.config/arkeko/skins/cozy-warmth"; if [ -f "$d/amber.flag" ]; then rm "$d/amber.flag"; else touch "$d/amber.flag"; fi; w=$(sed -n "s/^ *path *= *//p" "$HOME/.config/hypr/hyprpaper.conf" | head -1); w="${w/#~/$HOME}"; [ -d "$w" ] && w=""; bash "$d/colors.sh" $w'])
                }
            }
            Text { anchors { right: parent.right; rightMargin: 20 } y: 18; text: "Esc to close"; color: ShellState.theme.textMuted }

            GridView {
                anchors { fill: parent; margins: 14; topMargin: 52 }
                clip: true
                cellWidth: width / 3
                cellHeight: 140
                model: pictures
                delegate: Item {
                    required property string filePath
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight
                    ClippingRectangle {
                        anchors { fill: parent; margins: 6 }
                        radius: 12
                        color: ShellState.theme.card
                        scale: area.containsMouse ? 1.04 : 1
                        Behavior on scale { NumberAnimation { duration: 150 } }
                        Image {
                            anchors.fill: parent
                            source: "file://" + filePath
                            sourceSize.width: 440
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.pick(filePath) }
                    }
                }
            }
        }
    }
}
