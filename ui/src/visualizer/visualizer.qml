import QtQuick
import QtQuick.Scene3D
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

Rectangle {
    color: "black"

    property int fixtureCount: 0
    property bool active: false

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
                position: Qt.vector3d(0,4,10)
                viewCenter: Qt.vector3d(0,1,0)
                upVector: Qt.vector3d(0,1,0)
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

            Entity {
                components: [
                    CuboidMesh { xExtent: 1; yExtent: 1; zExtent: 1},
                    PhongMaterial { diffuse: "#ffb020" },
                    Transform {
                        translation: Qt.vector3d(0, 0.5, 0)

                        NumberAnimation on rotationY {
                            running: active
                            from: 0
                            to: 360
                            duration: 6000
                            loops: Animation.Infinite
                        }
                    }
                ]
            }
        }
    }

    Text {
        x: 10
        y: 8
        color: "white"
        font.pixelSize: 16
        text: "Fixture Count: " + fixtureCount
    }
}