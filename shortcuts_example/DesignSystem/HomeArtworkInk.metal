#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float artworkTone(half4 pixel) {
    float3 rgb = float3(pixel.rgb) / max(float(pixel.a), 0.001f);
    return mix(dot(rgb, float3(0.21f, 0.72f, 0.07f)), min(rgb.r, min(rgb.g, rgb.b)), 0.12f);
}

// Match HomeArtworkInk.kt in physical pixels, preserving the original alpha at the edge.
[[ stitchable ]] half4 homeArtworkInk(float2 p, SwiftUI::Layer art, float4 bounds, half4 ink, float pixelSize) {
    float radius = clamp(min(bounds.z, bounds.w) * 0.017f, 1.65f * pixelSize, 10.0f * pixelSize);
    float2 dx = float2(0.53f * pixelSize, 0.0f);
    float2 dy = dx.yx;
    half4 center = (art.sample(p + dx) + art.sample(p - dx)
                  + art.sample(p + dy) + art.sample(p - dy)) * 0.25h;
    float alpha = float(art.sample(p).a);
    if (alpha <= 0.0f) return half4(0.0f);

    float shade = artworkTone(center);
    float rim = 0.0f;
    float detail = 0.0f;
    float2 offset = float2(radius, 0.0f);
    for (int i = 0; i < 8; ++i) {
        half4 neighbor = art.sample(p + offset);
        float weight = float(neighbor.a);
        rim = max(rim, 1.0f - weight);
        detail += (artworkTone(neighbor) - shade) * weight;
        offset = float2(offset.x - offset.y, offset.x + offset.y) * 0.70710678f;
    }
    float body = 1.0f - smoothstep(0.35f, 0.93f, shade);
    float crease = smoothstep(0.07f, 0.36f, detail) * smoothstep(0.64f, 0.80f, shade);
    float coverage = max(max(rim, crease), clamp(body + 0.12f * detail, 0.0f, 1.0f));
    return ink * half(coverage * alpha);
}
