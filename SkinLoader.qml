import QtQuick
import Quickshell
import Quickshell.Io //needed for FileView

Scope { //loads each panel from the active skin, or from default/
    id: root

    readonly property string skinDir: "skins/" + ShellState.currentSkin + "/"

    readonly property bool custom: ShellState.currentSkin !== "default" //default never looks in skins/

    // a panel the skin does not have falls back to default/ on its own
    FileView { id: checkHome; path: root.custom ? Quickshell.shellPath(root.skinDir + "Home.qml") : "" }
    FileView { id: checkLauncher; path: root.custom ? Quickshell.shellPath(root.skinDir + "Launcher.qml") : "" }
    FileView { id: checkOverview; path: root.custom ? Quickshell.shellPath(root.skinDir + "Overview.qml") : "" }
    FileView { id: checkDock; path: root.custom ? Quickshell.shellPath(root.skinDir + "Dock.qml") : "" }
    // extra panels only exist if the skin ships them
    FileView { id: checkTopBar; path: root.custom ? Quickshell.shellPath(root.skinDir + "TopBar.qml") : "" }
    FileView { id: checkPopups; path: root.custom ? Quickshell.shellPath(root.skinDir + "Popups.qml") : "" }

    function panel(check: var, name: string): url {
        return Qt.resolvedUrl((root.custom && check.loaded ? root.skinDir : "default/") + name)
    }

    WindowStyle {} //window borders follow the skin
    Loader { source: root.panel(checkHome, "Home.qml") }
    Loader { source: root.panel(checkLauncher, "Launcher.qml") }
    Loader { source: root.panel(checkOverview, "Overview.qml") }
    Loader { source: root.panel(checkDock, "Dock.qml") }
    Loader { active: root.custom && checkTopBar.loaded; source: active ? Qt.resolvedUrl(root.skinDir + "TopBar.qml") : "" }
    Loader { active: root.custom && checkPopups.loaded; source: active ? Qt.resolvedUrl(root.skinDir + "Popups.qml") : "" }
}
