// Aurora colorize pass, ported from the prototype's AurorasImage.fx.
// Zoom-blurs the aurora band buffer into glowing curtains, adds a
// cell-noise starfield, and blends the result additively over the sky.

struct EffectsUniforms {
    sky_top: vec4<f32>,
    sky_mid: vec4<f32>,
    sky_bottom: vec4<f32>,
    ambient: vec4<f32>,  // linear rgb
    params0: vec4<f32>,  // x=time, y=water_screen_v, z=horizon_screen_v, w=camera_x_screen_px
    params1: vec4<f32>,  // x=aurora_visibility, y=aurora_strength, z=res_w, w=res_h
    params2: vec4<f32>,  // x=reflection_strength, y=water_opacity
    params3: vec4<f32>,  // x=pixelize_enabled, y=pixelize_virtual_height
}

@group(0) @binding(0)
var<uniform> env: EffectsUniforms;

@group(1) @binding(0)
var t_bands: texture_2d<f32>;
@group(1) @binding(1)
var s_bands: sampler;

// Optional constant-resolution pixelization: snap a uv to the center of its
// virtual-pixel cell so the effect renders at a fixed resolution regardless of
// window size. params3.x = enabled, params3.y = vertical virtual-pixel count.
fn pixelize_uv(uv: vec2<f32>) -> vec2<f32> {
    if (env.params3.x < 0.5) {
        return uv;
    }
    let res = max(env.params1.zw, vec2<f32>(1.0, 1.0));
    let virtual_height = max(env.params3.y, 1.0);
    let cell = max(res.y / virtual_height, 1.0);
    let frag = uv * res;
    let snapped = (floor(frag / cell) + 0.5) * cell;
    return snapped / res;
}

// Curtain color pairs from the prototype's AuroraScene.
const C11: vec3<f32> = vec3<f32>(0.1825, 0.9325, 0.68);
const C12: vec3<f32> = vec3<f32>(0.2425, 0.495, 0.4025);
const C21: vec3<f32> = vec3<f32>(0.7275, 0.1625, 0.7725);
const C22: vec3<f32> = vec3<f32>(0.275, 1.0, 0.395);
const C31: vec3<f32> = vec3<f32>(0.7575, 0.1375, 0.7775);
const C32: vec3<f32> = vec3<f32>(0.225, 0.825, 0.3125);

const HASHSCALE3: vec3<f32> = vec3<f32>(0.1031, 0.1030, 0.0973);
const UVSCALE: f32 = 100.0;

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

fn zoom_blur(uv: vec2<f32>, res: vec2<f32>, center: vec2<f32>, strength: f32, samples: i32) -> vec3<f32> {
    var col = vec3<f32>(0.0);
    let dir = uv - center;

    for (var i = 0; i < 30; i = i + 1) {
        if (i < samples) {
            let t = f32(i) / f32(samples - 1);
            let offset = dir * t * strength / res;
            col = col + textureSampleLevel(t_bands, s_bands, uv + offset, 0.0).rgb;
        }
    }
    return col / f32(samples);
}

fn hash2d(p: vec2<f32>) -> vec2<f32> {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * HASHSCALE3);
    p3 = p3 + dot(p3, p3.yzx + 19.19);
    return fract(vec2<f32>(p3.x + p3.y, p3.y + p3.z) * vec2<f32>(p3.z, p3.y));
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let uv = pixelize_uv(in.uv);
    let res = env.params1.zw;
    let visibility = env.params1.x;
    let water_v = env.params0.y;

    if (uv.y > water_v) {
        discard;
    }

    // Three zoom-blur layers smear the bands into vertical curtains.
    let z1 = zoom_blur(uv, res, vec2<f32>(0.5, 1.9), 40.0, 20);
    let z2 = zoom_blur(uv, res, vec2<f32>(0.5, 2.0), 60.0, 30);
    let z3 = zoom_blur(uv + vec2<f32>(0.0, -0.03), res, vec2<f32>(0.5, 2.0), 10.0, 30);

    var cb1 = mix(C11, z1, 1.9);
    cb1 = smoothstep(vec3<f32>(0.0), vec3<f32>(1.4), cb1 * 0.4);
    cb1 = mix(cb1, C12, cb1);

    var cb2 = mix(C21, z2, 1.3);
    cb2 = smoothstep(vec3<f32>(0.0), vec3<f32>(1.2), cb2 * 0.5);
    cb2 = mix(cb2, C22, cb2);

    var cb3 = mix(C31, z3, 1.3);
    cb3 = smoothstep(vec3<f32>(0.0), vec3<f32>(1.2), cb3 * 0.3);
    cb3 = mix(cb3, C32, cb3);

    let curtains = cb1 + cb2 + cb3;

    // Cell-noise starfield.
    var stars = vec3<f32>(0.0);
    let screen_ratio = vec2<f32>(res.x / res.y, 1.0);

    for (var i = 0; i < 8; i = i + 1) {
        let sc_uv = uv * screen_ratio * (UVSCALE + f32(i));
        let cell = floor(sc_uv + f32(i * 1199));
        let h = (hash2d(cell) * 2.0 - 1.0) * 2.0;
        let mag = 1.0 - length(h);

        let g = fract(sc_uv) - 0.5;
        let r = clamp(mag - 0.5, 0.0, 1.0);

        var grad = length(g - h) / r;
        grad = clamp(1.0 - grad, 0.0, 1.0);
        grad = grad * grad;

        stars = stars + vec3<f32>(grad);
    }

    stars = mix(vec3<f32>(0.227, 0.373, 0.714), stars, uv.y / 3.0 + 0.4);
    stars = mix(vec3<f32>(0.0), stars, uv.y + 0.2);
    let star_col = stars * visibility;

    let emissive = tanh(curtains + star_col);

    // Premultiplied for the additive blend over the sky.
    return vec4<f32>(emissive * visibility, 0.0);
}
