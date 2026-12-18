#version 150

in vec3 viewNormal;
in vec3 viewPosition;
in float axisPosition;

out vec4 fragColor;

uniform vec3 beamColor;
uniform float beamLength;

void main()
{
    float facing = abs(dot(normalize(viewNormal), normalize(-viewPosition)));
    float edge = facing * facing;

    float falloff = clamp(axisPosition / beamLength + 0.5, 0.0, 1.0);

    fragColor = vec4(beamColor * edge * falloff * 0.45, 1.0);
}