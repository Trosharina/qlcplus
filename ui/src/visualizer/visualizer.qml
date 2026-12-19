import QtQuick
import QtQuick.Scene3D
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

Rectangle {
    color: "black"

    property var fixtures: []
    signal fixtureMoved(int fixtureId, real x, real y, real z)
    signal fixtureRotated(int fixtureId, real x, real y, real z)
    signal sceneClicked()

    property int selectedIndex: -1
    onFixturesChanged: selectedIndex = -1
    property bool active: false
    property url meshDirectory

    property vector3d cameraTarget: Qt.vector3d(0,1,0)
    property real cameraDistance: 10
    property real cameraAzimuth: 0
    property real cameraElevation: 17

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

    function saveItem(item)
    {
        fixtureMoved(item.fixtureId, item.position.x, item.position.y, item.position.z)
        fixtureRotated(item.fixtureId, item.rotation.x, item.rotation.y, item.rotation.z)
    }

    function nudgeSelected(dx, dy, dz, rx, ry, rz)
    {
        var item = fixtureItems.objectAt(selectedIndex)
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

    function pickFixture(ray)
    {
        var best = -1
        var bestDistance = 0.4
        for (var i = 0; i < fixtures.length; i++)
        {
            var item = fixtureItems.objectAt(i)
            if (!item)
                continue
            var distance = item.position.minus(ray.origin).crossProduct(ray.direction).length()
            if (distance < bestDistance)
            {
                best = i
                bestDistance = distance
            }
        }
        return best
    }

    function hitHeight(ray, y)
    {
        if (Math.abs(ray.direction.y) < 0.0001)
            return null
        var t = (y - ray.origin.y) / ray.direction.y
        return t > 0 ? ray.origin.plus(ray.direction.times(t)) : null
    }

    function resetCamera(){
        cameraTarget: Qt.vector3d(0,1,0)
        cameraDistance = 10
        cameraAzimuth = 0
        cameraElevation = 17
    }

    Scene3D
    {
        anchors.fill: parent
        visible: active

        Entity{
            components: [
                RenderSettings{
                                        // Redosled crtanja: prvo čvrsti objekti, pa snopovi preko njih
                    activeFrameGraph: RenderSurfaceSelector
                    {
                        Viewport
                        {
                            normalizedRect: Qt.rect(0, 0, 1, 1)

                            CameraSelector
                            {
                                camera: camera

                                // 1. prolaz: obriši ekran i nacrtaj pod, truss, fiksture
                                ClearBuffers
                                {
                                    buffers: ClearBuffers.ColorDepthBuffer
                                    clearColor: "#0a0c10"

                                    TechniqueFilter
                                    {
                                        matchAll: FilterKey { name: "renderingStyle"; value: "forward" }
                                    }
                                }

                                // 2. prolaz: snopovi
                                TechniqueFilter
                                {
                                    matchAll: FilterKey { name: "renderingStyle"; value: "beam" }
                                }
                            }
                        }
                    }
                }
            ]

            Camera {
                id: camera
                projectionType: CameraLens.PerspectiveProjection
                fieldOfView: 45
                nearPlane: 0.1
                farPlane: 100
                viewCenter: cameraTarget
                upVector: Qt.vector3d(0,1,0)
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

            Entity{
                components: [
                    DirectionalLight {
                        worldDirection: Qt.vector3d(-0.3, -1, -0.6)
                        intensity: 0.8
                    }
                ]
            }

            Entity {
                components: [
                    PlaneMesh { width: 10; height: 8 },
                    PhongMaterial { ambient: "#15181e"; diffuse: "#3a3f48"; specular: "black"}
                ]
            }

                        // Po jedan truss od 8 m za svaki red fikstura, na 1,5 m razmaka
            NodeInstantiator
            {
                model: Math.max(1, Math.ceil(fixtures.length / 8)) * 4
                delegate: Entity
                {
                    components: [
                        Mesh { source: meshDirectory + "stage/truss_square_2m.obj" },
                        PhongMaterial { ambient: "#202226"; diffuse: "#8a8f98"; shininess: 60 },
                        Transform
                        {
                            translation: Qt.vector3d(-3 + (index % 4) * 2, 3.5, -Math.floor(index / 4) * 1.5)
                            rotationY: 90
                        }
                    ]
                }
            }

            // Fiksture iz projekta
            NodeInstantiator
            {
                model: fixtures
                id: fixtureItems
                delegate: MovingHead
                {
                    source: modelData.mesh === "" ? "" : meshDirectory + modelData.mesh
                    position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
                    hasBeam: modelData.hasBeam
                    fixtureId: modelData.id
                    rotation: Qt.vector3d(modelData.rx, modelData.ry, modelData.rz)
                    selected: index == selectedIndex
                }
            }
        }
    }

        // Levi taster na fiksturi: selekcija i pomeranje (sa Shift: visina, sa Ctrl: rotacija)
    // Levi taster na praznom: okretanje. Desni: pomeranje kamere. Točkić: zum
    // Dupli klik: početni pogled
    MouseArea
    {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        property real lastX: 0
        property real lastY: 0

        property bool dragging: false   // da li vučemo fiksturu
        property bool rotating: false   // da li okrećemo fiksturu (Ctrl)
        property bool moved: false      // da li se fikstura stvarno pomerila
        property vector3d grabOffset    // razmak od tačke klika do fiksture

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
            selectedIndex = pickFixture(ray)

            if (selectedIndex >= 0 && (mouse.modifiers & Qt.ControlModifier))
            {
                rotating = true
            }
            else if (selectedIndex >= 0)
            {
                var item = fixtureItems.objectAt(selectedIndex)
                var hit = hitHeight(ray, item.position.y)
                if (hit)
                {
                    grabOffset = item.position.minus(hit)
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

            if (rotating)
            {
                var rotated = fixtureItems.objectAt(selectedIndex)
                var r = rotated.rotation

                if (mouse.modifiers & Qt.ShiftModifier)
                {
                    // Ctrl+Shift, levo-desno: naginjanje levo-desno (oko Z)
                    rotated.rotation = Qt.vector3d(r.x, r.y, (r.z - dx * 0.5) % 360)
                }
                else
                {
                    // Ctrl, levo-desno: oko vertikalne ose (Y). Gore-dole: napred-nazad (X)
                    rotated.rotation = Qt.vector3d((r.x + dy * 0.5) % 360, (r.y + dx * 0.5) % 360, r.z)
                }
                moved = true
            }
            else if (dragging)
            {
                var item = fixtureItems.objectAt(selectedIndex)
                if (mouse.modifiers & Qt.ShiftModifier)
                {
                    // Visina: gore-dole mišem, od poda do 15 m
                    var step = cameraDistance * 0.8 / height
                    var newY = Math.max(0, Math.min(15, item.position.y - dy * step))
                    item.position = Qt.vector3d(item.position.x, newY, item.position.z)
                }
                else
                {
                    // Po bini, na istoj visini
                    var hit = hitHeight(screenRay(mouse.x, mouse.y), item.position.y)
                    if (hit)
                    {
                        var target = hit.plus(grabOffset)
                        item.position = Qt.vector3d(target.x, item.position.y, target.z)
                    }
                }
                moved = true
            }
            else if (mouse.buttons & Qt.LeftButton)
            {
                cameraAzimuth -= dx * 0.3
                // Ne ispod poda i ne preko vrha
                cameraElevation = Math.max(0, Math.min(89, cameraElevation + dy * 0.3))
            }
            else if (mouse.buttons & Qt.RightButton)
            {
                // Pomeramo tačku u koju kamera gleda, u pravcu "desno" i "gore" sa ekrana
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
                saveItem(fixtureItems.objectAt(selectedIndex))

            dragging = false
            rotating = false
        }

        onWheel: (wheel) =>
        {
            cameraDistance = Math.max(1, Math.min(50, cameraDistance * Math.pow(0.999, wheel.angleDelta.y)))
        }

        onDoubleClicked: if (selectedIndex < 0) resetCamera()
    }

    Text {
        x: 10
        y: 8
        color: "white"
        font.pixelSize: 16
        text: "Fixture Count: " + fixture.length
    }
}