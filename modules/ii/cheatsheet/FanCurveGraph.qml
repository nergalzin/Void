pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick

/**
 * Editable fan curve: temperature (x) against fan speed (y, %).
 * - Drag a point to move it (snaps to 1 °C / 1 %). A point stays between its
 *   neighbours and never below the previous point's speed, so the curve can't
 *   slow the fan down as the temperature rises.
 * - Click an empty spot to add a point (up to maxPoints).
 * - Right-click (or double-click) a point to remove it (down to minPoints).
 * `points` is a list of [temp, duty]; every edit emits `edited(newPoints)`.
 */
Item {
    id: graph

    property var points: []
    property real tempMin: 25
    property real tempMax: 100
    property int minPoints: 2
    property int maxPoints: 5
    property bool editable: true
    // Live readings drawn on top (null = hidden)
    property var currentTemp: null
    property var currentDuty: null

    signal edited(var newPoints)

    property int dragIndex: -1
    property int hoverIndex: -1

    readonly property real padLeft: 44
    readonly property real padRight: 16
    readonly property real padTop: 14
    readonly property real padBottom: 30
    readonly property real plotW: Math.max(1, width - padLeft - padRight)
    readonly property real plotH: Math.max(1, height - padTop - padBottom)

    function xOf(t) { return padLeft + (t - tempMin) / (tempMax - tempMin) * plotW; }
    function yOf(d) { return padTop + (1 - d / 100) * plotH; }
    function tOf(x) { return tempMin + (x - padLeft) / plotW * (tempMax - tempMin); }
    function dOf(y) { return (1 - (y - padTop) / plotH) * 100; }
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

    // Fan speed the curve gives at temperature t (flat before the first and after the last point)
    function dutyAt(t) {
        const p = graph.points;
        if (!p || p.length === 0 || t == null) return null;
        if (t <= p[0][0]) return p[0][1];
        for (let i = 1; i < p.length; i++) {
            if (t <= p[i][0]) {
                const f = (t - p[i - 1][0]) / (p[i][0] - p[i - 1][0]);
                return p[i - 1][1] + f * (p[i][1] - p[i - 1][1]);
            }
        }
        return p[p.length - 1][1];
    }

    function copyPoints() {
        return graph.points.map(pt => [pt[0], pt[1]]);
    }

    function movePoint(i, x, y) {
        const p = copyPoints();
        const lo = i > 0 ? p[i - 1][0] + 1 : tempMin;
        const hi = i < p.length - 1 ? p[i + 1][0] - 1 : tempMax;
        const dLo = i > 0 ? p[i - 1][1] : 0;
        const dHi = i < p.length - 1 ? p[i + 1][1] : 100;
        p[i] = [clamp(Math.round(tOf(x)), lo, hi), clamp(Math.round(dOf(y)), dLo, dHi)];
        graph.edited(p);
    }

    function addPoint(x, y) {
        if (graph.points.length >= maxPoints) return;
        const t = Math.round(tOf(x));
        if (t < tempMin || t > tempMax) return;
        const p = copyPoints();
        if (p.some(pt => Math.abs(pt[0] - t) < 1)) return;
        let i = p.findIndex(pt => pt[0] > t);
        if (i < 0) i = p.length;
        const dLo = i > 0 ? p[i - 1][1] : 0;
        const dHi = i < p.length ? p[i][1] : 100;
        p.splice(i, 0, [t, clamp(Math.round(dOf(y)), dLo, dHi)]);
        graph.edited(p);
    }

    function removePoint(i) {
        if (graph.points.length <= minPoints) return;
        const p = copyPoints();
        p.splice(i, 1);
        graph.edited(p);
    }

    onPointsChanged: canvas.requestPaint()
    onCurrentTempChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        property color gridColor: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.88)
        property color lineColor: Appearance.colors.colPrimary
        property color fillColor: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.82)
        property color nowColor: Appearance.colors.colTertiary
        onLineColorChanged: requestPaint()
        onGridColorChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const g = graph;
            // Grid: every 10 °C and every 20 %
            ctx.lineWidth = 1;
            ctx.strokeStyle = gridColor;
            ctx.beginPath();
            for (let d = 0; d <= 100; d += 20) {
                const y = Math.round(g.yOf(d)) + 0.5;
                ctx.moveTo(g.padLeft, y);
                ctx.lineTo(g.padLeft + g.plotW, y);
            }
            const firstT = Math.ceil(g.tempMin / 10) * 10;
            for (let t = firstT; t <= g.tempMax; t += 10) {
                const x = Math.round(g.xOf(t)) + 0.5;
                ctx.moveTo(x, g.padTop);
                ctx.lineTo(x, g.padTop + g.plotH);
            }
            ctx.stroke();

            const p = g.points;
            if (!p || p.length === 0) return;
            // Curve, flat from the left edge to the first point and from the last point to the right edge
            const path = [[g.tempMin, p[0][1]]].concat(p).concat([[g.tempMax, p[p.length - 1][1]]]);
            ctx.beginPath();
            ctx.moveTo(g.xOf(path[0][0]), g.yOf(0));
            for (const pt of path) ctx.lineTo(g.xOf(pt[0]), g.yOf(pt[1]));
            ctx.lineTo(g.xOf(path[path.length - 1][0]), g.yOf(0));
            ctx.closePath();
            ctx.fillStyle = fillColor;
            ctx.fill();

            ctx.beginPath();
            for (let i = 0; i < path.length; i++) {
                const x = g.xOf(path[i][0]), y = g.yOf(path[i][1]);
                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            ctx.lineWidth = 2.5;
            ctx.lineJoin = "round";
            ctx.strokeStyle = lineColor;
            ctx.stroke();

            // Current temperature
            if (g.currentTemp != null && g.currentTemp >= g.tempMin && g.currentTemp <= g.tempMax) {
                const x = Math.round(g.xOf(g.currentTemp)) + 0.5;
                ctx.setLineDash([4, 4]);
                ctx.lineWidth = 1.5;
                ctx.strokeStyle = nowColor;
                ctx.beginPath();
                ctx.moveTo(x, g.padTop);
                ctx.lineTo(x, g.padTop + g.plotH);
                ctx.stroke();
                ctx.setLineDash([]);
            }
        }
    }

    // Axis labels
    Repeater {
        model: 6
        delegate: StyledText {
            required property int index
            x: graph.padLeft - width - 8
            y: graph.yOf(index * 20) - height / 2
            text: `${index * 20}%`
            color: Appearance.colors.colSubtext
            font.pixelSize: Appearance.font.pixelSize.smallest
        }
    }
    Repeater {
        model: Math.floor(graph.tempMax / 10) - Math.ceil(graph.tempMin / 10) + 1
        delegate: StyledText {
            required property int index
            readonly property real t: Math.ceil(graph.tempMin / 10) * 10 + index * 10
            x: graph.xOf(t) - width / 2
            y: graph.padTop + graph.plotH + 6
            text: `${t}°`
            color: Appearance.colors.colSubtext
            font.pixelSize: Appearance.font.pixelSize.smallest
        }
    }

    // Click on empty space adds a point
    MouseArea {
        x: graph.padLeft
        y: graph.padTop
        width: graph.plotW
        height: graph.plotH
        enabled: graph.editable && graph.points.length < graph.maxPoints
        cursorShape: enabled ? Qt.CrossCursor : Qt.ArrowCursor
        onClicked: mouse => graph.addPoint(mouse.x + x, mouse.y + y)
    }

    // Where the fan sits right now on this curve
    Rectangle {
        readonly property var duty: graph.currentDuty != null ? graph.currentDuty : graph.dutyAt(graph.currentTemp)
        visible: graph.currentTemp != null && duty != null && graph.currentTemp >= graph.tempMin && graph.currentTemp <= graph.tempMax
        width: 12
        height: 12
        radius: 6
        x: graph.xOf(graph.currentTemp ?? 0) - 6
        y: graph.yOf(duty ?? 0) - 6
        color: Appearance.colors.colTertiary
        border.width: 2
        border.color: Appearance.colors.colLayer1
    }

    // Draggable points
    Repeater {
        model: graph.points.length
        delegate: Item {
            id: handle
            required property int index
            readonly property var pt: graph.points[index] ?? [0, 0]
            readonly property bool active: graph.dragIndex === index || dragArea.containsMouse
            width: 28
            height: 28
            x: graph.xOf(pt[0]) - width / 2
            y: graph.yOf(pt[1]) - height / 2
            z: 2

            Rectangle {
                anchors.centerIn: parent
                width: handle.active ? 20 : 16
                height: width
                radius: width / 2
                color: Appearance.colors.colPrimary
                border.width: 3
                border.color: Appearance.colors.colLayer2Base ?? Appearance.colors.colLayer2
                Behavior on width { NumberAnimation { duration: 100 } }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                enabled: graph.editable
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        graph.removePoint(handle.index);
                        return;
                    }
                    graph.dragIndex = handle.index;
                }
                onDoubleClicked: graph.removePoint(handle.index)
                onPositionChanged: mouse => {
                    if (graph.dragIndex !== handle.index) return;
                    const p = mapToItem(graph, mouse.x, mouse.y);
                    graph.movePoint(handle.index, p.x, p.y);
                }
                onReleased: graph.dragIndex = -1
                onCanceled: graph.dragIndex = -1
            }

            // Value bubble while hovering/dragging
            Rectangle {
                visible: handle.active
                anchors.bottom: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 2
                width: bubbleText.implicitWidth + 14
                height: bubbleText.implicitHeight + 6
                radius: height / 2
                color: Appearance.m3colors.m3inverseSurface
                StyledText {
                    id: bubbleText
                    anchors.centerIn: parent
                    text: `${handle.pt[0]}° · ${handle.pt[1]}%`
                    color: Appearance.m3colors.m3inverseOnSurface
                    font.pixelSize: Appearance.font.pixelSize.smaller
                }
            }
        }
    }
}
