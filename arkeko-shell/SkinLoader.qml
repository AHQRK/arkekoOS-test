import QtQuick
import Quickshell
import Quickshell.Io //needed for FileView to check if user skin files exist

Scope { //holds the skin validation checks and dynamic loaders
    id: root //identifier for quickshell

    readonly property string skinsRoot: Quickshell.env("HOME") + "/.config/arkeko/skins"
    readonly property string activeSkin: ShellState.currentSkin
    readonly property bool isUserSkin: activeSkin !== "" && activeSkin !== "default"

    // only points to ~/.config/arkeko/skins/ when a custom user skin is active
    readonly property string customFolder: isUserSkin
        ? skinsRoot + "/" + activeSkin
        : ""

    property bool customFolderExists: false
    property var discoveredFiles: []
    property string _pendingScanFolder: ""

    // checks every required panel file ONLY when a user skin is selected
    FileView { id: checkHome; watchChanges: true; onFileChanged: reload() }
    FileView { id: checkLauncher; watchChanges: true; onFileChanged: reload() }
    FileView { id: checkOverview; watchChanges: true; onFileChanged: reload() }
    FileView { id: checkDock; watchChanges: true; onFileChanged: reload() }

    // optional skin.json check for user skins (used to load any "extra" / "files" QML files)
    FileView { id: checkSkinJson; watchChanges: true; onFileChanged: reload() }

    function toFileUrl(relPath: string): url {
        if (!root.isUserSkin || !root.customFolderExists || !relPath) return ""
        return Qt.resolvedUrl("file://" + root.customFolder + "/" + relPath.replace(/^\/+/, ""))
    }

    function syncSkinFiles(): void {
        const folder = root.customFolder

        if (!root.isUserSkin || folder === "") {
            root.customFolderExists = false
            root.discoveredFiles = []
            root._pendingScanFolder = ""
            checkHome.path = ""
            checkLauncher.path = ""
            checkOverview.path = ""
            checkDock.path = ""
            checkSkinJson.path = ""
            return
        }

        checkHome.path = folder + "/Home.qml"
        checkLauncher.path = folder + "/Launcher.qml"
        checkOverview.path = folder + "/Overview.qml"
        checkDock.path = folder + "/Dock.qml"
        checkSkinJson.path = folder + "/skin.json"

        checkHome.reload()
        checkLauncher.reload()
        checkOverview.reload()
        checkDock.reload()
        checkSkinJson.reload()

        root._pendingScanFolder = folder
        if (!dirCheck.running) {
            dirCheck.targetFolder = folder
            dirCheck.running = true
        }
    }

    onCustomFolderChanged: root.syncSkinFiles()
    Component.onCompleted: root.syncSkinFiles()

    Process {
        id: dirCheck
        property string targetFolder: ""
        command: ["sh", "-c", "test -d \"$1\"", "_", targetFolder]
        onExited: (exitCode) => {
            const exists = exitCode === 0
            root.customFolderExists = exists

            if (!exists) {
                root.discoveredFiles = []
            } else if (!extraScan.running) {
                extraScan.targetFolder = targetFolder
                extraScan.running = true
            }

            if (root._pendingScanFolder !== "" && root._pendingScanFolder !== root.customFolder) {
                root.syncSkinFiles()
            } else {
                root._pendingScanFolder = ""
            }
        }
    }

    Process {
        id: extraScan
        property string targetFolder: ""
        command: [
            "find", "-L", targetFolder,
            "-type", "f", "-name", "*.qml",
            "-printf", "%P\\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.discoveredFiles = text
                    .split("\n")
                    .map(line => line.replace(/^\.?\//, "").trim())
                    .filter(line => line.length > 0)
                    .sort()
            }
        }
        onExited: () => {
            if (root._pendingScanFolder !== "" && root._pendingScanFolder !== extraScan.targetFolder) {
                root.syncSkinFiles()
            }
        }
    }

    // each panel falls back to default/ on its own when the user skin does not have it
    function panel(check: var, name: string): url {
        if (root.isUserSkin && root.customFolderExists && check.loaded) {
            return root.toFileUrl(name)
        }
        return Qt.resolvedUrl("default/" + name) //stays inside the shell so panels share ShellState with Ipc
    }

    // parses optional "extra" / "files" lists from the user skin's skin.json
    readonly property var manifestExtras: {
        try {
            if (!root.isUserSkin || !root.customFolderExists || !checkSkinJson.loaded) return []
            const data = JSON.parse(checkSkinJson.text())
            const list = []
            if (Array.isArray(data.extra)) list.push(...data.extra)
            if (Array.isArray(data.files)) list.push(...data.files)
            return list
        } catch (e) {
            return []
        }
    }

    // combines explicit skin.json entries with every .qml file discovered inside the user skin folder
    readonly property var allExtras: {
        const core = new Set(["Home.qml", "Launcher.qml", "Overview.qml", "Dock.qml"])
        const merged = new Set()

        for (const entry of root.manifestExtras) {
            if (typeof entry === "string") {
                const clean = entry.replace(/^\.?\//, "").trim()
                if (clean.length > 0 && !core.has(clean)) {
                    merged.add(clean)
                }
            }
        }

        for (const entry of root.discoveredFiles) {
            if (!core.has(entry)) {
                merged.add(entry)
            }
        }

        return Array.from(merged).sort()
    }

    // dynamic loaders for the 4 core panels
    Loader { active: true; source: root.panel(checkHome, "Home.qml") }
    Loader { active: true; source: root.panel(checkLauncher, "Launcher.qml") }
    Loader { active: true; source: root.panel(checkOverview, "Overview.qml") }
    Loader { active: true; source: root.panel(checkDock, "Dock.qml") }

    // dynamic loaders for any extra QML files in the user skin (including subfolders)
    Instantiator { //Repeater needs a visual parent, which a Scope is not
        model: (root.isUserSkin && root.customFolderExists) ? root.allExtras : []
        delegate: Loader {
            required property string modelData
            active: root.isUserSkin && root.customFolderExists && modelData.length > 0
            source: root.toFileUrl(modelData)
        }
    }
    Loader { source: Qt.resolvedUrl("skins/cozy-warmth/Wallpapers.qml") }
}