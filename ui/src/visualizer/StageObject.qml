import QtQuick
import Qt3D.Core
import Qt3D.Render
import Qt3D.Extras

/* A stage object that is not a fixture: band members, risers, stands, trusses...
   The kind is taken from the "resource" text, which is saved in the project:
     visualizer/singer, visualizer/guitarist ... -> built here from basic shapes
     any .obj file (e.g. generic/cube.obj)       -> model from the Meshes folder
   The origin is at the bottom of the object (feet, floor of the riser...),
   except for the truss, where it is in the middle.
   All sizes are in meters. The front of the object (where the band members
   look) is +Z, towards the audience. */
Entity
{
    id: stageObject

    property int objectId: -1
    property string resource
    property url meshDirectory
    property vector3d position
    property vector3d rotation
    property bool selected: false

    // Moving and rotating use the same code as fixtures
    readonly property bool isObject: true

    readonly property bool isMesh: resource.endsWith(".obj")
    readonly property bool isTruss: resource === "visualizer/truss"
    readonly property bool isRiser: resource === "visualizer/riser"
    readonly property bool isMicStand: resource === "visualizer/micstand" || resource === "visualizer/stand"
    readonly property bool isSpeakerStand: resource === "visualizer/speakerstand"
    readonly property bool isDrummer: resource === "visualizer/drummer"
    readonly property bool isStanding: ["visualizer/singer", "visualizer/guitarist", "visualizer/bassist",
                                        "visualizer/keyboardist", "visualizer/person"].indexOf(resource) >= 0

    /* Per kind: where to click (center height and reach), the length of long
       objects (picked along their whole length) and the selection box size */
    readonly property var info:
    {
        if (isTruss)        return { pickHeight: 0,   pickRadius: 0.5,  pickLength: 8, size: Qt.vector3d(8.1, 0.4, 0.4) }
        if (isRiser)        return { pickHeight: 0.2, pickRadius: 1.0,  pickLength: 0, size: Qt.vector3d(2.1, 0.5, 1.1) }
        if (isMicStand)     return { pickHeight: 0.8, pickRadius: 0.4,  pickLength: 0, size: Qt.vector3d(0.6, 1.7, 0.6) }
        if (isSpeakerStand) return { pickHeight: 1.3, pickRadius: 0.5,  pickLength: 0, size: Qt.vector3d(1.1, 2.3, 1.1) }
        if (isDrummer)      return { pickHeight: 0.7, pickRadius: 0.9,  pickLength: 0, size: Qt.vector3d(1.9, 1.6, 1.8) }
        if (resource === "visualizer/keyboardist")
                            return { pickHeight: 0.9, pickRadius: 0.7,  pickLength: 0, size: Qt.vector3d(1.4, 1.9, 1.0) }
        if (isStanding)     return { pickHeight: 0.9, pickRadius: 0.55, pickLength: 0, size: Qt.vector3d(0.9, 1.9, 1.0) }
        return                     { pickHeight: 0.5, pickRadius: 1.0,  pickLength: 0, size: Qt.vector3d(1, 1, 1) }
    }
    readonly property real pickHeight: info.pickHeight
    readonly property real pickRadius: info.pickRadius
    readonly property real pickLength: info.pickLength

    components: [
        Transform
        {
            translation: stageObject.position
            rotationX: stageObject.rotation.x
            rotationY: stageObject.rotation.y
            rotationZ: stageObject.rotation.z
        }
    ]

    /* ===================== Building blocks ===================== */

    // Materials, as small types of our own: PersonMaterial {} is the whole StageMaterial below
    component PersonMaterial: StageMaterial { ambient: "#30343a"; diffuse: "#7d8796"; specular: "black" }
    component MetalMaterial: StageMaterial { ambient: "#202226"; diffuse: "#8a8f98"; shininess: 60 }
    component BlackMaterial: StageMaterial { ambient: "#0c0c0e"; diffuse: "#1c1d21"; specular: "#303030" }
    component BrassMaterial: StageMaterial { ambient: "#3a3010"; diffuse: "#b8a05a"; shininess: 80 }

    // One part: a shape, a material, a position and a rotation
    component Part: Entity
    {
        property GeometryRenderer shape
        property Material material
        property vector3d at
        property real rx: 0
        property real ry: 0
        property real rz: 0

        // A list can hold new objects or names of existing ones, but not both,
        // so the Transform gets an id and goes in the list by name
        Transform { id: partTransform; translation: at; rotationX: rx; rotationY: ry; rotationZ: rz }
        components: [ shape, material, partTransform ]
    }

    // A person, 1.8 m tall, standing or sitting (on a stool 50 cm high)
    component Body: Entity
    {
        property bool seated: false
        readonly property real hip: seated ? 0.55 : 0.85

        // legs: standing straight, or thighs forward and shins down
        Part { shape: CylinderMesh { radius: 0.07; length: 0.85 }
               material: PersonMaterial {}
               at: Qt.vector3d(-0.1, 0.425, 0); enabled: !seated }
        Part { shape: CylinderMesh { radius: 0.07; length: 0.85 }
               material: PersonMaterial {}
               at: Qt.vector3d(0.1, 0.425, 0); enabled: !seated }
        Part { shape: CylinderMesh { radius: 0.07; length: 0.45 }
               material: PersonMaterial {}
               at: Qt.vector3d(-0.1, 0.55, 0.2); rx: 90; enabled: seated }
        Part { shape: CylinderMesh { radius: 0.07; length: 0.45 }
               material: PersonMaterial {}
               at: Qt.vector3d(0.1, 0.55, 0.2); rx: 90; enabled: seated }
        Part { shape: CylinderMesh { radius: 0.06; length: 0.55 }
               material: PersonMaterial {}
               at: Qt.vector3d(-0.1, 0.275, 0.42); enabled: seated }
        Part { shape: CylinderMesh { radius: 0.06; length: 0.55 }
               material: PersonMaterial {}
               at: Qt.vector3d(0.1, 0.275, 0.42); enabled: seated }

        // torso, arms, head
        Part { shape: CuboidMesh { xExtent: 0.4; yExtent: 0.6; zExtent: 0.22 }
               material: PersonMaterial {}
               at: Qt.vector3d(0, hip + 0.3, 0) }
        Part { shape: CylinderMesh { radius: 0.05; length: 0.6 }
               material: PersonMaterial {}
               at: Qt.vector3d(-0.26, hip + 0.3, 0.12); rx: 30 }
        Part { shape: CylinderMesh { radius: 0.05; length: 0.6 }
               material: PersonMaterial {}
               at: Qt.vector3d(0.26, hip + 0.3, 0.12); rx: 30 }
        Part { shape: SphereMesh { radius: 0.12 }
               material: PersonMaterial {}
               at: Qt.vector3d(0, hip + 0.77, 0) }
    }

    // Microphone on a stand: round base, pole and a mic pointing back
    component MicStand: Entity
    {
        Part { shape: CylinderMesh { radius: 0.22; length: 0.02 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 0.01, 0) }
        Part { shape: CylinderMesh { radius: 0.012; length: 1.45 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 0.725, 0) }
        Part { shape: CylinderMesh { radius: 0.022; length: 0.18 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 1.48, -0.06); rx: 60 }
    }

    // A guitar or a bass, held in front of the body
    component Guitar: Entity
    {
        property real neckLength: 0.55
        property Material bodyMaterial

        Part { shape: CylinderMesh { radius: 0.18; length: 0.07 }
               material: bodyMaterial
               at: Qt.vector3d(0.05, 1.0, 0.18); rx: 90 }
        Part { shape: CuboidMesh { xExtent: neckLength; yExtent: 0.05; zExtent: 0.03 }
               material: BlackMaterial {}
               at: Qt.vector3d(-0.1 - neckLength / 2, 1.08, 0.2); rz: 18 }
    }

    /* ===================== Objects ===================== */

    /* Truss: 8 m, made of four 2 m pieces (the same as the helper truss) */
    NodeInstantiator
    {
        active: stageObject.isTruss
        model: 4
        delegate: Entity
        {
            components: [
                Mesh { source: stageObject.meshDirectory + "stage/truss_square_2m.obj" },
                MetalMaterial {},
                Transform { translation: Qt.vector3d(-3 + index * 2, 0, 0); rotationY: 90 }
            ]
        }
    }

    /* Any other model from a file */
    Entity
    {
        enabled: stageObject.isMesh
        components: [
            Mesh { source: stageObject.isMesh ? stageObject.meshDirectory + stageObject.resource : "" },
            MetalMaterial {}
        ]
    }

    /* Standing band members */
    Body { enabled: stageObject.isStanding }

    /* Singer: a mic stand in front */
    MicStand
    {
        enabled: stageObject.resource === "visualizer/singer"
        components: [ Transform { translation: Qt.vector3d(0, 0, 0.4) } ]
    }

    /* Guitarist and bassist */
    Guitar
    {
        enabled: stageObject.resource === "visualizer/guitarist"
        bodyMaterial: StageMaterial { ambient: "#301008"; diffuse: "#9a3a24"; shininess: 50 }
    }
    Guitar
    {
        enabled: stageObject.resource === "visualizer/bassist"
        neckLength: 0.75
        bodyMaterial: StageMaterial { ambient: "#101418"; diffuse: "#2c3440"; shininess: 50 }
    }

    /* Keyboardist: a keyboard on a stand in front */
    Entity
    {
        enabled: stageObject.resource === "visualizer/keyboardist"

        Part { shape: CuboidMesh { xExtent: 1.2; yExtent: 0.07; zExtent: 0.34 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 0.95, 0.42) }
        Part { shape: CuboidMesh { xExtent: 1.1; yExtent: 0.01; zExtent: 0.14 }
               material: StageMaterial { ambient: "#606060"; diffuse: "#e8e8e8" }
               at: Qt.vector3d(0, 0.99, 0.5) }
        Part { shape: CylinderMesh { radius: 0.02; length: 0.92 }
               material: MetalMaterial {}
               at: Qt.vector3d(-0.45, 0.46, 0.42) }
        Part { shape: CylinderMesh { radius: 0.02; length: 0.92 }
               material: MetalMaterial {}
               at: Qt.vector3d(0.45, 0.46, 0.42) }
    }

    /* Drummer: sitting on a stool, behind the drum kit */
    Entity
    {
        enabled: stageObject.isDrummer

        Body { seated: true; components: [ Transform { translation: Qt.vector3d(0, 0, -0.35) } ] }

        // stool
        Part { shape: CylinderMesh { radius: 0.18; length: 0.5 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 0.25, -0.35) }
        // kick drum, lying on its side
        Part { shape: CylinderMesh { radius: 0.28; length: 0.4 }
               material: StageMaterial { ambient: "#2a0a10"; diffuse: "#7a1f2b"; shininess: 40 }
               at: Qt.vector3d(0, 0.28, 0.45); rx: 90 }
        // snare and two toms
        Part { shape: CylinderMesh { radius: 0.18; length: 0.15 }
               material: StageMaterial { ambient: "#2a0a10"; diffuse: "#7a1f2b"; shininess: 40 }
               at: Qt.vector3d(-0.35, 0.65, 0.15) }
        Part { shape: CylinderMesh { radius: 0.14; length: 0.2 }
               material: StageMaterial { ambient: "#2a0a10"; diffuse: "#7a1f2b"; shininess: 40 }
               at: Qt.vector3d(-0.15, 0.82, 0.45); rx: 20 }
        Part { shape: CylinderMesh { radius: 0.2; length: 0.4 }
               material: StageMaterial { ambient: "#2a0a10"; diffuse: "#7a1f2b"; shininess: 40 }
               at: Qt.vector3d(0.45, 0.4, 0.15) }
        // hi-hat and two cymbals, on thin stands
        Part { shape: CylinderMesh { radius: 0.17; length: 0.02 }
               material: BrassMaterial {}
               at: Qt.vector3d(-0.6, 0.85, 0.05) }
        Part { shape: CylinderMesh { radius: 0.015; length: 0.85 }
               material: MetalMaterial {}
               at: Qt.vector3d(-0.6, 0.425, 0.05) }
        Part { shape: CylinderMesh { radius: 0.22; length: 0.02 }
               material: BrassMaterial {}
               at: Qt.vector3d(-0.55, 1.25, 0.55); rx: 15 }
        Part { shape: CylinderMesh { radius: 0.015; length: 1.25 }
               material: MetalMaterial {}
               at: Qt.vector3d(-0.55, 0.625, 0.55) }
        Part { shape: CylinderMesh { radius: 0.25; length: 0.02 }
               material: BrassMaterial {}
               at: Qt.vector3d(0.6, 1.2, 0.5); rx: 15 }
        Part { shape: CylinderMesh { radius: 0.015; length: 1.2 }
               material: MetalMaterial {}
               at: Qt.vector3d(0.6, 0.6, 0.5) }
    }

    /* Riser (stage segment): 2 x 1 m, 40 cm high */
    Part
    {
        enabled: stageObject.isRiser
        shape: CuboidMesh { xExtent: 2; yExtent: 0.4; zExtent: 1 }
        material: StageMaterial { ambient: "#141417"; diffuse: "#2e2f35"; specular: "#202020" }
        at: Qt.vector3d(0, 0.2, 0)
    }

    /* Microphone stand, on its own */
    MicStand { enabled: stageObject.isMicStand }

    /* Speaker on a tripod stand */
    Entity
    {
        enabled: stageObject.isSpeakerStand

        // three legs, 120 degrees apart
        NodeInstantiator
        {
            model: 3
            delegate: Entity
            {
                components: [ Transform { rotationY: index * 120 } ]
                Part { shape: CylinderMesh { radius: 0.015; length: 0.75 }
                       material: BlackMaterial {}
                       at: Qt.vector3d(0.25, 0.3, 0); rz: 55 }
            }
        }
        Part { shape: CylinderMesh { radius: 0.02; length: 1.6 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 0.8, 0) }
        Part { shape: CuboidMesh { xExtent: 0.38; yExtent: 0.6; zExtent: 0.32 }
               material: BlackMaterial {}
               at: Qt.vector3d(0, 1.9, 0) }
        // the woofer, on the front
        Part { shape: CylinderMesh { radius: 0.14; length: 0.01 }
               material: StageMaterial { ambient: "#050505"; diffuse: "#0a0a0a"; specular: "#404040" }
               at: Qt.vector3d(0, 1.82, 0.165); rx: 90 }
    }

    /* Selection mark */
    Part
    {
        enabled: stageObject.selected
        shape: CuboidMesh
        {
            xExtent: stageObject.info.size.x
            yExtent: stageObject.info.size.y
            zExtent: stageObject.info.size.z
        }
        material: PhongAlphaMaterial { ambient: "#ffcc00"; diffuse: "#ffcc00"; alpha: 0.25 }
        at: Qt.vector3d(0, stageObject.isTruss ? 0 : stageObject.info.size.y / 2, 0)
    }
}
