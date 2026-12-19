import QtQuick
import QtQuick.Scene3D
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

/* All sizes are in meters. The Y axis points up, X to the right, Z towards the audience. */
Rectangle
{
    id: visualizerRoot
    color: "black"

    /* ===================== Data from visualizer.cpp ===================== */

    property bool active: false
    property url meshDirectory
    property var fixtures: []      // the fixtures of the project
    property var objects: []       // other objects: band members, trusses, risers...

    /* ===================== Light ===================== */

    // How bright the room is without the fixtures: 0 = dark, 1 = work light
    property real ambientLight: 0.15

    // The lit fixtures, as spot lights for stage.frag (at most 32)
    readonly property int maxLights: 32
    property int lightCount: 0
    property var lightPositions: []
    property var lightDirections: []
    property var lightColors: []
    property var lightCones: []

    // Collect the lit fixtures, once per frame
    function updateLights()
    {
        var positions = [], directions = [], colors = [], cones = []

        for (var i = 0; i < fixtures.length && positions.length < maxLights; i++)
        {
            var item = fixtureItems.objectAt(i)
            if (!item || !item.beamReady || !item.isLit || !item.hasBeam)
                continue

            // the lens is at the top of the cone, and the beam points down its axis
            var m = item.beamMatrix
            var lens = m.times(Qt.vector4d(0, item.beamLength / 2, 0, 1))
            var axis = m.times(Qt.vector4d(0, -1, 0, 0))

            positions.push(Qt.vector3d(lens.x, lens.y, lens.z))
            directions.push(Qt.vector3d(axis.x, axis.y, axis.z).normalized())
            colors.push(Qt.vector3d(item.litColor.r, item.litColor.g, item.litColor.b))
            cones.push(Math.cos(item.beamAngle / 2 * Math.PI / 180))
        }

        var lit = positions.length

        // the arrays in the shader always have maxLights elements
        while (positions.length < maxLights)
        {
            positions.push(Qt.vector3d(0, 0, 0))
            directions.push(Qt.vector3d(0, -1, 0))
            colors.push(Qt.vector3d(0, 0, 0))
            cones.push(1)
        }

        lightPositions = positions
        lightDirections = directions
        lightColors = colors
        lightCones = cones
        lightCount = lit
    }

    FrameAnimation
    {
        running: active
        onTriggered: updateLights()
    }

    /* ===================== Signals to visualizer.cpp ===================== */

    // Fixture position in meters, and rotation in degrees
    signal fixtureMoved(int fixtureId, real x, real y, real z)
    signal fixtureRotated(int fixtureId, real x, real y, real z)

    // Objects: add, change position and rotation, remove
    signal objectAdded(string resource, real y, real rotationY)
    signal objectChanged(int objectId, real x, real y, real z, real rx, real ry, real rz)
    signal objectRemoved(int objectId)

    // A click anywhere in the scene: visualizer.cpp then takes the keyboard
    signal sceneClicked()

    /* ===================== Object catalog ===================== */

    // What can be added, how it is drawn (see StageObject.qml) and its height
    readonly property var catalog: [
        { name: "Singer",         resource: "visualizer/singer",       y: 0 },
        { name: "Guitarist",      resource: "visualizer/guitarist",    y: 0 },
        { name: "Bassist",        resource: "visualizer/bassist",      y: 0 },
        { name: "Drummer",        resource: "visualizer/drummer",      y: 0 },
        { name: "Keyboardist",    resource: "visualizer/keyboardist",  y: 0 },
        { name: "Riser 2 × 1 m",  resource: "visualizer/riser",        y: 0 },
        { name: "Mic stand",      resource: "visualizer/micstand",     y: 0 },
        { name: "Speaker stand",  resource: "visualizer/speakerstand", y: 0 },
        { name: "Truss",          resource: "visualizer/truss",        y: 3.5 }
    ]

    /* ===================== Selection ===================== */

    // Either a fixture or an object is selected, or nothing (-1)
    property int selectedIndex: -1     // fixture index
    property int selectedObject: -1    // object index
    readonly property bool hasSelection: selectedIndex >= 0 || selectedObject >= 0

    // When a list changes, the old selection is not valid anymore
    onFixturesChanged: selectedIndex = -1
    onObjectsChanged: selectedObject = -1

    function selectedItem()
    {
        if (selectedIndex >= 0)
            return fixtureItems.objectAt(selectedIndex)
        if (selectedObject >= 0)
            return objectItems.objectAt(selectedObject)
        return null
    }

    function clearSelection()
    {
        selectedIndex = -1
        selectedObject = -1
    }

    // Delete key. Fixtures are not deleted here, only objects
    function deleteSelected()
    {
        var item = selectedItem()
        if (item && item.isObject)
            objectRemoved(item.objectId)
    }

    /* ===================== Camera ===================== */

    // The camera orbits around the point it looks at (cameraTarget).
    // The distance is in meters, the angles in degrees.
    property vector3d cameraTarget: Qt.vector3d(0, 1, 0)
    property real cameraDistance: 10
    property real cameraAzimuth: 0      // left-right around the stage
    property real cameraElevation: 17   // how high above the floor

    function resetCamera()
    {
        cameraTarget = Qt.vector3d(0, 1, 0)
        cameraDistance = 10
        cameraAzimuth = 0
        cameraElevation = 17
    }

    /* ===================== Functions called by visualizer.cpp ===================== */

    // When the DMX values of a fixture change
    function setFixtureValues(index, intensity, color, pan, tilt)
    {
        var item = fixtureItems.objectAt(index)
        if (!item)
            return

        item.intensity = intensity
        item.beamColor = color
        item.pan = pan
        item.tilt = tilt
    }

    // Keys: movement in meters, rotation in degrees
    function nudgeSelected(dx, dy, dz, rx, ry, rz)
    {
        var item = selectedItem()
        if (!item)
            return

        item.position = Qt.vector3d(item.position.x + dx,
                                    Math.max(0, item.position.y + dy),
                                    item.position.z + dz)
        item.rotation = Qt.vector3d((item.rotation.x + rx) % 360,
                                    (item.rotation.y + ry) % 360,
                                    (item.rotation.z + rz) % 360)
        saveItem(item)
    }

    /* ===================== Helpers ===================== */

    // Tell C++ the new position and rotation of a fixture or an object.
    // For fixtures we send both, so that a fixture that was never moved
    // gets a saved position when you rotate it
    function saveItem(item)
    {
        if (item.isObject)
        {
            objectChanged(item.objectId, item.position.x, item.position.y, item.position.z,
                          item.rotation.x, item.rotation.y, item.rotation.z)
        }
        else
        {
            fixtureMoved(item.fixtureId, item.position.x, item.position.y, item.position.z)
            fixtureRotated(item.fixtureId, item.rotation.x, item.rotation.y, item.rotation.z)
        }
    }

    // A ray from the camera through a point on the screen: origin and direction, in meters
    function screenRay(screenX, screenY)
    {
        var inverse = camera.projectionMatrix.times(camera.viewMatrix).inverted()
        var nx = 2 * screenX / width - 1
        var ny = 1 - 2 * screenY / height
        var near = inverse.times(Qt.vector4d(nx, ny, -1, 1))
        var far = inverse.times(Qt.vector4d(nx, ny, 1, 1))
        var origin = Qt.vector3d(near.x / near.w, near.y / near.w, near.z / near.w)
        var end = Qt.vector3d(far.x / far.w, far.y / far.w, far.z / far.w)
        return { origin: origin, direction: end.minus(origin).normalized() }
    }

    // Distance of a point from the ray
    function rayDistance(ray, point)
    {
        return point.minus(ray.origin).crossProduct(ray.direction).length()
    }

    // What is under the mouse. Everything has its own click reach (fixture 40 cm,
    // band member 55 cm...) and the winner is the one relatively closest to the ray.
    // Long objects (trusses) are checked every 50 cm along their length.
    // Returns { kind: "fixture" or "object", index }, or null
    function pick(ray)
    {
        var best = null
        var bestScore = 1.0
        var i, item, score

        for (i = 0; i < fixtures.length; i++)
        {
            item = fixtureItems.objectAt(i)
            if (!item)
                continue
            score = rayDistance(ray, item.position) / 0.4
            if (score < bestScore)
            {
                best = { kind: "fixture", index: i }
                bestScore = score
            }
        }

        for (i = 0; i < objects.length; i++)
        {
            item = objectItems.objectAt(i)
            if (!item)
                continue
            var center = item.position.plus(Qt.vector3d(0, item.pickHeight, 0))
            score = rayDistance(ray, center) / item.pickRadius

            if (item.pickLength > 0)
            {
                // the object's own X axis, turned by its rotation around Y
                var angle = item.rotation.y * Math.PI / 180
                var axis = Qt.vector3d(Math.cos(angle), 0, -Math.sin(angle))
                for (var s = -item.pickLength / 2; s <= item.pickLength / 2; s += 0.5)
                    score = Math.min(score, rayDistance(ray, center.plus(axis.times(s))) / item.pickRadius)
            }

            if (score < bestScore)
            {
                best = { kind: "object", index: i }
                bestScore = score
            }
        }

        return best
    }

    // Where the ray crosses the horizontal plane at the given height
    function hitHeight(ray, y)
    {
        if (Math.abs(ray.direction.y) < 0.0001)
            return null
        var t = (y - ray.origin.y) / ray.direction.y
        return t > 0 ? ray.origin.plus(ray.direction.times(t)) : null
    }

    /* ===================== Scene ===================== */

    Scene3D
    {
        anchors.fill: parent
        visible: active

        Entity
        {
            components: [
                RenderSettings
                {
                    // Drawing order: first the solid objects, then the beams over them
                    activeFrameGraph: RenderSurfaceSelector
                    {
                        Viewport
                        {
                            normalizedRect: Qt.rect(0, 0, 1, 1)

                            CameraSelector
                            {
                                camera: camera

                                // pass 1: clear the screen, draw floor, trusses, fixtures
                                ClearBuffers
                                {
                                    buffers: ClearBuffers.ColorDepthBuffer
                                    clearColor: "#0a0c10"

                                    TechniqueFilter
                                    {
                                        matchAll: FilterKey { name: "renderingStyle"; value: "forward" }

                                        // The fixtures, for every StageMaterial (see stage.frag)
                                        parameters: [
                                            Parameter { name: "ambientLight"; value: ambientLight },
                                            Parameter { name: "lightCount"; value: lightCount },
                                            Parameter { name: "lightPosition[0]"; value: lightPositions },
                                            Parameter { name: "lightDirection[0]"; value: lightDirections },
                                            Parameter { name: "lightColor[0]"; value: lightColors },
                                            Parameter { name: "lightCone[0]"; value: lightCones }
                                        ]
                                    }
                                }

                                // pass 2: beams
                                TechniqueFilter
                                {
                                    matchAll: FilterKey { name: "renderingStyle"; value: "beam" }
                                }
                            }
                        }
                    }
                }
            ]

            Camera
            {
                id: camera
                projectionType: CameraLens.PerspectiveProjection
                fieldOfView: 45
                nearPlane: 0.1
                farPlane: 100
                viewCenter: cameraTarget
                upVector: Qt.vector3d(0, 1, 0)

                // The position is computed from the distance and the two angles
                position:
                {
                    var azimuth = cameraAzimuth * Math.PI / 180
                    var elevation = cameraElevation * Math.PI / 180
                    var direction = Qt.vector3d(Math.sin(azimuth) * Math.cos(elevation),
                                                Math.sin(elevation),
                                                Math.cos(azimuth) * Math.cos(elevation))
                    return cameraTarget.plus(direction.times(cameraDistance))
                }
            }

            // The room light, for the fixture bodies (set by the Ambient slider)
            Entity
            {
                components: [
                    DirectionalLight
                    {
                        worldDirection: Qt.vector3d(-0.3, -1, -0.6)
                        intensity: ambientLight
                    }
                ]
            }

            // Stage floor: 10 x 8 meters
            Entity
            {
                components: [
                    PlaneMesh { width: 10; height: 8 },
                    StageMaterial { diffuse: "#3a3f48" }
                ]
            }

            // Stage objects
            NodeInstantiator
            {
                id: objectItems
                model: objects
                delegate: StageObject
                {
                    objectId: modelData.id
                    resource: modelData.resource
                    meshDirectory: visualizerRoot.meshDirectory
                    position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
                    rotation: Qt.vector3d(modelData.rx, modelData.ry, modelData.rz)
                    selected: index === selectedObject
                }
            }

            // Fixtures from the project
            NodeInstantiator
            {
                id: fixtureItems
                model: fixtures
                delegate: MovingHead
                {
                    source: modelData.mesh === "" ? "" : meshDirectory + modelData.mesh
                    position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
                    hasBeam: modelData.hasBeam
                    fixtureId: modelData.id
                    rotation: Qt.vector3d(modelData.rx, modelData.ry, modelData.rz)
                    selected: index === selectedIndex
                }
            }
        }
    }

    // Left button on a fixture or object: select and move (with Shift: height)
    //   Ctrl: rotate around Y (left-right) and X (up-down). Ctrl+Shift: rotate around Z
    // Left button on empty space: orbit. Right button: pan the camera. Wheel: zoom
    // Double click on empty space: reset the view
    MouseArea
    {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        property real lastX: 0
        property real lastY: 0

        property bool dragging: false   // dragging something
        property bool rotating: false   // rotating something (Ctrl)
        property bool moved: false      // something really moved
        property vector3d grabOffset    // from the clicked point to the dragged item

        onPressed: (mouse) =>
        {
            lastX = mouse.x
            lastY = mouse.y
            dragging = false
            rotating = false
            moved = false

            sceneClicked()

            if (mouse.button !== Qt.LeftButton)
                return

            var ray = screenRay(mouse.x, mouse.y)
            var hit = pick(ray)

            clearSelection()
            if (hit === null)
                return

            if (hit.kind === "fixture")
                selectedIndex = hit.index
            else
                selectedObject = hit.index

            if (mouse.modifiers & Qt.ControlModifier)
            {
                rotating = true
            }
            else
            {
                var item = selectedItem()
                var point = hitHeight(ray, item.position.y)
                if (point)
                {
                    grabOffset = item.position.minus(point)
                    dragging = true
                }
            }
        }

        onPositionChanged: (mouse) =>
        {
            var dx = mouse.x - lastX
            var dy = mouse.y - lastY
            lastX = mouse.x
            lastY = mouse.y

            var item = selectedItem()

            if (rotating && item)
            {
                var r = item.rotation

                if (mouse.modifiers & Qt.ShiftModifier)
                {
                    // Ctrl+Shift, left-right: tilt sideways (around Z)
                    item.rotation = Qt.vector3d(r.x, r.y, (r.z - dx * 0.5) % 360)
                }
                else
                {
                    // Ctrl, left-right: around the vertical axis (Y). Up-down: forward-back (X)
                    item.rotation = Qt.vector3d((r.x + dy * 0.5) % 360, (r.y + dx * 0.5) % 360, r.z)
                }
                moved = true
            }
            else if (dragging && item)
            {
                if (mouse.modifiers & Qt.ShiftModifier)
                {
                    // Height: mouse up-down, from the floor up to 15 m
                    var step = cameraDistance * 0.8 / height
                    var newY = Math.max(0, Math.min(15, item.position.y - dy * step))
                    item.position = Qt.vector3d(item.position.x, newY, item.position.z)
                }
                else
                {
                    // Along the stage, at the same height
                    var point = hitHeight(screenRay(mouse.x, mouse.y), item.position.y)
                    if (point)
                    {
                        var target = point.plus(grabOffset)
                        item.position = Qt.vector3d(target.x, item.position.y, target.z)
                    }
                }
                moved = true
            }
            else if (mouse.buttons & Qt.LeftButton)
            {
                cameraAzimuth -= dx * 0.3
                // Not below the floor and not over the top
                cameraElevation = Math.max(0, Math.min(89, cameraElevation + dy * 0.3))
            }
            else if (mouse.buttons & Qt.RightButton)
            {
                // Move the point the camera looks at, along the screen "right" and "up"
                var forward = camera.viewCenter.minus(camera.position).normalized()
                var right = forward.crossProduct(camera.upVector).normalized()
                var up = right.crossProduct(forward)
                var panStep = cameraDistance * 0.8 / height
                cameraTarget = cameraTarget.plus(right.times(-dx * panStep)).plus(up.times(dy * panStep))
            }
        }

        onReleased:
        {
            if ((dragging || rotating) && moved)
                saveItem(selectedItem())

            dragging = false
            rotating = false
        }

        onWheel: (wheel) =>
        {
            cameraDistance = Math.max(1, Math.min(50, cameraDistance * Math.pow(0.999, wheel.angleDelta.y)))
        }

        onDoubleClicked: if (!hasSelection) resetCamera()
    }

    /* ===================== Panel to add objects ===================== */

    Column
    {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 4

        Text
        {
            text: "Add to stage"
            color: "#c8ccd4"
            font.pixelSize: 13
            font.bold: true
        }

        Repeater
        {
            model: catalog
            delegate: PanelButton
            {
                label: modelData.name
                onClicked: objectAdded(modelData.resource, modelData.y, 0)
            }
        }

        Item { width: 1; height: 8 }

        PanelButton
        {
            label: "Delete selected"
            enabled: selectedObject >= 0
            onClicked: deleteSelected()
        }

        Item { width: 1; height: 8 }

        Text
        {
            text: "Ambient: " + Math.round(ambientLight * 100) + "%"
            color: "#c8ccd4"
            font.pixelSize: 13
            font.bold: true
        }

        // A slider, made by hand like the buttons: drag or click along the bar
        Rectangle
        {
            width: 150
            height: 8
            radius: 4
            color: "#2a2e36"
            border.color: "#50566a"

            Rectangle
            {
                width: parent.width * ambientLight
                height: parent.height
                radius: 4
                color: "#8a90a0"
            }

            MouseArea
            {
                anchors.fill: parent
                anchors.margins: -6     // easier to grab
                function setFrom(mouseX) { ambientLight = Math.max(0, Math.min(1, mouseX / width)) }
                onPressed: (mouse) => setFrom(mouse.x)
                onPositionChanged: (mouse) => setFrom(mouse.x)
            }
        }
    }

    // A panel button. Made by hand, to avoid adding one more Qt module
    component PanelButton: Rectangle
    {
        id: button
        property string label
        signal clicked()

        width: 150
        height: 26
        radius: 4
        opacity: enabled ? 1 : 0.4
        color: buttonArea.pressed ? "#4a5060" : buttonArea.containsMouse ? "#3a404c" : "#2a2e36"
        border.color: "#50566a"

        Text
        {
            anchors.centerIn: parent
            text: button.label
            color: "white"
            font.pixelSize: 12
        }

        MouseArea
        {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }

    Text
    {
        x: 10
        y: 8
        color: "white"
        font.pixelSize: 16
        text: "Fixtures: " + fixtures.length
    }
}
