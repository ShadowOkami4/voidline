#version 440
// Liquid glass: a rounded slab that bends what is behind it.
// Near the rim the slab curves, so the background is pulled in from
// outside the card (sampled `pad` px around it), split slightly by colour,
// and a light catches the rim from the direction of `light`. Compile with
//   qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o liquidglass.frag.qsb liquidglass.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 dims;        // the card, in px
    float radius;     // its corners
    float pad;        // px of background around the card in `source`
    float bezel;      // how far in from the rim the glass curves
    float strength;   // how far (px) the rim pulls the background in
    float aberration; // colour split at the rim (0..1)
    float frost;      // a little blur, in px
    vec2 light;       // direction the light comes from (unit vector)
    vec4 tint;        // colour laid over, alpha = how much
};
layout(binding = 1) uniform sampler2D source;

float sdRoundRect(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 grab(vec2 px) {
    vec2 full = dims + 2.0 * pad;
    vec2 uv = clamp(px / full, vec2(0.0), vec2(1.0));
    vec2 f = vec2(frost) / full;
    vec3 c = texture(source, uv).rgb * 0.4;
    c += texture(source, uv + vec2(f.x, 0.0)).rgb * 0.15;
    c += texture(source, uv - vec2(f.x, 0.0)).rgb * 0.15;
    c += texture(source, uv + vec2(0.0, f.y)).rgb * 0.15;
    c += texture(source, uv - vec2(0.0, f.y)).rgb * 0.15;
    return c;
}

void main() {
    vec2 half_ = dims * 0.5;
    vec2 p = qt_TexCoord0 * dims - half_;
    float r = min(radius, min(half_.x, half_.y));
    float d = sdRoundRect(p, half_, r);
    float aa = clamp(0.5 - d, 0.0, 1.0);
    if (aa <= 0.0) { fragColor = vec4(0.0); return; }

    // Which way the rim faces here.
    const float e = 1.0;
    vec2 n = vec2(sdRoundRect(p + vec2(e, 0.0), half_, r) - sdRoundRect(p - vec2(e, 0.0), half_, r),
                  sdRoundRect(p + vec2(0.0, e), half_, r) - sdRoundRect(p - vec2(0.0, e), half_, r));
    n = n / max(length(n), 1e-4);

    // 0 in the flat middle, 1 at the rim.
    float inside = -d;
    float t = clamp(1.0 - inside / max(bezel, 1.0), 0.0, 1.0);
    float curve = t * t * (3.0 - 2.0 * t);
    float bend = curve * curve * strength;

    vec2 at = p + half_ + pad;
    vec2 off = n * bend;
    vec3 col;
    col.r = grab(at + off * (1.0 + aberration)).r;
    col.g = grab(at + off).g;
    col.b = grab(at + off * (1.0 - aberration)).b;

    // A clear slab is a touch brighter than what is behind it.
    col = col * 1.04 + 0.015;
    col = mix(col, tint.rgb, tint.a);

    // The light: a thin bright line on the rim facing it, a softer glow
    // in the curve, and a faint echo on the far side.
    float rim = 1.0 - smoothstep(0.0, 2.2, inside);
    float facing = max(dot(n, light), 0.0);
    float away = max(dot(n, -light), 0.0);
    float spec = pow(facing, 2.5) * (rim * 0.75 + curve * curve * 0.22) + pow(away, 3.0) * rim * 0.28;
    col += vec3(spec);

    fragColor = vec4(col, 1.0) * aa * qt_Opacity;
}
