// Vertical sky gradient, ported from the prototype's SkyGradient.fx.
// Drawn first into the lit target; pixels below the waterline are left
// for the water pass.

struct EffectsUniforms {
    sky_top: vec4<f32>,
    sky_mid: vec4<f32>,
    sky_bottom: vec4<f32>,
    ambient: vec4<f32>,  // linear rgb
    params0: vec4<f32>,  // x=time, y=water_screen_v, z=horizon_screen_v, w=camera_x_screen_px
    params1: vec4<f32>,  // x=aurora_visibility, y=aurora_strength, z=res_w, w=res_h
    params2: vec4<f32>,  // x=reflection_strength, y=water_opacity
}

@group(0) @binding(0)
var<uniform> env: EffectsUniforms;

struct VertexOutput {
    @builtin(position) clip_position: vec4<f32>,
    @location(0) uv: vec2<f32>,
}

@vertex
fn vs_main(@builtin(vertex_index) index: u32) -> VertexOutput {
    let corner = vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u));
    var out: VertexOutput;
    out.clip_position = vec4<f32>(corner * 2.0 - vec2<f32>(1.0, 1.0), 0.0, 1.0);
    out.uv = vec2<f32>(corner.x, 1.0 - corner.y);
    return out;
}

fn srgb_to_linear(color: vec3<f32>) -> vec3<f32> {
    return pow(color, vec3<f32>(2.2));
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let v = saturate(in.uv.y);
    let water_v = env.params0.y;
    let mid = env.params0.z;

    if (v > water_v + 0.002) {
        discard;
    }

    var color: vec3<f32>;
    if (v <= mid) {
        let t = v / max(mid, 1.0e-4);
        color = mix(env.sky_top.rgb, env.sky_mid.rgb, t);
    } else {
        let t = (v - mid) / max(1.0 - mid, 1.0e-4);
        color = mix(env.sky_mid.rgb, env.sky_bottom.rgb, t);
    }

    // The sky bypasses the lightmap, so apply the global light here like
    // the prototype did.
    // color = vec3<f32>(0.0, 0.0, 0.0);
    return vec4<f32>(srgb_to_linear(color) * env.ambient.rgb, 1.0);
}
