#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float artworkTone(half4 pixel) {
    return dot(pixel.rgb, half3(.21, .72, .07)) / max(float(pixel.a), .001f);
}

// Mirrors the Android home artwork effect. Work on the image layer alone so
// transparent cutouts expose the selected tile color, including inside the icon.
[[ stitchable ]] half4 homeArtworkInk(float2 p, SwiftUI::Layer art, float4 bounds, half4 ink) {
    float radius = clamp(min(bounds.z, bounds.w) * .012f, .5f, 6.f);
    half4 center = art.sample(p);
    float shade = artworkTone(center);
    float fill = 1.f - smoothstep(.54f, .58f, shade);
    float edge = 0.f;
    float gap = 0.f;
    for (int i = 0; i < 4; ++i) {
        float2 offset = i < 2 ? float2(i == 0 ? radius : -radius, 0.f)
                              : float2(0.f, i == 2 ? radius : -radius);
        half4 neighbor = art.sample(p + offset);
        float other = artworkTone(neighbor);
        edge = max(edge, max(1.f - smoothstep(.15f, .65f, float(neighbor.a)),
                             smoothstep(.065f, .13f, other - shade)));
        gap = max(gap, float(neighbor.a) * smoothstep(.065f, .13f, shade - other));
    }
    return ink * half(mix(edge, 1.f - gap, fill) * center.a);
}
