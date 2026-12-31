import QtQuick
import TheLine.Ui
import qs.services

// PercentShell's tile frame. It keeps The Line's original growth/animation contract,
// while allowing the bar presets to change the frame, surface and spacing.
Item {
    id: tile

    property string style: Config.barStyle
    property string anchorSide: "left"   // left | center | right
    property string mode: "rest"         // rest | toast | open
    property real margin: style === "ryoku-float" ? Theme.u(18)
        : style === "triple-capsule" ? Theme.u(12)
        : style === "minimal-pulse" ? Theme.u(10) : Theme.u(16)
    property real restW: Theme.u(176)
    property real restH: Theme.tileHeight
    property real toastW: restW
    property real toastH: restH
    property real openW: restW
    property real openH: restH

    property bool driven: false
    property real drivenW: restW
    property real drivenH: restH
    property real drivenFillW: restW
    property real drivenFillH: restH

    property bool collapsed: false
    readonly property bool open: mode === "open"
    readonly property real targetW: mode === "open" ? openW : (mode === "toast" ? toastW : restW)
    readonly property real targetH: collapsed ? 0 : (mode === "open" ? openH : (mode === "toast" ? toastH : restH))

    default property alias topData: topRow.data
    property alias bodyData: body.data

    property bool bodyVisible: false
    readonly property real cornerRadius: style === "ryoku-float" ? Theme.u(13)
        : style === "triple-capsule" ? Theme.u(21)
        : style === "minimal-pulse" ? Theme.u(5) : 0
    readonly property real surfaceOpacity: style === "ryoku-float" ? 0.84
        : style === "minimal-pulse" ? 0.76 : 1
    property color borderColor: style === "editorial-rail" ? Theme.accent
        : hover.hovered ? Theme.borderStrong : Theme.border

    function _sideX(w) {
        return anchorSide === "left" ? 0 : (anchorSide === "right" ? tile.width - w : (tile.width - w) / 2);
    }

    y: Theme.u(10)
    x: anchorSide === "left" ? margin : (anchorSide === "right" ? parent.width - margin - width : (parent.width - width) / 2)
    width: driven ? drivenW : targetW
    height: driven ? drivenH : targetH
    clip: true

    Behavior on width {
        enabled: !tile.driven
        SequentialAnimation {
            PauseAnimation { duration: tile.targetW < tile.width ? Anim.closeLead : 0 }
            NumberAnimation { duration: Anim.panel; easing.type: Anim.easing }
        }
    }
    Behavior on height {
        enabled: !tile.driven
        SequentialAnimation {
            PauseAnimation { duration: tile.targetH < tile.height ? Anim.closeLead : 0 }
            NumberAnimation { duration: Anim.panel; easing.type: Anim.easing }
        }
    }
    Behavior on borderColor {
        ColorAnimation { duration: Anim.hover }
    }

    onModeChanged: {
        if (mode !== "rest") {
            hideTimer.stop();
            bodyVisible = true;
        } else {
            hideTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: Anim.panel
        onTriggered: tile.bodyVisible = false
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    Rectangle {
        id: fill
        color: Theme.surface
        opacity: tile.surfaceOpacity
        radius: tile.cornerRadius
        width: tile.driven ? tile.drivenFillW : tile.targetW
        height: tile.driven ? tile.drivenFillH : tile.targetH
        x: tile._sideX(width)

        Behavior on width {
            enabled: !tile.driven
            SequentialAnimation {
                PauseAnimation { duration: tile.targetW < fill.width ? Anim.closeLead : Anim.fillLag }
                NumberAnimation { duration: Anim.panel; easing.type: Anim.easing }
            }
        }
        Behavior on height {
            enabled: !tile.driven
            SequentialAnimation {
                PauseAnimation { duration: tile.targetH < fill.height ? Anim.closeLead : Anim.fillLag }
                NumberAnimation { duration: Anim.panel; easing.type: Anim.easing }
            }
        }
    }

    Item {
        id: topRow
        width: tile.width
        height: Theme.tileHeight - 1
        opacity: tile.collapsed ? 0 : 1

        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: tile.collapsed ? 0 : Math.round(Anim.panel * 0.6) }
                NumberAnimation { duration: tile.collapsed ? Anim.exitFade : Anim.base }
            }
        }
    }

    Rectangle {
        id: rule
        y: Theme.tileHeight - 1
        width: tile.width
        height: 1
        color: Theme.border

        transform: Scale {
            origin.x: tile.anchorSide === "left" ? 0 : (tile.anchorSide === "right" ? rule.width : rule.width / 2)
            xScale: tile.mode === "rest" ? 0 : 1

            Behavior on xScale {
                SequentialAnimation {
                    PauseAnimation { duration: tile.mode === "rest" ? 0 : Anim.ruleDelay }
                    NumberAnimation { duration: Anim.panel; easing.type: Anim.easing }
                }
            }
        }
    }

    Item {
        id: body
        y: Theme.tileHeight
        width: tile.openW
        height: tile.openH - Theme.tileHeight
        x: tile._sideX(width)
        visible: tile.bodyVisible
        enabled: tile.mode !== "rest"
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: tile.borderColor
        radius: tile.cornerRadius
    }
}
