import QtQuick
import QtQuick.Effects
import qs

// amber line with real blurred bloom, put it on the bottom edge of anything
Item {
    id: root
    property real strength: 0.35
    height: 3
    Rectangle {
        id: line
        anchors.fill: parent
        layer.enabled: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: ShellState.theme.glow ?? ShellState.theme.accent ?? "#dc143c" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    MultiEffect { // two passes: wide soft halo, then a tight bright one
        source: line; anchors.fill: line
        blurEnabled: true; blur: 1; blurMax: 48; brightness: 0; opacity: root.strength
    }
    MultiEffect {
        source: line; anchors.fill: line
        blurEnabled: true; blur: 1; blurMax: 16; brightness: 0; opacity: root.strength
    }
}