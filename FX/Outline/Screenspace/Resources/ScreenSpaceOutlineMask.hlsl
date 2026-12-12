#ifndef UNITY_COMMON_SCREEN_SPACE_OUTLINE_MASK_INCLUDED
#define UNITY_COMMON_SCREEN_SPACE_OUTLINE_MASK_INCLUDED

// What a fragment writes into the screen space outline's silhouette mask (see ScreenSpaceOutlineFeature).
//
// Shared by the feature's own mask shader and by any shader that draws its own silhouette: a shader whose
// vertex function moves its vertices (wobble, wind, any displacement) adds a pass tagged
//
//     Tags { "LightMode" = "ScreenSpaceOutlineMask" }
//
// with ZTest Always, ZWrite Off and Cull Off, runs the SAME displacement in its vertex function, and returns
// OutlineMaskFragment from its fragment function. The feature draws that pass instead of its shared material,
// so the silhouette follows the geometry the camera actually sees. URP never draws a pass with that LightMode
// by itself, so adding one costs nothing outside the mask.
//
// Include this after URP's Core.hlsl. The per-object values are GLOBALS the feature sets between draws, not
// material properties, so they stay out of the UnityPerMaterial cbuffer and don't affect SRP Batcher
// compatibility.

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "ScreenSpaceOutlineCommon.hlsl"

float4  _OutlineColor;
// x = width (pixels, or world units in world mode), y = 1 when the depth test is on,
// z = 1 in world-space width mode, w = the feature's Max Width in pixels
float4  _OutlineParams;
float   _OutlineDepthBias;

// Distance in front of the camera of a world-space position - what OutlineMaskFragment wants as eyeDepth.
// View space looks down -z.
float OutlineEyeDepth(float3 positionWS)
{
    return -TransformWorldToView(positionWS).z;
}

// RGB = the object's outline color, A = its width in PIXELS / the feature's Max Width (A > 0 is what "covered"
// means). Discards fragments that are hidden behind the scene when the object's occlusion is VisibleOnly.
half4 OutlineMaskFragment(float4 positionCS, float eyeDepth)
{
    if (_OutlineParams.y > 0.5)
    {
        // Behind the scene means this part of the object is hidden, so it contributes no silhouette. The bias
        // absorbs the exact-equality case: for a visible opaque object the mask rasterizes the very same
        // triangles that wrote the depth buffer.
        if (eyeDepth > OutlineSceneEyeDepth(positionCS.xy) + _OutlineDepthBias) discard;
    }

    float width = _OutlineParams.x;
    if (_OutlineParams.z > 0.5) width *= OutlinePixelsPerWorldUnit(eyeDepth);

    // Clamped by Max Width because that is what bounds the resolve kernel - a width the kernel can't reach
    // would just be a lie.
    return half4(_OutlineColor.rgb, saturate(width / max(_OutlineParams.w, 1e-4)));
}

#endif
