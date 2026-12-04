import QtQuick
import Qt5Compat.GraphicalEffects

// The shadow of the panel text, as in the Advanced Weather Widget's panel: with a high
// spread DropShadow draws a smooth halo around every glyph (an anti-aliased outline),
// and with an offset it is a shadow.
//
// Kept in a file of its own that PanelText loads on demand: if Qt5Compat is not
// installed only the shadow is missing, not the whole panel.
DropShadow {
    id: shadow

    // The item that is shadowed, and the settings (set by PanelText)
    property Item target: null
    property real intensity: 0.8
    property color tint: "black"
    property int blur: 3
    property int dx: 0
    property int dy: 0

    source: target
    spread: intensity
    color: tint
    radius: blur
    samples: Math.min(32, blur * 2 + 1)
    horizontalOffset: dx
    verticalOffset: dy
    cached: true
}
