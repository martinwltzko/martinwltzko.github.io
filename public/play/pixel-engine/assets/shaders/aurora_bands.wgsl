// Aurora band generator, ported from the prototype's Auroras.fx
// (itself based on https://www.shadertoy.com/view/XcffRj).
// Renders simplex-fbm "curtains" into a small offscreen buffer that the
// aurora image pass blurs and colorizes.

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

// ---- simplex noise (Ashima/IQ style, as in the prototype) ----

fn mod289_v3(x: vec3<f32>) -> vec3<f32> {
    return x - floor(x / 289.0) * 289.0;
}

fn mod289_v4(x: vec4<f32>) -> vec4<f32> {
    return x - floor(x / 289.0) * 289.0;
}

fn permute(x: vec4<f32>) -> vec4<f32> {
    return mod289_v4((x * 34.0 + 1.0) * x);
}

fn taylor_inv_sqrt(r: vec4<f32>) -> vec4<f32> {
    return 1.79284291400159 - 0.85373472095314 * r;
}

const C: vec2<f32> = vec2<f32>(1.0 / 6.0, 1.0 / 3.0);
const D: vec4<f32> = vec4<f32>(0.0, 0.5, 1.0, 2.0);

fn simplex_noise_3d(v: vec3<f32>) -> f32 {
    var i = floor(v + dot(v, C.yyy));
    let x0 = v - i + dot(i, C.xxx);

    let g = step(x0.yzx, x0.xyz);
    let l = 1.0 - g;
    let i1 = min(g, l.zxy);
    let i2 = max(g, l.zxy);

    let x1 = x0 - i1 + C.xxx;
    let x2 = x0 - i2 + 2.0 * C.xxx;
    let x3 = x0 - 1.0 + 3.0 * C.xxx;

    i = mod289_v3(i);
    let p = permute(
        permute(
            permute(i.z + vec4<f32>(0.0, i1.z, i2.z, 1.0))
                + i.y + vec4<f32>(0.0, i1.y, i2.y, 1.0))
            + i.x + vec4<f32>(0.0, i1.x, i2.x, 1.0));

    let n_ = 1.0 / 7.0;
    let ns = n_ * D.wyz - D.xzx;

    let j = p - 49.0 * floor(p * ns.z * ns.z);
    let x_ = floor(j * ns.z);
    let y_ = floor(j - 7.0 * x_);

    let x = x_ * ns.x + ns.yyyy;
    let y = y_ * ns.x + ns.yyyy;
    let h = 1.0 - abs(x) - abs(y);

    let b0 = vec4<f32>(x.xy, y.xy);
    let b1 = vec4<f32>(x.zw, y.zw);

    let s0 = floor(b0) * 2.0 + 1.0;
    let s1 = floor(b1) * 2.0 + 1.0;
    let sh = -step(h, vec4<f32>(0.0));

    let a0 = b0.xzyw + s0.xzyw * sh.xxyy;
    let a1 = b1.xzyw + s1.xzyw * sh.zzww;

    var p0 = vec3<f32>(a0.xy, h.x);
    var p1 = vec3<f32>(a0.zw, h.y);
    var p2 = vec3<f32>(a1.xy, h.z);
    var p3 = vec3<f32>(a1.zw, h.w);

    let norm = taylor_inv_sqrt(vec4<f32>(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
    p0 = p0 * norm.x;
    p1 = p1 * norm.y;
    p2 = p2 * norm.z;
    p3 = p3 * norm.w;

    var m = max(0.6 - vec4<f32>(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), vec4<f32>(0.0));
    m = m * m;
    return 42.0 * dot(m * m, vec4<f32>(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

fn fbm_3d(p: vec3<f32>, iterations: i32) -> f32 {
    var x = p;
    var v = 0.0;
    var a = 0.5;
    let shift = vec3<f32>(100.0);

    for (var i = 0; i < 10; i = i + 1) {
        if (i < iterations) {
            v = v + a * simplex_noise_3d(x);
            x = x * 2.0 + shift;
            a = a * 0.5;
        }
    }
    return v;
}

fn colorize(t_in: f32) -> f32 {
    let t = saturate(t_in);
    if (t < 0.5) {
        return t * 2.0;
    }
    return 1.0 - (t - 0.5) * 2.0;
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let res = env.params1.zw;
    let strength = env.params1.y;

    // Match the prototype: y up, centered, aspect-corrected.
    let frag = vec2<f32>(in.uv.x, 1.0 - in.uv.y) * res;
    let p = (frag * 2.0 - res) / res.y;

    let base = vec3<f32>(p.x, p.y, env.params0.x * 0.02);
    let freq = 1.5;
    let band = fbm_3d(base * freq, 10) + 0.5;

    let gray = colorize(band);
    let curve = smoothstep(vec3<f32>(0.8), vec3<f32>(1.1), vec3<f32>(gray));
    // mix with a negative factor brightens the curtains towards the top,
    // exactly like the prototype's lerp.
    let graded = mix(curve, vec3<f32>(0.0), -p.y * 1.3);

    return vec4<f32>(graded * strength, 1.0);
}
