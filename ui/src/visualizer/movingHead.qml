import QtQuick
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

Entity {
    id: fixture

    property int fixtureId: -1
    property bool selected: false

    property string source
    property bool hasBeam: true

    property vector3d position
    property vector3d rotation

    property real pan: 0
    property real tilt: 0
    property color beamColor: "white"
    property real intensity: 0
    property real beamLength: 3.4
    property real beamAngle: 14

    property Transform panTransform: null
    property Transform tiltTransform: null
    
    property bool beamReady: false
    readonly property matrix4x4 beamMatrix: beamTransform.worldMatrix

    // Boja snopa kakva stvarno izlazi: boja puta jačina
    readonly property color litColor: Qt.rgba(beamColor.r * intensity, beamColor.g * intensity,
                                              beamColor.b * intensity, 1)
    readonly property bool isLit: litColor.r + litColor.g + litColor.b > 0.01

    onPanChanged: if (panTransform) panTransform.rotationY = pan
    onTiltChanged: if (tiltTransform) tiltTransform.rotationX = tilt

    components: [
        SceneLoader 
        {
            id: loader
            source: fixture.source

            onStatusChanged: (status) => {
                if (status != SceneLoader.Ready) return

                // Nemaju svi modeli sve delove: par nema "arm", strobe nema ni "head"
                fixture.panTransform = loader.component("arm", SceneLoader.TransformComponent)
                fixture.tiltTransform = loader.component("head", SceneLoader.TransformComponent)

                // Odmah postavi trenutni pan i tilt
                if (fixture.panTransform)
                    fixture.panTransform.rotationY = fixture.pan
                if (fixture.tiltTransform)
                    fixture.tiltTransform.rotationX = fixture.tilt

                // Zakači snop za glavu, da prati svaki njen pokret
                if (fixture.hasBeam)
                {
                    var head = loader.entity("head")
                    beam.parent = head ? head : fixture
                    fixture.beamReady = true
                }
            }
        },
        Transform
        {
            translation: fixture.position
            rotationX: fixture.rotation.x
            rotationY: fixture.rotation.y
            rotationZ: fixture.rotation.z
        }
    ]
    
    // Snop: kupa koja se širi od sočiva ka podu
    Entity
    {
        id: beam
        enabled: fixture.beamReady && fixture.isLit   // uključuje se tek kad se model učita

        components: [
            ConeMesh
            {
                length: fixture.beamLength
                topRadius: 0.08
                bottomRadius: topRadius + length * Math.tan(fixture.beamAngle / 2 * Math.PI / 180)
                hasTopEndcap: false
                hasBottomEndcap: false
                slices: 48
                rings: 2
            },
            // Kupa ima centar na sredini, pa je spuštamo ispod sočiva
            Transform { id: beamTransform; translation: Qt.vector3d(0, -fixture.beamLength / 2 - 0.3, 0) },
            Material
            {
                parameters: [
                    Parameter { name: "beamColor"; value: fixture.litColor },
                    Parameter { name: "beamLength"; value: fixture.beamLength }
                ]

                effect: Effect
                {
                    techniques: Technique
                    {
                        // Crta se u posebnom prolazu, posle svega ostalog. Vidi visualizer.qml
                        filterKeys: FilterKey { name: "renderingStyle"; value: "beam" }

                        graphicsApiFilter
                        {
                            api: GraphicsApiFilter.OpenGL
                            profile: GraphicsApiFilter.CoreProfile
                            majorVersion: 3
                            minorVersion: 2
                        }

                        renderPasses: RenderPass
                        {
                            shaderProgram: ShaderProgram
                            {
                                vertexShaderCode: loadSource("qrc:/beam.vert")
                                fragmentShaderCode: loadSource("qrc:/beam.frag")
                            }

                            // Snop je svetlo: sabira se sa onim iza sebe i ništa ne zaklanja
                            renderStates: [
                                CullFace { mode: CullFace.NoCulling },
                                DepthTest { depthFunction: DepthTest.Less },
                                NoDepthMask { },
                                BlendEquation { blendFunction: BlendEquation.Add },
                                BlendEquationArguments
                                {
                                    sourceRgb: BlendEquationArguments.One
                                    destinationRgb: BlendEquationArguments.One
                                }
                            ]
                        }
                    }
                }
            }
        ]
    }
    Entity
    {
        enabled: fixture.source === ""

        components: [
            CuboidMesh { xExtent: 0.8; yExtent: 0.12; zExtent: 0.15 },
            PhongMaterial { diffuse: "#50545c" }
        ]
    }
    Entity
    {
        enabled: fixture.selected

        components: [
            CuboidMesh { xExtent: 0.6; yExtent: 0.7; zExtent: 0.6 },
            PhongAlphaMaterial { ambient: "#ffcc00"; diffuse: "#ffcc00"; alpha: 0.3 },
            Transform { translation: Qt.vector3d(0, -0.2, 0) }
        ]
    }
}