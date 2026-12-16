// Stylized raster cumulus clouds built as a continuous density field.
//
// A low-frequency coherent field supplies the connected cloud mass, cellular
// noise supplies packed cauliflower billows, and a finer signal erodes only the
// silhouette. A height profile keeps broad, slightly ragged bases in the lower
// sky while allowing dense regions to rise into irregular towers. Lighting is
// estimated from density toward the upper-left and quantized to exactly three
// colors: highlight, mid-tone, and shadow.
//
// params2.z is continuous coverage in [0, 1]. The field scrolls right-to-left.

struct EffectsUniforms {
    sky_top: vec4<f32>,
    sky_mid: vec4<f32>,
    sky_bottom: vec4<f32>,
    ambient: vec4<f32>,  // linear rgb
    params0: vec4<f32>,  // x=time, y=water_screen_v, z=horizon_screen_v, w=camera_x_screen_px
    params1: vec4<f32>,  // x=aurora_visibility, y=aurora_strength, z=res_w, w=res_h
    params2: vec4<f32>,  // x=reflection_strength, y=water_opacity, z=cloud_coverage, w=cloud_visibility
    params3: vec4<f32>,  // x=pixelize_enabled, y=pixelize_virtual_height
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

fn pixelize_uv(uv: vec2<f32>) -> vec2<f32> {
    if (env.params3.x < 0.5) {
        return uv;
    }
    let res = max(env.params1.zw, vec2<f32>(1.0, 1.0));
    let virtual_height = max(env.params3.y, 1.0);
    let cell = max(res.y / virtual_height, 1.0);
    let frag = uv * res;
    return (floor(frag / cell) + 0.5) * cell / res;
}

// ---- art direction -------------------------------------------------------

const CLOUD_SPEED: f32 = 0.012;
const CLOUD_PREROLL: f32 = 200.0;
// Apparent depth of the cloud plane. Foreground/world-locked scenery is 1.0 and
// an infinitely distant, screen-locked sky is 0.0. Eight percent of camera
// translation reads as a remote cloud deck while still giving visible parallax.
const CLOUD_PARALLAX: f32 = 0.08;
// Normal menu/gameplay horizon used as the zero point for vertical parallax.
// Only its difference from the live world waterline is applied.
const CLOUD_REFERENCE_HORIZON_V: f32 = 0.556;

// Screen v grows downward. The varying base prevents a ruler-straight strip,
// while the height penalty below keeps the cloud deck in this band.
const CLOUD_BASE_V: f32 = 0.615;
const CLOUD_LAYER_HEIGHT: f32 = 0.43;
const CLOUD_ALPHA: f32 = 0.96;

// Display-space palette, converted to linear before ambient light is applied.
const CLOUD_HIGHLIGHT: vec3<f32> = vec3<f32>(244.0/255.0, 190.0/255.0, 210.0/255.0);
const CLOUD_MIDTONE: vec3<f32> = vec3<f32>(214.0/255.0, 170.0/255.0, 185.0/255.0);
const CLOUD_SHADOW: vec3<f32> = vec3<f32>(185.0/255.0, 143.0/255.0, 163.0/255.0);

fn hash21(p: vec2<f32>) -> f32 {
    let h = dot(p, vec2<f32>(127.1, 311.7));
    return fract(sin(h) * 43758.5453123);
}

fn hash22(p: vec2<f32>) -> vec2<f32> {
    let h = vec2<f32>(
        dot(p, vec2<f32>(127.1, 311.7)),
        dot(p, vec2<f32>(269.5, 183.3)),
    );
    return fract(sin(h) * 43758.5453123);
}

// Quintic interpolation removes the obvious square shoulders of bilinear value
// noise while preserving a cheap, deterministic, texture-free implementation.
fn value_noise(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    let a = hash21(i);
    let b = hash21(i + vec2<f32>(1.0, 0.0));
    let c = hash21(i + vec2<f32>(0.0, 1.0));
    let d = hash21(i + vec2<f32>(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

fn octave_step(p: vec2<f32>) -> vec2<f32> {
    // Rotate and scale between octaves to suppress axial, terrain-like ridges.
    return vec2<f32>(p.x * 1.73 + p.y * 1.17, -p.x * 1.17 + p.y * 1.73);
}

fn fbm3(p_in: vec2<f32>) -> f32 {
    var p = p_in;
    var value = 0.0;
    value = value + value_noise(p) * 0.5714;
    p = octave_step(p);
    value = value + value_noise(p + 19.1) * 0.2857;
    p = octave_step(p);
    value = value + value_noise(p + 37.7) * 0.1429;
    return value;
}

fn fbm4(p_in: vec2<f32>) -> f32 {
    var p = p_in;
    var value = 0.0;
    value = value + value_noise(p) * 0.5333;
    p = octave_step(p);
    value = value + value_noise(p + 13.4) * 0.2667;
    p = octave_step(p);
    value = value + value_noise(p + 31.8) * 0.1333;
    p = octave_step(p);
    value = value + value_noise(p + 53.2) * 0.0667;
    return value;
}

// Inverted Worley F1. High values sit at cell centers and form tightly packed,
// rounded billows; low values between cells are useful for eroding clefts.
fn billow_noise(p: vec2<f32>) -> f32 {
    let cell = floor(p);
    let local = fract(p);
    var nearest = 10.0;
    for (var y = -1; y <= 1; y = y + 1) {
        for (var x = -1; x <= 1; x = x + 1) {
            let offset = vec2<f32>(f32(x), f32(y));
            let feature = offset + hash22(cell + offset) - local;
            nearest = min(nearest, dot(feature, feature));
        }
    }
    return 1.0 - saturate(sqrt(nearest));
}

fn cloud_base_v(x: f32) -> f32 {
    return CLOUD_BASE_V + (value_noise(vec2<f32>(x * 0.52, 8.3)) - 0.5) * 0.035;
}

fn layer_height(p: vec2<f32>) -> f32 {
    return (cloud_base_v(p.x) - p.y) / CLOUD_LAYER_HEIGHT;
}

// Low-detail field used both as the governing connected shape and for cheap
// lighting samples. Positive values are cloud material.
fn coarse_cloud_field(p: vec2<f32>, coverage: f32) -> f32 {
    let height = layer_height(p);
    if (height <= 0.0) {
        return -1.0;
    }

    // Low-frequency domain warping keeps the cloud masses from tracing the same
    // contours as their underlying noise octaves.
    let warp = vec2<f32>(
        value_noise(p * vec2<f32>(1.15, 1.55) + vec2<f32>(7.2, 2.1)),
        value_noise(p * vec2<f32>(1.15, 1.55) + vec2<f32>(23.7, 11.4)),
    ) - 0.5;
    let q = p + warp * vec2<f32>(0.16, 0.095);

    let connected = fbm4(q * vec2<f32>(1.75, 2.35) + vec2<f32>(4.3, 9.1));
    let billows = billow_noise(q * vec2<f32>(4.4, 5.8) + vec2<f32>(12.6, 3.7));
    let weather_detail = fbm3(vec2<f32>(q.x * 0.62, q.y * 0.82) + vec2<f32>(41.2, 17.5));
    let weather_cells = value_noise(vec2<f32>(q.x * 1.5, 14.0));
    let weather = mix(weather_cells, weather_detail, 0.28);

    // Broad connected Perlin-like mass with cellular dilation for cauliflower
    // bulges. Weather modulation creates large clear gaps instead of a noise fog.
    var signal = connected * 0.76 + billows * 0.24;
    signal = signal + (weather - 0.5) * 0.62;

    // Density is easiest to sustain low in the cloud. Increasing quadratic and
    // cubic penalties mean only strong coherent peaks survive into tall towers.
    let upper_excess = max(height - 0.90, 0.0);
    let top_penalty = height * height * 0.12
        + height * height * height * 0.05
        + upper_excess * upper_excess * 0.55;
    // A short condensation ramp yields a fairly level but softly broken base.
    let base_ramp = smoothstep(0.0, 0.075, height);
    signal = signal - top_penalty - (1.0 - base_ramp) * 0.52;

    // Coverage lowers the isosurface threshold continuously: zero is clear sky,
    // one joins most neighboring masses into a heavy cloud deck.
    let threshold = mix(0.75, 0.19, coverage);
    return signal - threshold;
}

// Fine cellular/fBm detail is applied as edge erosion. Multiplying its strength
// by an edge mask preserves solid interiors and avoids noisy television static.
fn detailed_cloud_field(p: vec2<f32>, coverage: f32) -> f32 {
    let coarse = coarse_cloud_field(p, coverage);
    if (coarse < -0.24 || coarse > 0.30) {
        return coarse;
    }

    let warp = vec2<f32>(
        value_noise(p * 3.1 + vec2<f32>(5.4, 29.2)),
        value_noise(p * 3.1 + vec2<f32>(33.8, 6.7)),
    ) - 0.5;
    let q = p + warp * 0.035;
    let fine_fbm = fbm3(q * vec2<f32>(11.5, 14.0) + vec2<f32>(18.1, 47.3));
    let fine_billow = billow_noise(q * vec2<f32>(9.2, 12.4) + vec2<f32>(3.8, 25.6));
    let erosion = (fine_fbm - 0.5) * 0.12 + (fine_billow - 0.46) * 0.11;
    let edge_mask = 1.0 - smoothstep(0.10, 0.30, abs(coarse));
    return coarse + erosion * edge_mask;
}

fn cloud_light(p: vec2<f32>, field: f32, coverage: f32) -> f32 {
    // Sample toward the upper-left sun. Exposed density transitions brighten;
    // density that persists along the light path self-shadows the lower mass.
    let to_light = normalize(vec2<f32>(-0.72, -1.0));
    let near_light = coarse_cloud_field(p + to_light * 0.032, coverage);
    let far_light = coarse_cloud_field(p + to_light * 0.092, coverage);
    let near_block = smoothstep(-0.035, 0.16, near_light);
    let far_block = smoothstep(-0.055, 0.14, far_light);
    let occlusion = near_block * 0.58 + far_block * 0.42;
    let exposure = saturate((field - near_light + 0.015) * 4.8);

    let height = saturate(layer_height(p));
    let base_shadow = 1.0 - smoothstep(0.07, 0.27, height);
    // Large, low-contrast variation breaks the lighting into broad internal
    // pockets; it is palette-quantized later, never shown as a smooth gradient.
    let pocket = value_noise(p * vec2<f32>(6.2, 7.8) + vec2<f32>(61.3, 14.7)) - 0.5;

    return 0.62
        - occlusion * 0.32
        + exposure * 0.22
        + height * 0.18
        - base_shadow * 0.34
        + pocket * 0.16;
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let uv = pixelize_uv(in.uv);
    if (uv.y > env.params0.y) {
        discard;
    }

    let visibility = env.params2.w;
    let coverage = clamp(env.params2.z, 0.0, 1.0);
    if (visibility <= 0.001 || coverage <= 0.001) {
        discard;
    }

    let res = max(env.params1.zw, vec2<f32>(1.0, 1.0));
    let aspect = res.x / res.y;
    let camera_uv = env.params0.w / res.x;
    let horizon_delta = env.params0.z - CLOUD_REFERENCE_HORIZON_V;
    let camera_parallax = vec2<f32>(camera_uv, -horizon_delta) * CLOUD_PARALLAX;
    let drift = (env.params0.x + CLOUD_PREROLL) * CLOUD_SPEED;
    let p = vec2<f32>(
        (uv.x + camera_parallax.x) * aspect + drift,
        uv.y + camera_parallax.y,
    );

    let field = detailed_cloud_field(p, coverage);
    if (field <= 0.0) {
        discard;
    }

    // Exactly three opaque raster light levels. Shape complexity comes from the
    // density and lighting fields, not from extra colors or translucent rims.
    let light = cloud_light(p, field, coverage);
    var palette = CLOUD_SHADOW;
    if (light >= 0.40) {
        palette = CLOUD_MIDTONE;
    }
    if (light >= 0.70) {
        palette = CLOUD_HIGHLIGHT;
    }

    let color = pow(palette, vec3<f32>(2.2)) * env.ambient.rgb;
    return vec4<f32>(color, visibility * CLOUD_ALPHA);
}
