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
        Quickshell.execDetached(["sh", "-c",
            'hyprctl hyprpaper wallpaper ",$0,cover"; ' +
            'sed -i "s|^\\( *path *= *\\).*|\\1$0|" "$HOME/.config/hypr/hyprpaper.conf"; ' + // keeps it after a restart
            'bash "$HOME/.config/arkeko/skins/cozy-warmth/colors.sh" "$0"', path])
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
