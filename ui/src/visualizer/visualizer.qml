import QtQuick
import QtQuick.Scene3D
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

Rectangle {
    color: "black"

    property int fixtureCount: 0
    property bool active: false
    property url meshDirectory

    property real time: 0

    FrameAnimation {
        running: active
        onTriggered: time += frameTime
    }

    property vector3d cameraTarget: Qt.vector3d(0,1,0)
    property real cameraDistance: 10
    property real cameraAzimuth: 0
    property real cameraElevation: 17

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
                    activeFrameGraph: ForwardRenderer{
                        camera: camera
                        clearColor: "#0a0c10"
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

            NodeInstantiator
            {
                model: 4
                delegate: Entity
                {
                    components: [
                        Mesh { source: meshDirectory + "stage/truss_square_2m.obj" },
                        PhongMaterial { ambient: "#202226"; diffuse: "#8a8f98"; shininess: 60 },
                        Transform
                        {
                            translation: Qt.vector3d(-3 + index * 2, 3.5, 0)
                            rotationY: 90
                        }
                    ]
                }
            }

            NodeInstantiator
            {
                model: 4
                delegate: MovingHead
                {
                    source: meshDirectory + "fixtures/moving_head.dae"
                    position: Qt.vector3d(-3 + index * 2, 3.2, 0)
                    pan: 50 * Math.sin(time * 0.9 + index * 0.8)
                    tilt: 35 * Math.sin(time * 1.3 + index * 0.8)
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        property real lastX: 0
        property real lastY: 0

        onPressed: (mouse) =>
        {
            lastX = mouse.x
            lastY = mouse.y
        }

        onPositionChanged: (mouse) =>
        {
            var dx = mouse.x - lastX
            var dy = mouse.y - lastY
            lastX = mouse.x
            lastY = mouse.y

            if (mouse.buttons & Qt.LeftButton)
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
                var step = cameraDistance * 0.8 / height
                cameraTarget = cameraTarget.plus(right.times(-dx * step)).plus(up.times(dy * step))
            }
        }

        onWheel: (wheel) =>
        {
            cameraDistance = Math.max(1, Math.min(50, cameraDistance * Math.pow(0.999, wheel.angleDelta.y)))
        }

        onDoubleClicked: resetCamera()
    }

    Text {
        x: 10
        y: 8
        color: "white"
        font.pixelSize: 16
        text: "Fixture Count: " + fixtureCount
    }
}