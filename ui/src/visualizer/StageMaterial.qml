import Qt3D.Core
import Qt3D.Render

/* A surface lit by the fixtures (see stage.frag). It has the same
   properties as PhongMaterial, so one can replace the other, but only
   "diffuse" (the color of the surface) is used */
Material
{
    id: material

    property color diffuse: "#808080"
    property color ambient: "black"     // not used, kept to match PhongMaterial
    property color specular: "black"    // not used
    property real shininess: 0          // not used

    parameters: [
        Parameter { name: "diffuse"; value: Qt.vector3d(material.diffuse.r, material.diffuse.g, material.diffuse.b) }
    ]

    effect: Effect
    {
        techniques: Technique
        {
            // Drawn in the first pass, with the other solid objects
            filterKeys: FilterKey { name: "renderingStyle"; value: "forward" }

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
                    vertexShaderCode: loadSource("qrc:/stage.vert")
                    fragmentShaderCode: loadSource("qrc:/stage.frag")
                }
            }
        }
    }
}
