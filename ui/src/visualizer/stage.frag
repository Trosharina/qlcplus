#version 150

// Lit by the fixtures: every lit fixture is a spot light, with its own
// position, direction, color and beam angle

in vec3 worldPosition;
in vec3 worldNormal;

out vec4 fragColor;

// The color of the surface (from StageMaterial)
uniform vec3 diffuse;

// How bright the room is without the fixtures (the Ambient slider, 0-1)
uniform float ambientLight;

// The fixtures. Set by visualizer.qml, in the frame graph
const int MAX_LIGHTS = 32;
uniform int lightCount;
uniform vec3 lightPosition[MAX_LIGHTS];     // the lens, in meters
uniform vec3 lightDirection[MAX_LIGHTS];    // where the beam points (length 1)
uniform vec3 lightColor[MAX_LIGHTS];        // color * intensity
uniform float lightCone[MAX_LIGHTS];        // cosine of half the beam angle

void main()
{
    vec3 normal = normalize(worldNormal);
    vec3 color = diffuse * ambientLight;

    for (int i = 0; i < lightCount; i++)
    {
        vec3 toLight = lightPosition[i] - worldPosition;
        float distance = length(toLight);
        vec3 lightDir = toLight / distance;

        // Inside the beam? 1 in the middle, fading to 0 at the edge
        float angle = dot(-lightDir, lightDirection[i]);
        float spot = smoothstep(lightCone[i], mix(lightCone[i], 1.0, 0.25), angle);

        // Surfaces facing the light get more of it (both sides, for thin parts)
        float facing = abs(dot(normal, lightDir));

        // Light gets weaker with the distance
        float falloff = 1.0 / (1.0 + 0.04 * distance * distance);

        color += diffuse * lightColor[i] * (spot * facing * falloff * 3.0);
    }

    fragColor = vec4(color, 1.0);
}
