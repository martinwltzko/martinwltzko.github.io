// Screen-space water, ported from the prototype's Water.fx. Mirrors the
// lit scene across the waterline with scrolling displacement, foam where
// the displacement crests, and a haze toward the surface. Pixels above
// the waterline pass through unchanged, so this pass also blits the lit
// scene to the swapchain.
//
// The water is a flat body drawn IN FRONT of the world: its surface sits
// exactly at the sea level (`params0.y`), and terrain dipping below it shows
// through the water's translucency (`water_opacity`) instead of occluding it.

struct EffectsUniforms {
    sky_top: vec4<f32>,
    sky_mid: vec4<f32>,
    sky_bottom: vec4<f32>,
    ambient: vec4<f32>,  // linear rgb
    params0: vec4<f32>,  // x=time, y=water_screen_v, z=horizon_screen_v, w=camera_x_screen_px
    params1: vec4<f32>,  // x=aurora_visibility, y=aurora_strength, z=res_w, w=res_h
    params2: vec4<f32>,  // x=reflection_strength, y=water_opacity
    params3: vec4<f32>,  // x=pixelize_enabled, y=pixelize_virtual_height,
                         // z=water_parallax_band_v, w=screen_v_per_world_unit
    params4: vec4<f32>,  // xy=unit direction toward the sun (screen, +y down),
                         // z=sin of the sun's angle from vertical
}

@group(0) @binding(0)
var<uniform> env: EffectsUniforms;

@group(1) @binding(0)
var t_scene: texture_2d<f32>;
@group(1) @binding(1)
var s_scene: sampler;

@group(2) @binding(0)
var t_displacement: texture_2d<f32>;
@group(2) @binding(1)
var t_displacement_detail: texture_2d<f32>;
@group(2) @binding(2)
var t_displacement_secondary: texture_2d<f32>;
@group(2) @binding(3)
var t_displacement_detail_secondary: texture_2d<f32>;
@group(2) @binding(4)
var t_foam_noise: texture_2d<f32>;
@group(2) @binding(5)
var s_displacement: sampler;

// All reflection buffers are sampled with the same offscreen (clamp) sampler,
// so a single shared sampler binding serves every texture in this group
// rather than one sampler apiece.
@group(3) @binding(0)
var t_reflection_top: texture_2d<f32>;
@group(3) @binding(1)
var t_reflection_bottom: texture_2d<f32>;
@group(3) @binding(2)
var t_light: texture_2d<f32>;
@group(3) @binding(3)
var t_reflection_light: texture_2d<f32>;
@group(3) @binding(4)
var t_reflection_source: texture_2d<f32>;
// Shared clamp sampler for every reflection buffer above.
@group(3) @binding(5)
var s_offscreen: sampler;

// Matches the scene composite pass: the lightmap stores 0..1 values scaled
// down while rendering, then expands them here when applying light.
const LIGHT_RANGE: f32 = 4.0;

// The display curve this pass writes through. Everything here is linear light
// and the swapchain is an sRGB target, so the hardware encodes what leaves
// `fs_main`; 2.2 is the stand-in for that curve `sky.wgsl` already uses, and
// one number for it beats two conventions.
const DISPLAY_GAMMA: f32 = 2.2;

// Tuning from the prototype's LoadWaterEffect.
const DISPLACEMENT_SPEED_DIVIDER: f32 = 40.0;
const DISPLACEMENT_DETAIL_SPEED_DIVIDER: f32 = 70.0;
const DISPLACEMENT_AMOUNT_DIVIDER: f32 = 60.0;
// How much faster the nearest water rows (bottom of the screen) pan
// compared to the world. 1.0 = world-locked like the shoreline. See
// `anchored_at` for the form it is applied in — a magnification of the near
// rows about the screen's middle, which is the only form of it that means the
// same thing thirty thousand world units out as it does at the origin.
const PARALLAX_NEAR_BOOST: f32 = 1.15;
// What the near rows are magnified ABOUT: the middle of the screen, which is
// the point the camera is looking at and the point `world_x` measures its own
// columns from. Anywhere else would make the two disagree about where the
// water the camera is pointed at actually is.
const PARALLAX_PIVOT_UV: f32 = 0.5;
// **Where the world-anchored coordinate wraps, in screen widths of camera
// travel.** A quarter of a million of them, and the number is not a taste call:
// times `TILING` it is a thousand, and a thousand is the smallest jump that is
// a whole number of tiling periods for every scale this coordinate is read at
// — see the table in `anchored_at`, which is also the list a new reader has to
// join. Without it the coordinate grows without bound and takes the ripple's
// sub-pixel resolution with it; with it the pattern is bounded near the origin
// however far the world runs, and the seam is a jump of exactly one period,
// which a tiling map cannot show.
const ANCHOR_WRAP_UV: f32 = 250.0;
const FOAM_THRESHOLD: f32 = 0.025;
const FOAM_ALPHA: f32 = 1.0;
// ── The foam at the waterline, seen from above ─────────────────────────
//
// **It lies ON the water, and its top edge IS the waterline.**
//
// What stood here was one screen distance used twice: `surface_top` pulled the
// water's own top edge that far ABOVE the waterline so the pass could draw
// over the air, and the foam then ramped linearly from full strength at that
// row down to nothing an equal distance below the line. Both halves were
// wrong in the same way. The BRIGHTEST row of the strip sat above the
// boundary, in the air, so the edge the eye picks out was a virtual pixel high
// of where the water starts; and the row at the line itself was drawn at
// barely a third strength, so the crispest boundary in the frame arrived as a
// two-step grey gradient. Measured in the authored world at `69.5 11.5` noon,
// summed channels down a column: 497 above the line, 379 at it, 220 in clear
// water — and 222 / 222 / 220 with the term forced to zero, which says in one
// number that this term is the whole waterline and the whole of the smear.
//
// So the strip starts at the waterline and runs down into the water: air,
// foam, water — three values and two edges, the upper one hard by
// construction because it is the boundary itself.
//
// It is a WORLD depth for the reason the churn on the other face is one — a
// raft of bubbles is a physical thickness of water and has to keep its size
// when the camera zooms — with a floor in virtual pixels under it, because a
// strip thinner than a pixel is not a crisp line, it is a dither.
// At zoom 1 the floor is the one that governs, and deliberately: two virtual
// pixels is the thin bright line the reference look asks for, and the world
// width only takes over once the camera is close enough that the raft is
// genuinely bigger than that.
const EDGE_FOAM_WORLD: f32 = 0.30;
const EDGE_FOAM_MIN_PX: f32 = 2.0;
// How much of the strip is solid before it eases out. Only the BOTTOM edge is
// softened: a hard one there would be a second ruled line, and two of those a
// pixel apart read as a band rather than as an edge. Half, so the ramp is one
// virtual pixel wide at the floor — which is what makes the strip resolve to
// exactly two full rows there instead of two and a grey one.
const EDGE_FOAM_SOLID: f32 = 0.5;
// **And a legibility floor, which this face used to be denied.**
//
// The argument against one was that it would push the strip to clipped white
// at noon, and it was made against `FOAM_LEGIBILITY_FLOOR`'s 2.4 — where it is
// true, because over a bright menu sea 2.4 times the water's luma is past 1.
// It is not true of the ratio that fixes the actual failure. Solid at full
// strength the strip now shows the ambient and nothing else, and under a night
// sky the ambient has gone to almost nothing while the water is still
// reflecting that sky, so the one boundary the eye is meant to find came out
// as a DARK band: 167 and 199 summed against water at 280, in the menu at
// `0 4` hour 23.
//
// At 1.4 the max is inactive through the day — noon reads 635 / 599 with the
// floor and 635 / 599 without it, to the unit — and at hour 23 the same strip
// reads 291 / 303 against 283, a pale line instead of a dark one. Which is the
// treatment the drawn line and the churn under the sheet already have, so all
// three of the water's white edges now answer to the same rule.
const EDGE_FOAM_FLOOR: f32 = 1.4;
// How far foam is pulled toward neutral. 0 = the ambient's own colour.
const FOAM_DESATURATE: f32 = 0.75;
// How far above the water it breaks on foam is guaranteed to sit — see
// `foam_over`. Modest, because foam is air in water and not a light source; it
// only has to be the brightest thing at the waterline, not a glare. Linear, so
// the display curve takes this to about 1.5x on screen.
//
// **This is the churn's ratio, and it is the churn's alone.** The strip at the
// waterline seen from above wants a floor too and takes a much gentler one
// (`EDGE_FOAM_FLOOR`): 2.4 times the luma of a bright menu sea is past 1, so
// this number over there would be the clipped white line that was argued
// against. The sheet's own crest foam takes no floor at all — it is a scatter
// of small dashes across the whole band rather than a boundary, and floored
// against water that is a mirror one moment and a body the next it would flash
// as the reflection under it changed.
const FOAM_LEGIBILITY_FLOOR: f32 = 2.4;
const TILING: f32 = 4.0;
// **The haze fades across the surface BAND, not a fixed world depth.**
//
// It was four world units, from when the surface ran to the bottom of the
// screen and four units was a small share of it. The band is now a couple
// of units tall, so a four-unit ramp was at full strength across the whole
// of it — every reflection in the band washed out to one pale strip, which
// is most of why the water read as a flat colour rather than a surface.
//
// The band is the right anchor because the band IS the surface: its top
// edge is the far shore, where haze belongs, and its bottom edge is the
// water nearest the viewer, where it does not. Tying the ramp to the band
// means a tall band (camera high, looking far across the water) hazes over
// a long distance and a short one barely hazes at all, which is the same
// thing perspective would do.
//
// This is a share of the band, not a depth. `HAZE_BAND_SHARE` of 1 hazes
// the whole way to the screen-shoreline; below 1 leaves the near water
// clear.
const HAZE_BAND_SHARE: f32 = 0.85;
const HAZE_MAX: f32 = 0.30;
// The haze takes its color from the scene just above the waterline: what sits
// at the horizon (open sky, island rock, cave dark) is what the distant water
// blurs into. Sampled as a small grid — rows this many world units above the
// sea line, columns swept by overlapping taps — so the tone eases smoothly
// across sky/terrain transitions instead of banding at them.
//
// The rows must HUG the line: larger offsets land mid-scene and pick up
// whatever bright content happens to sit there (a lantern glow, background
// art), which then tints the haze in columns that shift with every vertical
// camera move. And the taps must OVERLAP — spacing wider than the bright
// content being averaged turns each glow into one ghost bar per tap,
// marching across the water at the tap pitch (the vertical-stripe artifact
// this comment replaces).
const HAZE_SAMPLE_NEAR_WORLD: f32 = 0.25;
const HAZE_SAMPLE_FAR_WORLD: f32 = 1.0;
const HAZE_BLUR_TAPS: i32 = 9;
const HAZE_BLUR_STEP_UV: f32 = 0.008;
// ── Two lines, three bands ─────────────────────────────────────────────
//
// The pass is built out of two horizontal lines and the three bands they
// cut the screen into. The names are fixed, and everything below uses them:
//
//   waterline         the boundary between the water surface and the air
//                     above it — the line the boat sits in
//   screen-shoreline  the boundary between the water surface and the water
//                     under it
//   water surface     the band BETWEEN the two lines
//   under water       the band beyond the screen-shoreline
//
// **The screen-shoreline pivots on the middle of the screen.**
//
//     shore_v = water_v + SCREEN_SHORELINE_GAIN * (water_v - 0.5)
//
// The screen's own centre is the hinge. With the waterline exactly there
// the two lines coincide and the surface band closes to nothing; the
// further the waterline sits from the centre, the further the
// screen-shoreline swings out past it, on the same side. It is what gives
// the water a sense of receding distance in a game with no perspective to
// give one: the far bank's edge, sliding as the camera tilts into the water.
//
// **Which line is on top is which side of the surface you are on**, and
// that is the whole of it — the bands never change their order relative to
// each other, only their order on the screen:
//
//   screen centre ABOVE the waterline (looking down at the water)
//       air · waterline · SURFACE FROM ABOVE · screen-shoreline · under water
//
//   screen centre BELOW the waterline (looking up from under it)
//       air · screen-shoreline · SURFACE FROM BELOW · waterline · under water
//
// In the second case the surface band sits ABOVE the waterline, over rows
// that used to pass the scene through — so the underside of the water
// covers the air and whatever terrain stood in it. That is correct: from
// under the surface you are looking at the water, not past it.
//
// A world-fixed shoreline cannot do any of this: its gap is constant in
// world units, so on screen it OPENS as you descend, which is backwards.
// A line pinned to a fixed screen height cannot either — it never moves.
const SCREEN_SHORELINE_PIVOT_V: f32 = 0.5;
const SCREEN_SHORELINE_GAIN: f32 = 0.6;

// How far past the waterline the sky pass keeps drawing. It is `sky.wgsl`'s
// own discard test (`v > water_v + 0.002`), duplicated here because this pass
// has to know where the scene behind it stops being scene — and a copy that
// says so is better than the silent assumption that used to stand in for it.
const SKY_OVERSHOOT_V: f32 = 0.002;

// ── The body of the water ──────────────────────────────────────────────
//
// A flat tint was the placeholder and it read as paint, because the one
// thing everybody knows about looking into water is that it gets darker
// and bluer the further down you look. That is not a gradient somebody
// chose — it is absorption, and it has a shape: water eats light
// exponentially with the distance travelled through it, and it eats red
// far faster than blue. Which is also WHY deep water is blue.
//
// So the body is Beer-Lambert, per channel, against depth below the
// surface in world units:
//
//     light(d) = exp(-ABSORB * d)
//
// Red is gone within a few units, green holds on, blue runs deepest — and
// because all three eventually go, the bottom of a deep view goes black
// rather than settling on a colour. Two things ride that one curve: the
// water's own colour is what is left of it, and the scene behind is dimmed
// by it, which is what makes a seabed fade out with depth instead of
// staying crisp under a wash of blue.
//
// `WATER_TINT` is the `water` material's own colour, sRGB (64, 128, 224)
// linearized, so the body and a simulated pond agree on what water looks
// like instead of being two answers to the same question.
const WATER_TINT: vec3<f32> = vec3<f32>(0.0478, 0.2195, 0.7519);
// Compensates the albedo for the ambient it is now multiplied by, so a
// bright day looks as it did before the light was wired in.
const WATER_LIGHT_GAIN: f32 = 1.15;
// Absorption per world unit, per channel. The ratio between the three is
// the physical one (red ~6x blue); the scale is set so a body reads
// legibly over the ~30 world units a zoomed-out view spans, not in metres.
const WATER_ABSORB: vec3<f32> = vec3<f32>(0.520, 0.155, 0.082);
// How fast the water's own scattering closes over the scene behind it.
// Separate from absorption because it answers a different question — not
// "how much light is left" but "how much of what is back there still
// reaches the eye" — and because water can be clear and dark at once.
const WATER_TURBIDITY: f32 = 0.070;
// The share of the scene the water covers at the surface itself, before
// any depth has accumulated. Without it the waterline would be a hard edge
// between untouched scene and water.
const WATER_MIN_COVER: f32 = 0.30;
// **The body starts as whatever the surface above it is showing.**
//
// The seam this removes was the worst thing in the frame: a pale warm
// surface band meeting a saturated blue body across one line, two colours
// with nothing in common. It is not a tuning problem — it was two
// different questions being answered. The surface band shows the sky
// reflected off the water; the body showed the water's own pigment. Both
// are right, and at the line between them they have to be the SAME, because
// water a millimetre under the surface is still showing mostly sky.
//
// So the body's colour at zero depth is the scene just above the waterline,
// pulled `WATER_SURFACE_MIX` of the way toward the water's own colour, and
// it reaches that colour over `WATER_HUE_DEPTH`. Absorption then takes it
// down from there. The hue travels sky -> water -> dark instead of starting
// at water and jumping.
const WATER_SURFACE_MIX: f32 = 0.62;
const WATER_HUE_DEPTH: f32 = 7.0;
// Suspended matter. Water is not optically uniform, and a tall column of
// perfectly smooth gradient is the giveaway that it is a formula rather
// than a substance — the eye reads clean vertical banding as a screen
// effect. A very low-frequency, slow-drifting sample varies how much the
// water hides by a few percent: enough to break the flatness, far too
// broad and too faint to read as a pattern of its own.
const WATER_MOTTLE_SCALE: f32 = 0.013;
const WATER_MOTTLE_SPEED: f32 = 0.004;
const WATER_MOTTLE_AMOUNT: f32 = 0.075;
// How far the surface band travels toward the body across its own height.
// 1 = the two sides of the screen-shoreline are exactly the same colour;
// lower leaves some reflection still standing at the line.
const SURFACE_BODY_MIX: f32 = 1.0;
// **The band is a mirror first and a window only at its far edge**, and the
// share between them is not linear in the row.
//
// A flat plane seen from above is nearly edge-on at the waterline and steepens
// away from it, and Fresnel is brutally non-linear in that angle: water
// reflects almost everything until the sight line is well off grazing, and only
// then does the body start to come through. Travelling down the band in
// proportion to the row — which is what `SURFACE_BODY_MIX * surface_depth`
// did — puts half the body into the middle of the band, where a real surface is
// still throwing back the trees. That is the shape the user rejected: from
// above, the water was showing what is IN it rather than what is OVER it.
//
// A curve is the honest stand-in — this pass has no per-row angle to evaluate
// Schlick against, only the row itself — and its two ends are what decide
// whether it can be used at all. It is zero until `SURFACE_WINDOW_START`, so
// the 1:1 mirror at the waterline stands untouched; it is exactly 1 at the
// screen-shoreline, so the band still lands on the body and the seam that was
// measured shut stays shut by construction rather than by tuning.
//
// **And it is a smoothstep rather than a power, which is a statement about the
// seam and not about the middle of the band.** A power curve reaches 1 with its
// full steepness still on — `d^2.2` has slope 2.2 there — so the last rows of
// the band race onto the body and meet it across a gradient the water under the
// line has nothing to match. Measured on the menu backdrop that showed up
// exactly where it should: the colour jump two virtual pixels either side of
// the drawn line went 61 to 86 summed channels. A smoothstep lands tangentially
// — value 1 AND slope 0 — so the two sides of the line agree on the colour and
// on the rate it is changing, which is the stronger statement and the one the
// eye is actually reading.
const SURFACE_WINDOW_START: f32 = 0.35;
// **And what arrives through that window is the water's COLOUR, not the
// water's insides.**
//
// `water_body` carries three volumetric terms — the caustic net on what is
// behind the water, the suspended mottle, and the shafts hanging in the volume.
// They belong to a view INTO the water and they were being painted onto a
// surface seen from above, so the band came out streaked with vertical rays
// where it should have been reflecting the shore. Measured on seed 42 under the
// headland, the fine vertical hatching in the band is the caustics (46% of the
// band's column-to-column energy) with the shafts behind them (32%) and the
// mottle behind those (30%); the haze is not a suspect — removing it makes the
// band's texture stronger, because it is a wash laid OVER it.
//
// So the landing takes the body's absorption, its hue and its level, and takes
// its texture only over the last quarter of the band, on a curve that starts
// later than the window's and lands on the body the same way — tangentially.
// The product of the two is what the volume is actually worth in any row: zero
// over the three quarters of the band that are a mirror, and all of it at the
// line, which is what keeps the two sides of the screen-shoreline identical.
// The under-water band and the underside are untouched — they ask for the full
// body and get it, and their code is byte for byte what it was.
const SURFACE_BODY_TEXTURE_START: f32 = 0.72;

// ── Caustics ───────────────────────────────────────────────────────────
//
// The bright wandering net sunlight makes when the surface ripples focus
// it. Two scrolling samples of the displacement field, differenced — the
// ridges where they agree are where the light piles up — then sharpened,
// which stands in for an actual focus calculation and reads correctly
// because the eye knows caustics by their shape, not their derivation.
//
// **They multiply the scene behind the water, not the water itself.**
// Caustics are light ARRIVING somewhere; in the volume they would be fog,
// and fog is what the shafts below are. Putting them on the transmitted
// scene is what makes them land on a seabed and bend over its shape,
// which is the whole reason they read as underwater light.
//
// They drift sideways with depth because the beam focusing them is
// refracted, and they fade on the absorption curve because they ARE the
// sunlight being absorbed.
//
// They ADD rather than multiply. Multiplying was the first attempt and it
// was invisible where it mattered: a seabed lit by nothing is near black,
// and near black times anything is still near black. Caustics are light
// arriving — the only light down there, often — so they have to arrive.
const CAUSTIC_SCALE: f32 = 0.30;
const CAUSTIC_SPEED: f32 = 0.055;
const CAUSTIC_SHARPNESS: f32 = 5.0;
const CAUSTIC_STRENGTH: f32 = 0.22;
const CAUSTIC_DEPTH_WORLD: f32 = 10.0;
// And a ramp in, for the shafts' reason in miniature: a caustic is light
// focused ONTO something, and at the surface itself there is no separation
// between the light and the thing it lands on. Without it the net arrived
// at full strength in the first row under the waterline and striped the
// clearest water in the frame.
const CAUSTIC_RAMP_WORLD: f32 = 1.8;

// ── The caustic NET, at the sheet itself ───────────────────────────────
//
// The same cause as the caustics above, one step earlier. Where the ripples
// focus sunlight into a net on the seabed they are already gathering it at the
// surface, and BOTH faces of the sheet show that gathering: from below as the
// bright wandering filaments a diver sees overhead — after Snell's window, the
// most conspicuous thing in the picture — and from above as the dancing glints
// on the water wherever light is arriving.
//
// One generator serves both faces, built the way `ridges` is — two scrolling
// samples differenced, the seam between them taken as the bright filament —
// but not `ridges` itself, and the reason is Nyquist rather than taste.
//
// **`ridges` cannot draw a sharp net, because half of it is dither.** Its
// second tap is `DisplacementMap2`, 545x557 texels, and none of these textures
// has a mip chain (`mip_level_count: 1` throughout the renderer), so every tap
// in this file is LOD 0. At any frequency a caustic net can usefully have —
// cells a tenth of the screen or so — that tap is minified five to ten times
// over and what comes back column to column is aliasing. Faint, it passes for
// a fine hatching; sharpened and brightened to what the reference actually
// shows, it is a field of one-pixel flecks. That is the lesson this runner
// already paid for once at the waterline, arriving from the other direction.
//
// So the net takes `DisplacementMap`, 128x64 and by a long way the coarsest
// map in the set, and takes it TWICE — on its R and G channels, which measure
// -0.04 correlated and so give two independent fields out of one texture's
// resolution. At `SCALE` that is about half a texel per virtual pixel on both
// axes: magnified rather than minified, so there is no frequency in the output
// that was not in the map. Same construction, a map that survives being looked
// at.
//
// **The sheet is a plane seen receding, so the net lies DOWN on it.** Both
// bands map screen rows to distance away rather than to height, and a round
// cell in world coordinates is therefore a horizontal streak on screen. The
// first version skipped this and drew the net in vertical strokes standing
// across the band like a curtain — the same mistake `SURFACE_FOAM_SQUASH`
// records for the foam rafts, and the same fix.
//
// **And it is grouped.** A tiling texture read along a row repeats, and a
// repeat on a surface the eye looks straight at is wallpaper. A broad slice of
// the foam field at a fraction of the net's frequency puts bright patches and
// faint ones across the frame on a pitch the net does not share — the device
// the shafts' `AMP` slice already is, and also simply what a caustic net looks
// like: brightest where the swell happens to be focusing, dim between. The
// patches travel at the shafts' own world drift, so they belong to the water.
//
// **The grouping slice is taken on a diagonal, and that is not decoration.**
// Read straight along a row it is a tiling texture like any other, and it
// repeated every 194 virtual pixels — measured, an autocorrelation peak of
// 0.25, which was the strongest periodicity in the whole field and belonged to
// the fix rather than to the thing being fixed. Advancing the sample's `y`
// with its `x` walks it diagonally through the tile so it never returns to
// where it started; it is the same device and the same slope `SHAFT_SLOPE`
// uses, and it costs nothing, being one tap at a different v.
const CAUSTIC_NET_GROUP_SLOPE: f32 = 0.618;
// **What `SCALE` sets is how far apart the filaments are, and the first two
// tries were both wrong by an order of magnitude.** The bright line is a
// CONTOUR — where the two taps agree — so its spacing is the map's own feature
// spacing at this magnification, not the tiling period. At 0.30 (the seabed
// caustics' setting) that put a filament every five or six virtual pixels: a
// dense hatching with no water between the lines. At 0.030 they land 28 apart,
// which reads as a net.
//
// `STRETCH` is the sheet's foreshortening. Both bands map screen rows to
// DISTANCE AWAY rather than to height, so a round cell in the water is a
// horizontal streak on screen; at 2.2 the filaments come out about six times
// wider than they are tall, and a surface band carries a couple of rows of
// them. It is `SURFACE_FOAM_SQUASH`'s argument for the foam rafts, made for
// the light instead.
//
// Measured against the shader's own arithmetic over sixteen screens of water:
// filaments 28 virtual pixels wide and 5 tall, a mean of 0.118, 15% of the
// field above 0.3 and 2% above 0.7 — sparse and bright, which is the shafts'
// lesson about where to put a fixed amount of light.
//
// The second tap leans where the first does not (`SECOND_SLOPE`). Both taps
// share one tiling map, so left alone the pair realigns every tiling period
// and prints a peak there; shearing only `b` means they never realign, without
// leaning the finished net — a shear applied to both would have decorrelated
// it equally and tilted the whole field into the diagonal hatching a reviewer
// has already objected to once in this pass. What is left is a strongest
// autocorrelation peak of 0.31 at 2570 virtual pixels, which is four screens
// apart: no two points of it are ever on screen together.
const CAUSTIC_NET_SCALE: f32 = 0.030;
const CAUSTIC_NET_STRETCH: f32 = 2.2;
const CAUSTIC_NET_SECOND: f32 = 0.83;
const CAUSTIC_NET_SECOND_SLOPE: f32 = 0.25;
const CAUSTIC_NET_SEAM: f32 = 2.6;
const CAUSTIC_NET_SHARPNESS: f32 = 4.0;
// **How fast it dances, in WORLD units per second, not in texture units.**
// `CAUSTIC_SPEED` is a uv rate, which is the right thing at the one frequency
// it was tuned for and the wrong thing an octave away — the lesson
// `foam_noise_scaled` exists to carry. This net is ten times coarser than the
// caustics on the seabed, so the same uv rate crossed a filament ten times
// faster: measured against the shader's own arithmetic, the field had no
// correlation left with itself after a second and a half, which is boiling and
// not dancing. Stated as a world speed and multiplied back by `SCALE`, the net
// travels at exactly the rate the caustics below it do, which is also what
// keeps the two from sliding against each other. Aligned for the drift it
// correlates 0.78 with itself across 1.5 s and 0.40 across 5 s, at best-fit
// shifts of 1 and 6 virtual pixels against the 2 and 7 the drift predicts: it
// travels and reshapes, it does not boil.
const CAUSTIC_NET_DRIFT: f32 = 0.18;
const CAUSTIC_NET_GROUP_SCALE: f32 = 0.055;
const CAUSTIC_NET_GROUP_FLOOR: f32 = 0.22;
const CAUSTIC_NET_GROUP_RANGE: f32 = 1.3;
const CAUSTIC_NET_GROUP_DRIFT: f32 = 0.30;

// ── Shafts ─────────────────────────────────────────────────────────────
//
// Sunlight picked out by what the water is carrying. Banded ACROSS the
// refracted direction and constant ALONG it, which is what makes them
// parallel beams rather than a texture: a band is a plane of light, and it
// leans with the sun because the coordinate it is banded on does.
//
// **`ridges` cannot make a beam, and that is why this is not `ridges`.** It
// differences two samples of a scrolling noise pair and takes the seam
// between them as the bright line, which gives a DENSE field: measured along
// a row of water, it put 21 crests on every screen at a median width of 13
// virtual pixels and a median gap of 18, with an autocorrelation peak of 0.40
// at 752 px and a sixth of its energy in a single 154 px pitch. That is a
// comb, and a reviewer read it as exactly that — regular hatching. Extra
// octaves of it buy nothing, because scaling the input coordinate scales the
// tiling with it, and a gate over a field that is above its own median half
// the time gates nothing.
//
// A beam is a different object: a SPARSE, soft-shouldered bump. So it is
// built as one — the foam noise sliced along `across`, cut well above the
// field's median with a wide feather, which turns the field's peaks into a
// few broad beams and throws the rest of it away. The same slice at 4.2
// beams per screen has a median width of 38 px, a median gap of 130 px with
// a tenth of the gaps past 630, and no autocorrelation peak above 0.10.
//
// **The slice is taken on a diagonal, and that is what stops it repeating.**
// A tiling texture read along a straight row repeats every `1 / SCALE` world
// units — here about a screen's width, so the water either side of the camera
// would carry the same beams in the same places. Read along a line of
// irrational-ish slope through the same tile, the sample never returns to
// where it started: correlation at one texture period falls from 1.00 to
// -0.04. It costs nothing — it is the same tap at a different v.
const SHAFT_SCALE: f32 = 0.012;
const SHAFT_SLOPE: f32 = 0.618;
const SHAFT_PHASE: f32 = 0.37;
// Where the beams are cut out of the field and how soft their shoulders are,
// in half-spreads above `FOAM_NOISE_MID` — the convention every threshold on
// this field uses, because the field is nowhere near 0..1 (see the constants
// beside `foam_noise_scaled`). A cut this far up is what makes the water
// between the beams genuinely empty; the feather is nearly as wide as the
// field's whole upper half, which is what keeps a beam a soft column of light
// rather than a stripe with edges.
const SHAFT_CUT: f32 = -0.5;
const SHAFT_SOFT: f32 = 2.2;
// A second, far broader slice that says how strong each beam is. Without it
// every beam that survives the cut reaches the same ceiling, and a row of
// equal beams is a comb again however irregularly it is spaced. At a third of
// the beams' frequency one lobe of it covers two or three beams, so the frame
// gets a bright group and a faint group rather than a random dither.
const SHAFT_AMP_SCALE: f32 = 0.0040;
const SHAFT_AMP_SLOPE: f32 = 0.37;
const SHAFT_AMP_PHASE: f32 = 0.71;
const SHAFT_AMP_FLOOR: f32 = 0.35;
const SHAFT_AMP_RANGE: f32 = 1.2;
// The beams travel with the water, in world units per second, and the slice
// walks sideways through the tile at its own rate so they also form and fade
// where they stand. Two clocks, the way the surface swell has two: pure
// translation is a rigid stencil sliding past the camera, and pure reshaping
// boils. Aligned for the drift, the field still correlates 0.69 with itself
// fifteen seconds later.
const SHAFT_DRIFT_WORLD: f32 = 0.30;
const SHAFT_BREATH_WORLD: f32 = 0.25;
const SHAFT_AMP_BREATH_WORLD: f32 = 0.15;
// The field's mean fell from 0.44 to 0.17 when it stopped being a comb, so
// the strength carries the same light in a quarter of the pixels. The amount
// of light in the frame is what it was; where it sits is the change.
const SHAFT_STRENGTH: f32 = 0.25;
// World depth over which the shafts fade out, and the depth over which
// they FADE IN.
//
// The ramp is not a taste call. A shaft is refracted light converging, and
// converging takes distance — at the surface itself there is nothing to
// see, and the beams only separate from each other further down. Without
// the ramp they arrive at full strength in the first row under the
// waterline, which drew hard vertical stripes across the underside of the
// surface where the water should be at its clearest.
const SHAFT_DEPTH_WORLD: f32 = 16.0;
const SHAFT_RAMP_WORLD: f32 = 4.0;

// Refractive index of water. Snell bends the sun toward the vertical as it
// enters: sin(t) = sin(i) / n. It matters more than it sounds — a low sun
// that would rake across the water at 70° comes in at 45°, so the shafts
// and the caustic drift stay far steeper than the sky would suggest, which
// is exactly the thing that reads wrong when it is skipped.
const WATER_IOR: f32 = 1.333;

// The screen-shoreline, drawn. In the references it is the one hard edge in
// an otherwise soft picture, and it is what makes the boundary read as the
// far side of the water rather than a gradient.
//
// Width is in VIRTUAL pixels, so the line is a fixed thickness on the art's
// own grid at any window size rather than on the monitor's.
//
// **Two pixels of bar, and nothing outside them.** One pixel snapped to the
// grid was a line that could only ever be at one height or the next one, so a
// swell of a couple of pixels came out as a row of flat dashes jumping a whole
// pixel at a time — the wobble was there and it read as jitter. So the line is
// still measured against the UNSNAPPED shoreline: a column whose shoreline
// sits a third of a pixel below a row centre gets a third of the bar in the
// row below, and the eye integrates that into a smooth curve.
//
// This is the one thing in the pass that is deliberately OFF the virtual-pixel
// grid, and it is the one thing that can afford to be — everything else here
// is a band of colour where a soft edge would read as a blur, while a line is
// a shape whose whole job is to be followed. The band edges underneath it stay
// snapped, and the line straddles them, which is what hides their stepping.
//
// **What it must not have is a ramp on top of the bar.** A feather as wide as
// the row spacing stood here, half in and half out of the nominal width, and
// it put weight on rows the bar never reaches — the line came back from the
// user as a bright core in a soft grey halo. The coverage is a plain box now:
// the geometric overlap between a row's own extent and a bar this many virtual
// pixels tall. Those weights are an AREA, which is exactly what the row would
// have caught had the bar been drawn at infinite resolution and averaged down,
// and the total down a column is `PX` at every phase — the same constant
// weight the feather was there to protect, with nothing added outside the
// shape.
const SHORELINE_LINE_PX: f32 = 2.0;
// **The line is lit, not painted.** It was a pure white constant, defended on
// the grounds that a graphic element marking the water's far side should hold
// its value through a sunset — and its own comment named the fix, because at
// midnight it did not dim at all while everything around it did. Measured at
// `0 11` hour 23: 765 of 765 summed channels against 114 in the surface band
// above and 92 in the body below, a 6.7x / 8.4x cut across a dark picture,
// and the identical number it read at noon.
//
// It takes `foam_tint()` now, the same luma-desaturated ambient both faces of
// the sheet break white with — so the line belongs to the hour rather than
// standing outside it, and the two brightest things at the water's edges agree
// about what colour the light is.
//
// **`GAIN` is well above 1 on purpose, and the clip is the point.** The line
// is not foam: it is the one hard edge in a soft picture and it has to stay
// legible against the water on both sides of it at every hour. Foam's own
// value does not do that — at midnight `foam_tint()` is DARKER than the bands
// it separates, because the ambient has gone to almost nothing while the water
// is still showing a lit night sky, and the line came out as a dark thread
// through the middle of the frame (144 summed against a band of 180-222). A
// gain that saturates through the day and only starts to bite once the ambient
// falls gives both halves of what is wanted: white through noon and a sunset,
// exactly where the old constant was right, and a line that comes down with
// the hour after that while staying a step above the water it marks.
const SHORELINE_LINE_GAIN: f32 = 8.0;
// **And a floor, because "follows the ambient" is not the same as "stays
// legible".** The gain alone left the line invisible in the one place it is
// needed most: seen from below at night it measured 1.1x the membrane behind
// it and simply disappeared, because the ambient has gone to nothing while
// that membrane is showing a lit night sky. The ambient is not a proxy for how
// bright this part of the FRAME is, and a line whose only job is to be seen
// cannot be tied to a quantity that disagrees with what is behind it.
//
// So the line is never dimmer than this multiple of what it is drawn over,
// taken as a luma so the floor is a brightness and not a second hue. It is a
// floor and not a replacement: wherever the ambient is the brighter answer —
// which is every daylight hour and every camera above the water — the floor
// is inactive and nothing about the colour changes.
// It is a LINEAR ratio and the frame is not: the display transfer curve takes
// a factor of 3 down to about 1.6 on screen, which is what "clearly legible
// without glaring" measures at.
const SHORELINE_LINE_FLOOR: f32 = 3.0;

// ── The line is not ruled ──────────────────────────────────────────────
//
// A perfectly horizontal edge is the giveaway that the boundary is a screen
// construction and not the far side of a body of water. Real far water has a
// swell on it, and what that swell does at this distance is nudge the edge up
// and down by a pixel or two on a long, slow wavelength — nothing like the
// ripple frequency the sheet itself carries, which at the far edge would be
// far below one pixel and would only ever read as noise.
//
// So the wobble is deliberately cloud-scale and deliberately tiny.
//
// The generator is the foam's own field on the row's world-anchored
// coordinate — the same one the churn at the waterline is broken by, asked for
// at `SCALE` of its frequency through `foam_noise_scaled`, which slows its
// drift to match. Sharing it is the point: a wobble on a pattern of its own
// would slide against the foam it meets at the line, and anchoring in the
// world is what keeps the crests attached to the water while the camera pans
// across it rather than sliding with the view.
//
// The swell is normalized against the field's own median and half-spread —
// `FOAM_NOISE_MID` and `FOAM_NOISE_SPREAD`, see the generator — rather than
// against a half of 0..1, which would spend most of the amplitude on samples
// that never occur.
const SHORELINE_WOBBLE_SCALE: f32 = 0.16;
const SHORELINE_WOBBLE_PX: f32 = 2.0;
// ── The swell is two trains, and it rides the sheet's own current ──────
//
// **One train of a fixed shape sliding sideways is not a wave.** It was one
// sample of one field, whose only motion was `foam_noise_scaled`'s own drift —
// half a virtual pixel a second along a wavelength a seventh of the screen
// wide, so a crest took the better part of a minute to pass and every crest
// kept its height forever. Judged in game the verdict was that the line was
// "basically static", and then, of a version that translated faster, that the
// waves looked awful because "the amplitude does not change".
//
// Both halves of that are one statement: water does not carry a rigid profile
// past you. A swell is several trains at once, and what you watch is their
// interference — crests that rise where two agree and collapse where they
// stop agreeing, while the whole pack is carried along by the current.
//
// So there are two trains here, on the same field.
//
// *They ride the sheet's own clocks, not a speed of their own.* The carrier
// takes `DISPLACEMENT_SPEED_DIVIDER` and the second train
// `DISPLACEMENT_DETAIL_SPEED_DIVIDER` — the same two rates `ripple_at` scrolls
// its primary pair at, in the same anchored units, in the same direction. The
// line's waves therefore belong to the water under them by construction: there
// is no number here that could be tuned apart from the band's, because there
// is no number here. A measured swell that outran the band texture six to
// fifteen times over is what this replaces.
//
// *And the second train walks slowly ACROSS the field, which is what makes the
// amplitude breathe.* Two trains drifting in step would be one train again —
// their sum would be as rigid as either. Advancing the second one through the
// field in `y` slides its crests through the carrier's, so a given stretch of
// shore swells and flattens on a few seconds' cycle while the pack itself
// still travels at the current. This is the one deliberate reshuffle in the
// pass, it is confined to the minority train, and it is what the user asked
// for in as many words.
//
// `BEAT` is in anchored units per second; `TRAIN_SCALE` is the second train's
// frequency against the carrier's, and `TRAIN_MIX` its share of the sum. The
// mix stays a minority so the carrier keeps the shape recognisable from one
// second to the next.
const SHORELINE_SWELL_BEAT: f32 = 0.22;
const SHORELINE_SWELL_TRAIN_SCALE: f32 = 1.7;
const SHORELINE_SWELL_TRAIN_MIX: f32 = 0.45;
// The wobble can never take the line more than this share of the way back to
// the waterline. The band closes to nothing as the waterline approaches the
// screen's centre — that is what the pivot does — and two virtual pixels of
// swell on a band two virtual pixels tall would fold the line through the
// waterline and invert the ordering every band test depends on.
const SHORELINE_WOBBLE_BAND_LIMIT: f32 = 0.4;

// ── What the surface band reflects ─────────────────────────────────────
//
// **The band is a plane seen receding, not a wall seen flat.** It shows the
// water from the near shore out to the far one, so the two ends of it are
// looking at completely different parts of the world, and the mapping has
// to be two different things at once:
//
//   at the waterline (the FAR water) it looks at the far bank across water
//   almost as distant as the bank is — and that is a plain mirror, 1:1;
//   at the screen-shoreline (the NEAREST water) it looks at high sky, and a
//   plane seen this close to edge-on crams everything from the horizon to
//   straight overhead into the last few rows.
//
// A pure 1:1 mirror gets the first half right and the second wrong: it can
// only ever reach its own height, so with a band a twentieth of the screen
// tall the clouds sat hundreds of pixels above anything it could sample and
// nothing in the sky ever appeared in the water.
//
// A single power curve over a fixed `REFLECT_SPAN_V` — what stood here — got
// the second half right and the first wrong. It puts compression everywhere,
// including hard against the waterline, and a 0.55 span into a 0.05 band is
// 5-9x over almost the whole of it: a dock, a tree or a cloud just above the
// line came back as a vertically crushed sliver with no shape left in it.
//
// So the mapping is the SUM of the two, not a compromise between them:
//
//   mirror_y = reflection_v - (band_v * d + (SPAN - band_v) * d^K)
//
// The first term is the true mirror — `band_v` of screen across `band_v` of
// band, slope exactly 1. The second folds the rest of the span in on top of
// it, and with `K` well above 1 it contributes nothing at the waterline
// (slope 0 there) and all of its steepness at the screen-shoreline. At
// `d = 0` the band is a plain mirror; by `d = 1` it has still swallowed the
// whole `REFLECT_SPAN_V`, so the sky arrives in the water as before — it now
// arrives in the near rows, where an edge-on plane puts it, instead of
// smeared over rows that should be showing the shore.
const REFLECT_SPAN_V: f32 = 0.55;
// How hard the sky span folds into the near end. At 1 it would spread evenly
// and there would be no mirror left at the line; the useful range is 2.5-5,
// and higher trades sky in the water for shore that keeps its proportions.
// At 5, terrain 20-odd pixels above the waterline reflects at about 85% of
// its true height — a tree reads as a tree, trunk and all, where at 3 it is
// two thirds and at the old curve it was a smear.
const REFLECT_SKY_CURVE: f32 = 5.0;

// ── The glints where light lands on the water ──────────────────────────
//
// The topside half of `CAUSTIC_NET_SCALE`: the same net, seen from the air.
// The ripple field gathers whatever light is arriving and throws it back in
// dancing points — the sparkle path under a low sun, and the shimmering pool
// under a lantern on a dock at an hour when there is no sun at all.
//
// **What decides where they are is the LIGHTMAP, and that is the whole
// design.** A glint is light arriving, so the one thing it must follow is
// where light actually arrives — which this pass is already handed twice over
// in `t_light` and `t_reflection_light`, the same buffers every lit thing in
// the frame reads. That single choice answers three requirements at once and
// needs no hour of its own: the sun's own falloff across the world is in
// there, so the glints live along the lit water; a lantern by the shore is in
// there, so they pool under it; and away from every light at midnight there is
// nothing in there, so the band stays as dark as it was. A term keyed on the
// ambient instead would have had to be switched off by hand at night, in every
// place the light does not reach.
//
// **They belong to the NEAR water, and this is the reflections' protection.**
// The rows at the waterline are the plain 1:1 mirror this runner fought to get
// back — the dock, the tree, the far bank — and they are also where the
// surface is seen most nearly edge-on, where real facets are packed below the
// size of a pixel and read as a general brightening rather than as separate
// sparkles. The same argument `SURFACE_FOAM_NEAR_START` already makes for the
// rafts. So the glints ramp in down the band, and the band's own convergence
// onto the body (`SURFACE_BODY_MIX`) fades them out again at the
// screen-shoreline — which is exactly where the body's caustics have finished
// ramping in, so the net hands over from one side of that line to the other
// instead of stopping at it.
const GLINT_STRENGTH: f32 = 0.50;
const GLINT_NEAR_START: f32 = 0.06;
const GLINT_NEAR_FULL: f32 = 0.45;
// How far the glints are pulled toward the water's own hue. The user asked for
// the water's caustics in the water's colour, and `WATER_TINT` mixed in raw
// does not tint a glint, it extinguishes one: it is a fifth as bright as it is
// saturated, so half of it costs the sparkle 40% of its value. Normalized
// against its own luma it is a HUE and nothing else, which is what carrying
// the water's colour means — the light keeps the brightness it arrived with.
const GLINT_WATER_TINT: f32 = 0.35;

struct VertexOutput {
    @builtin(position) clip_position: vec4<f32>,
    @location(0) uv: vec2<f32>,
}

fn light_at(uv: vec2<f32>) -> vec3<f32> {
    let sample_uv = clamp(uv, vec2<f32>(0.0), vec2<f32>(1.0));
    return textureSampleLevel(t_light, s_offscreen, sample_uv, 0.0).rgb * LIGHT_RANGE;
}

fn reflection_light_at(uv: vec2<f32>) -> vec3<f32> {
    let sample_uv = clamp(uv, vec2<f32>(0.0), vec2<f32>(1.0));
    return textureSampleLevel(t_reflection_light, s_offscreen, sample_uv, 0.0).rgb * LIGHT_RANGE;
}

fn apply_light(color: vec4<f32>, light_uv: vec2<f32>) -> vec4<f32> {
    return vec4<f32>(color.rgb * light_at(light_uv), color.a);
}

fn apply_light_with_reflection(color: vec4<f32>, light_uv: vec2<f32>, reflection_uv: vec2<f32>) -> vec4<f32> {
    let light = light_at(light_uv) + reflection_light_at(reflection_uv);
    return vec4<f32>(color.rgb * light, color.a);
}

// Optional constant-resolution pixelization: snap a uv to the center of its
// virtual-pixel cell so the whole water pass (the above-waterline blit, the
// reflection and the displacement) renders at a fixed resolution regardless of
// window size. params3.x = enabled, params3.y = vertical virtual-pixel count.
// The screen-shoreline for a given waterline, both in screen v. One place,
// because every band reads it and two copies would show as a seam the
// moment they drifted.
fn screen_shoreline_v(water_v: f32) -> f32 {
    return water_v + SCREEN_SHORELINE_GAIN * (water_v - SCREEN_SHORELINE_PIVOT_V);
}

// The horizontal drift of a sunbeam per world unit of depth, after Snell.
// Zero with the sun overhead, growing as it sinks — but never as fast as
// the sun's own angle, which is the refraction doing its job.
fn refracted_drift() -> f32 {
    let sin_incident = clamp(env.params4.z, 0.0, 1.0);
    let sin_t = sin_incident / WATER_IOR;
    let cos_t = sqrt(max(1.0 - sin_t * sin_t, 1.0e-4));
    // Signed by which side of the sky the sun is on, so the beams lean the
    // way the light does rather than always the same way.
    return (sin_t / cos_t) * sign(env.params4.x);
}

// A ridged band field: two copies of the displacement map scrolling against
// each other, with the seam between them taken as the bright line. `p` is
// in world units, so the pattern is anchored in the water rather than the
// camera and does not swim when the view moves.
fn ridges(p: vec2<f32>, scale: f32, speed: f32, sharpness: f32) -> f32 {
    let t = env.params0.x;
    let a = textureSampleLevel(
        t_displacement,
        s_displacement,
        p * scale + vec2<f32>(t * speed, t * speed * 0.6),
        0.0,
    ).r;
    let b = textureSampleLevel(
        t_displacement_secondary,
        s_displacement,
        p * scale * 0.83 - vec2<f32>(t * speed * 0.7, t * speed * 0.35),
        0.0,
    ).r;
    return pow(saturate(1.0 - abs(a - b) * 2.6), sharpness);
}

// Which side of the surface the screen centre is on. The two lines cross at
// the pivot, so "the screen-shoreline is above the waterline" and "the
// waterline is above the screen's middle" are the same statement — and this
// is the one a function without the lines in hand can ask.
fn viewing_from_below() -> bool {
    return env.params0.y < SCREEN_SHORELINE_PIVOT_V;
}

// The scrolling ripple field of the surface sheet, at one row.
//
// It is shared by both faces of the sheet: from above the offset wobbles the
// mirror, from below it wobbles what shows through. There is only one
// surface, so there is only one place these four samples are taken — the
// alternative is two copies drifting apart, and a sheet whose two sides
// ripple differently is the one thing that would give the trick away.
struct Ripple {
    // The sheet's tilt at this row as a uv offset, already scaled by
    // `strength` — how much of the tilt this row is in a position to show.
    offset: vec2<f32>,
    // The primary pair's raw sum. The foam threshold reads the crests off
    // this rather than off the mixed offset, which the secondary maps would
    // smooth away.
    primary: vec2<f32>,
    // The world-anchored sample coordinate, for the fields that ride along
    // with the ripple (the foam's own noise) and must not swim against it.
    anchored: vec2<f32>,
}

// The world-anchored sample coordinate of a row: where in the WATER this
// screen position is, rather than where on the screen it is.
//
// Horizontal anchoring: the flow pattern lives in *world* space, so the
// current reads independent of where the player is heading. At the
// waterline the water meets the shore and must pan 1:1 with the world
// (any lag there makes the flow visibly follow the camera). Rows toward
// the bottom of the screen are closer to the camera than the shoreline,
// so they pan slightly faster — foreground parallax with the correct
// sign. camera_x arrives in screen pixels.
//
// The parallax ramps over a fixed *world* depth below the surface
// (`params3.z`), NOT the visible screen band `(1 - reflection_v)`: that band's
// height changes when the camera moves vertically, so a given world row would
// change its parallax during a jump. A world-anchored band is invariant to
// vertical camera motion. `world_lock` is still exactly 1.0 at the waterline.
//
// **And the boost is a MAGNIFICATION of the near rows, not a phase that grows
// with where the camera stands.** This is the whole of what makes the water
// behave the same a long way from the world origin as it does on top of it, and
// the form it replaces looked identical near the origin for the worst possible
// reason: it was multiplied by the camera's own offset, which is zero there.
//
// `uv.x + camera_uv * world_lock` decomposes into the world-anchored coordinate
// plus `camera_uv * (world_lock - 1)`, and that second term is a horizontal
// offset of the pattern that scales with the ABSOLUTE camera position. Thirty
// thousand world units out it is fifty-six screen widths at full boost, so any
// change in `near_t` — and `near_t` is a screen row's depth below a waterline
// that slides continuously as the camera climbs — dragged the sheet sideways by
// hundreds of pixels for a hand's breadth of vertical travel. Measured in the
// menu at zoom 1, a camera step of a tenth of a world unit slid the swell along
// the drawn line by **542 px at x = 29982 against 43 px at x = 0**, which is
// forty percent of the screen for a step the eye can barely see, and it is the
// same term that shears neighbouring rows of the band apart by 1.76 screen
// widths per virtual pixel out there.
//
// A nearer plane is MAGNIFIED, and magnification is what parallax actually is:
// the same screen span covers less world, so features cross the screen faster
// while the pattern stays put in the water. That is a bounded statement — the
// spread is at most `1 - 1/PARALLAX_NEAR_BOOST` of half a screen, wherever the
// camera happens to be — and it has exactly the pan rate the term it replaces
// had, which is the one thing about it anybody can see.
//
// It pivots on the middle of the screen because that is the point the camera is
// looking at, which is also where `world_x` takes its own screen offset from.
// And it is written as an ADDED term rather than as a divided one so that a row
// with no boost is the bare world-anchored coordinate to the bit: at
// `world_lock` of exactly 1 the spread is exactly 0, so every row at or above
// the waterline — the whole underside, its foam, and the swell along the drawn
// line seen from below — is arithmetic for arithmetic what it was.
//
// **The camera term wraps, and the period is a contract with every reader of
// this coordinate.** Each of them multiplies `anchored.x` by a scale of its own
// and samples a repeating map, so a wrap is invisible exactly when the jump is
// a whole number of periods in ALL of them. Times `TILING` the scales in this
// file are 1, 0.5 and 1.5 (the ripple's four taps), 0.75, 2.325 and 0.21 (the
// churn at the waterline), 0.24 and 0.624 (the rafts on the band) and 0.12 and
// 0.204 (the swell along the line); the smallest jump every one of them divides
// is a thousand, which is `ANCHOR_WRAP_UV` screen widths of camera travel.
// **Anything new that reads `anchored` has to divide it too**, or the water
// will pop once every wrap — a quarter of a million screen widths apart, which
// is the kind of seam that is found in a bug report and not in a test.
//
// The vertical component is SIGNED against the waterline, so it runs
// unbroken from the water below the line up into the underside band above
// it. Anything anchored on it therefore reads as one pattern across the
// line rather than two meeting at it.
fn anchored_at(uv: vec2<f32>, base_sea_v: f32, camera_x: f32) -> vec2<f32> {
    let near_t = saturate((uv.y - base_sea_v) / max(env.params3.z, 1.0e-4));
    let world_lock = mix(1.0, PARALLAX_NEAR_BOOST, near_t);
    // How much wider a slice of the world one screen width covers at this row
    // than at the waterline. Exactly 0 where `world_lock` is 1.
    let spread = 1.0 / world_lock - 1.0;
    let camera_uv = camera_x / max(env.params1.z, 1.0);
    let panned = camera_uv - floor(camera_uv / ANCHOR_WRAP_UV) * ANCHOR_WRAP_UV;
    return vec2<f32>(
        (uv.x + panned + (uv.x - PARALLAX_PIVOT_UV) * spread) * TILING,
        (uv.y - base_sea_v) * TILING,
    );
}

fn ripple_at(uv: vec2<f32>, base_sea_v: f32, camera_x: f32, strength: f32) -> Ripple {
    let time = env.params0.x;
    let anchored = anchored_at(uv, base_sea_v, camera_x);
    let anchored_x = anchored.x;
    let anchored_y = anchored.y;
    let disp1 = textureSampleLevel(
        t_displacement,
        s_displacement,
        vec2<f32>(anchored_x + time / DISPLACEMENT_SPEED_DIVIDER, anchored_y),
        0.0,
    ).rg;
    let disp2 = textureSampleLevel(
        t_displacement_detail,
        s_displacement,
        vec2<f32>(anchored_x + time / DISPLACEMENT_DETAIL_SPEED_DIVIDER, anchored_y),
        0.0,
    ).rg;
    let disp3 = textureSampleLevel(
        t_displacement_secondary,
        s_displacement,
        vec2<f32>(anchored_x * 0.5 - time / (DISPLACEMENT_SPEED_DIVIDER * 1.35), anchored_y * 0.5),
        0.0,
    ).rg;
    let disp4 = textureSampleLevel(
        t_displacement_detail_secondary,
        s_displacement,
        vec2<f32>(anchored_x * 1.5 - time / (DISPLACEMENT_DETAIL_SPEED_DIVIDER * 0.85), anchored_y * 1.5),
        0.0,
    ).rg;

    let offset = mix(disp1 + disp2, disp3 + disp4, 0.35);
    var out: Ripple;
    out.offset = (offset - 1.0) / DISPLACEMENT_AMOUNT_DIVIDER * strength;
    out.primary = disp1 + disp2;
    out.anchored = vec2<f32>(anchored_x, anchored_y);
    return out;
}

// What colour foam is. Foam keeps the light's VALUE and loses its hue.
// Straight ambient came out olive-cream at midday — (196, 188, 159) on
// screen — which reads as scum on the water rather than the water breaking
// white. Desaturating toward its own luma keeps foam dimming into the
// evening with everything else while letting it read as white when it is
// bright.
//
// Every face of the water asks this once, in one place: foam that darkened
// on two schedules would say the two sides of the waterline were lit by
// different skies.
fn luma(c: vec3<f32>) -> f32 {
    return dot(c, vec3<f32>(0.2126, 0.7152, 0.0722));
}

fn foam_tint() -> vec3<f32> {
    return mix(env.ambient.rgb, vec3<f32>(luma(env.ambient.rgb)), FOAM_DESATURATE);
}

// ── What colour the light coming INTO the water is ─────────────────────
//
// A shaft and a caustic are the sun, seen through water. What stood here
// tinted both by `surface_tone` — the blurred scene just above the waterline —
// which is right about the hue on open water and catastrophic anywhere else.
// Over a headland, a bank or a cliff that tone is near black, so the beams
// were being multiplied by the very backdrop they exist to stand out against
// and disappeared: reported from the procedural world in as many words, "don't
// see any light rays", against a menu where the same code drew them fine
// because the menu's backdrop is open sky.
//
// The honest quantity is the ambient. It is this pass's own statement of how
// much light the sky is sending down, it is what every other term dims with at
// dusk, and unlike the tone it does not depend on what happens to be standing
// at the horizon of one column. The tone still gets a say in the COLOUR,
// because on open water the sky over the horizon is genuinely the light
// entering the water — it just no longer gets to take the light away.
//
// So this is the tone with whatever it is SHORT of the sunlight added back,
// and the exact form matters more than it looks. The first version was a
// `mix` from the sunlight toward the tone weighted by the tone's own
// brightness, which is not monotone: its luma is `L(1 - s + s²)`, so near the
// dark end a brighter tone made a DIMMER beam, at a gain of about one. The
// tone is a nine-tap blur of one row of scene, and under a headland that row
// is the grass and dirt of an edge — a few units of per-column wobble, which
// that curve inverted and amplified into a picket of fine vertical strings
// hanging in the water. Adding the shortfall instead pins the luma at exactly
// the sunlight's wherever the tone is below it, so a dark backdrop gives a
// beam that is FLAT across the columns, and hands the term back to the tone
// unchanged wherever the tone is the brighter of the two.
fn sun_light(tone: vec3<f32>) -> vec3<f32> {
    let sun = env.ambient.rgb;
    let missing = max(1.0 - luma(tone) / max(luma(sun), 1.0e-4), 0.0);
    return tone + sun * missing;
}

// Foam's colour with a floor under it, given what it is being drawn over.
//
// **The ambient says how bright the LIGHT is; it does not say how bright this
// part of the frame is, and at night the two disagree badly.** Under a night
// sky the ambient is almost nothing while the water is still showing that sky,
// so foam tinted by the ambient alone came out DARKER than the water it breaks
// on — a raft of bubbles reading as a smudge of soot, and the drawn line
// reading as a crack. Which is backwards for both: breaking water is the one
// thing in a dark frame that still catches what light there is.
//
// The floor is a multiple of the luma of the backdrop, so it is a brightness
// and never a second hue, and it is a MAX rather than a blend: at every hour
// where the ambient is the brighter answer this changes nothing at all, which
// is why the daylight frames are untouched.
fn foam_over(backdrop: vec3<f32>, gain: f32, floor_gain: f32) -> vec3<f32> {
    return max(foam_tint() * gain, vec3<f32>(luma(backdrop) * floor_gain));
}

// ── What the foam field actually returns ───────────────────────────────
//
// **Every threshold on this field has to be read against these two numbers
// and not against 0..1.** `water_foam_noise` is `noise/Perlin.jpg`, and the
// content pipeline gives an ordinary image an sRGB view — so what the shader
// samples is the LINEARIZED byte. A map whose bytes sit around 128 arrives
// around 0.22, spanning roughly 0.06 to 0.48 with four fifths of it between
// 0.14 and 0.32.
//
// A threshold picked as though the field were centred on 0.5 therefore
// selects NOTHING, silently, in every frame — which is exactly what happened
// to the surface band's foam patches, whose `smoothstep(0.58, 0.82, n)` sat
// above the field's maximum and contributed nothing for as long as it stood
// there. It is an easy hour to lose, so the median and the half-spread are
// named once, here, beside the generator they describe, and everything that
// cuts this field says how many half-spreads above the median it wants.
const FOAM_NOISE_MID: f32 = 0.22;
const FOAM_NOISE_SPREAD: f32 = 0.10;

// The field that breaks foam into patches, on a row's world-anchored
// coordinate. Slow, and drifting against the ripple rather than with it, so
// the churn keeps changing shape while the sheet moves under it.
//
// Shared by both faces of the sheet for the reason `ripple_at` is: the foam
// above the waterline and the foam below it are the same breaking water, and
// a second generator would slide against the first until the two sides of the
// line visibly disagreed.
//
// `scale` resizes the field and its DRIFT together.
//
// The drift is a fixed distance per second, which is the right thing at the
// frequency it was tuned for and the wrong thing an octave away from it:
// enlarge the pattern sixfold and that same distance crosses a feature six
// times faster, so a swell meant to take half a minute to pass boils in three.
// It was measured doing exactly that — the shoreline's wobble profile went
// from a correlation of 0.44 across 1.7 s to -0.03 across 3.4 s, which is a
// pattern with no continuity in it at all.
//
// Scaling space and time together keeps a feature's travel per second
// proportional to its own size, so one field can serve a churn at the
// waterline and a swell along the far edge without either one having to be
// re-timed by hand. At `scale` 1 it is bit-for-bit what stood here, which is
// what `foam_noise_at` is: the callers that pre-scale their own coordinate ask
// for the field at its own size and its own speed, and are untouched.
fn foam_noise_scaled(anchored: vec2<f32>, scale: f32) -> f32 {
    let time = env.params0.x;
    let p = anchored * 0.75 * scale;
    return textureSampleLevel(
        t_foam_noise,
        s_displacement,
        vec2<f32>(p.x + scale * time / 90.0, p.y - scale * time / 110.0),
        0.0,
    ).r;
}

fn foam_noise_at(anchored: vec2<f32>) -> f32 {
    return foam_noise_scaled(anchored, 1.0);
}

// One virtual pixel in screen v — the height of a cell of the grid
// `pixelize_uv` snaps to, or one real pixel when pixelization is off.
fn virtual_pixel_v() -> f32 {
    let res_y = max(env.params1.w, 1.0);
    if (env.params3.x < 0.5) {
        return 1.0 / res_y;
    }
    let virtual_height = max(env.params3.y, 1.0);
    return max(res_y / virtual_height, 1.0) / res_y;
}

// A screen v snapped to the middle of its virtual-pixel row — `pixelize_uv`'s
// vertical half, for the taps that are derived from the uniforms rather than
// from `uv` and so never went through it.
fn snap_v(v: f32) -> f32 {
    let res_y = max(env.params1.w, 1.0);
    let cell = max(virtual_pixel_v() * res_y, 1.0);
    return (floor(v * res_y / cell) + 0.5) * cell / res_y;
}

// A few soft parallel beams of sunlight, as a function of `across` alone —
// see the shaft constants for why this is a sliced noise rather than a
// ridged one, and for what each number does.
//
// Everything here is anchored in the water: the coordinate is world units,
// the drift is world units per second, and the walk through the tile is
// scaled by `SHAFT_SCALE` alongside it, so a beam's travel and its lifetime
// stay tied to its own size the way `foam_noise_scaled` ties the foam's.
fn shaft_field(across: f32) -> f32 {
    let t = env.params0.x;
    let travelled = across + t * SHAFT_DRIFT_WORLD;

    let u = travelled * SHAFT_SCALE;
    let beam_noise = textureSampleLevel(
        t_foam_noise,
        s_displacement,
        vec2<f32>(
            u,
            SHAFT_PHASE + u * SHAFT_SLOPE + t * SHAFT_SCALE * SHAFT_BREATH_WORLD,
        ),
        0.0,
    ).r;
    let beam = smoothstep(
        SHAFT_CUT,
        SHAFT_CUT + SHAFT_SOFT,
        (beam_noise - FOAM_NOISE_MID) / FOAM_NOISE_SPREAD,
    );

    let a = travelled * SHAFT_AMP_SCALE;
    let amp_noise = textureSampleLevel(
        t_foam_noise,
        s_displacement,
        vec2<f32>(
            a,
            SHAFT_AMP_PHASE + a * SHAFT_AMP_SLOPE
                + t * SHAFT_AMP_SCALE * SHAFT_AMP_BREATH_WORLD,
        ),
        0.0,
    ).r;
    let amp_u = (amp_noise - FOAM_NOISE_MID) / FOAM_NOISE_SPREAD;
    let amp = mix(
        SHAFT_AMP_FLOOR,
        1.0,
        saturate((amp_u + SHAFT_AMP_RANGE) / (2.0 * SHAFT_AMP_RANGE)),
    );

    return beam * amp;
}

// The net of focused sunlight at the sheet — see `CAUSTIC_NET_SCALE` for what
// it is, why it is not `ridges`, and why it lies flat.
//
// `across` is the caustics' own banded coordinate in world units and `along`
// the signed world distance from the waterline, so one call serves the topside
// band and the underside of the same sheet, and the net does not change hands
// at the line.
fn caustic_net(across: f32, along: f32, strength: f32) -> f32 {
    let t = env.params0.x;
    let p = vec2<f32>(across, along * CAUSTIC_NET_STRETCH) * CAUSTIC_NET_SCALE;
    // The drift is a world speed carried into the net's own sample space, so a
    // filament's travel per second stays tied to its size — see
    // `CAUSTIC_NET_DRIFT`.
    let step = t * CAUSTIC_NET_DRIFT * CAUSTIC_NET_SCALE;
    let a = textureSampleLevel(
        t_displacement,
        s_displacement,
        p + vec2<f32>(step, step * 0.6),
        0.0,
    ).r;
    let leaning = vec2<f32>(p.x, p.y + p.x * CAUSTIC_NET_SECOND_SLOPE);
    let b = textureSampleLevel(
        t_displacement,
        s_displacement,
        leaning * CAUSTIC_NET_SECOND - vec2<f32>(step * 0.7, step * 0.35),
        0.0,
    ).g;
    let net = pow(saturate(1.0 - abs(a - b) * CAUSTIC_NET_SEAM), CAUSTIC_NET_SHARPNESS);

    let group_x = across + t * CAUSTIC_NET_GROUP_DRIFT;
    let group_p = vec2<f32>(group_x, along + group_x * CAUSTIC_NET_GROUP_SLOPE);
    let group_noise = foam_noise_scaled(group_p, CAUSTIC_NET_GROUP_SCALE);
    let group_u = (group_noise - FOAM_NOISE_MID) / FOAM_NOISE_SPREAD;
    let group = mix(
        CAUSTIC_NET_GROUP_FLOOR,
        1.0,
        saturate((group_u + CAUSTIC_NET_GROUP_RANGE) / (2.0 * CAUSTIC_NET_GROUP_RANGE)),
    );
    return net * group * strength;
}

// The water body at a point: the scene behind it, absorbed and closed over
// by the water in front, plus the sunlight the water is carrying.
//
// `depth` is world units below the surface and `world_x` world units across,
// both so the pattern belongs to the water and not to the frame.
fn water_body(scene: vec3<f32>, depth: f32, world_x: f32, surface: vec3<f32>) -> vec3<f32> {
    return water_body_textured(scene, depth, world_x, surface, 1.0);
}

// The same body with its VOLUMETRIC content dialled: the caustic net on the
// scene behind, the suspended mottle and the shafts in the volume, all three
// scaled by `volume`. At 1 this is `water_body` and nothing else — the two
// under-water paths and both faces of the underside call it that way — and at 0
// it is the absorption, the cover and the hue with no pattern in them, which is
// what a surface seen from ABOVE is allowed to borrow from the water under it.
// See `SURFACE_BODY_TEXTURE_START`.
fn water_body_textured(
    scene: vec3<f32>,
    depth: f32,
    world_x: f32,
    surface: vec3<f32>,
    volume: f32,
) -> vec3<f32> {
    let d = max(depth, 0.0);
    // **`WATER_TINT` is a scattering albedo, not a colour.** What the body
    // sends back is that albedo times the light falling on it, and without
    // the second half the water kept full daylight blue at midnight under
    // heavy cloud — a lake glowing in the dark under a black sky. The
    // absorption curve below says how much of the light survives the DEPTH;
    // this says how much there was to begin with, and nothing else in the
    // pass was carrying it.
    let lit_tint = WATER_TINT * env.ambient.rgb * WATER_LIGHT_GAIN;
    // What is left of the daylight after `d` of water. Everything below
    // rides this: the body's colour, the scene behind, the caustics.
    let light = exp(-WATER_ABSORB * d);
    // How much of the scene behind is still reaching the eye.
    let cover = mix(WATER_MIN_COVER, 1.0, 1.0 - exp(-WATER_TURBIDITY * d));
    // A beam's sideways travel per unit of depth, after refraction. Zero
    // with the sun overhead. `across` is constant along a beam and is what
    // both the caustics and the shafts are banded on.
    //
    // Banded on the SIGNED depth, not the clamped one, so a beam keeps its
    // line where the band runs above the sea level — which is the underside,
    // seen from below. Clamping there would stand every beam vertical for
    // the height of that band and then kink it at the waterline. Above the
    // surface seen from ABOVE this cannot show: the only row with a negative
    // depth is the one the waterline itself falls inside, at most half a
    // virtual pixel of it, and the body is mixed into that row at zero weight.
    let drift = refracted_drift();
    let across = world_x - depth * drift;

    // Caustics, ADDED to the scene the light reaches — see the constants.
    let caustic = ridges(
        vec2<f32>(across, d * 0.30),
        CAUSTIC_SCALE,
        CAUSTIC_SPEED,
        CAUSTIC_SHARPNESS,
    ) * exp(-d / CAUSTIC_DEPTH_WORLD) * smoothstep(0.0, CAUSTIC_RAMP_WORLD, d);
    // **Coloured by the light coming in, not by the backdrop.** `surface` is
    // the scene above the waterline at this column, and where that is a
    // headland rather than sky it took this term and the shafts below to
    // nothing — the one place a beam of light most needs to be seen is against
    // something dark. See `sun_light`.
    let lit_scene = scene * light
        + sun_light(surface) * light * (caustic * CAUSTIC_STRENGTH * volume);

    // The water itself. Its colour starts where the surface above it is and
    // travels to the water's own over `WATER_HUE_DEPTH`, so the two bands
    // meet at the same colour instead of across a seam.
    let shallow = mix(surface, lit_tint, WATER_SURFACE_MIX);
    let t = env.params0.x;
    let mottle = textureSampleLevel(
        t_foam_noise,
        s_displacement,
        vec2<f32>(across, d) * WATER_MOTTLE_SCALE
            + vec2<f32>(t * WATER_MOTTLE_SPEED, t * WATER_MOTTLE_SPEED * 0.4),
        0.0,
    ).r;
    let body = mix(shallow, lit_tint, saturate(d / WATER_HUE_DEPTH)) * light
        * (1.0 + (mottle - 0.5) * 2.0 * WATER_MOTTLE_AMOUNT * volume);
    var result = mix(lit_scene, body, cover);

    // Shafts, in the volume. Banded on `across` alone so a band runs the
    // whole way down a beam instead of breaking into patches.
    //
    // **The ramp is only owed from above.** What it buys is a beam that does
    // not begin abruptly: seen from above, the waterline is the top of the
    // water and a full-strength banded pattern starting there is a hard edge
    // with nothing over it, which is the vertical striping the ramp was
    // introduced to kill. Seen from below, the beams do not begin at that
    // line at all — they carry on up into the underside band, on the same
    // `across` above the sea level as below it, and the ramp would instead
    // carve a dark gap around the one row where the light is strongest.
    let born = select(smoothstep(0.0, SHAFT_RAMP_WORLD, d), 1.0, viewing_from_below());
    let shaft = shaft_field(across) * exp(-d / SHAFT_DEPTH_WORLD) * born;
    // Tinted by the daylight that is left at this depth, so a shaft belongs to
    // the frame's light rather than being a white streak laid over it — and by
    // the LIGHT rather than by the backdrop, which is the whole of why these
    // were invisible in a world with terrain in it. See `sun_light`.
    result += sun_light(surface) * light * (shaft * SHAFT_STRENGTH * volume);

    return result;
}

// ── The surface, seen from below ───────────────────────────────────────
//
// The band above the waterline when the screen centre is under the water:
// the same sheet the topside band draws, from the other side. It used to be
// `water_body` at depth zero and nothing else, which is a defensible colour
// and no surface at all — a flat wash over the top of the frame with the air
// showing through it, motionless, with nothing to say the thing overhead was
// water rather than a tint.
//
// What makes it a membrane is that it carries the sheet's own ripple. From
// above the ripple wobbles a mirror; from below it wobbles a window, and
// what shows through is displaced by the same field on the same schedule.
// One sheet, two faces.
//
// **The displacement is larger on this side.** Off a tilted mirror a ray
// deviates by twice the tilt; through a tilted interface, by less than half
// of it — so a naive port of the topside amount would be too weak, not too
// strong. What buys it back is that from underneath the entire sky is folded
// into Snell's 97° window, and a tilt that moves the view a little in angle
// moves it a long way across a fold that steep. The gain is that fold,
// standing in for a refraction this pass has no depth to compute properly.
const UNDERSIDE_REFRACT_GAIN: f32 = 2.2;
// **The bright net on the underside of the sheet.** It is the caustics' own
// field — the same ridges, the same drift — because it is the same cause seen
// one step earlier: where the ripples focus light into a net on the seabed,
// they are already gathering it here, and the sky folded into the window
// behind them is what gets gathered. Sharing the generator is the point; a
// second pattern of its own would slide against the caustics below it and give
// away that they were never the same light.
//
// It stood at 0.30 of `surface_tone`, which is a hint of a hatching, and the
// reference it was written for is not a hint: looking up from under the water
// the net is the most conspicuous structure in the frame after Snell's window
// itself — thin white filaments wandering over the whole ceiling. So it takes
// the sharpened, grouped `caustic_net` and a strength that lets those
// filaments read, and it is lit by `sun_light` rather than by the tone, so it
// is there against a dark headland and gone at midnight.
//
// **Where it sits along the band is physics and not taste.** `across_band` is
// 1 under the window, where the light is coming in and the net is at its
// brightest, and 0 at the grazing end, where the sheet has stopped showing the
// sky at all and is a mirror of the water below. A net painted on a mirror is
// the one thing this band must not become, so the curve keeps the net in the
// window's half and lets it die before the foam and the waterline.
const UNDERSIDE_GLITTER_STRENGTH: f32 = 1.2;
const UNDERSIDE_GLITTER_CURVE: f32 = 1.2;
// How far the band has travelled onto the body by the time it reaches the
// waterline — the topside's `SURFACE_BODY_MIX` from the other side. 1 = the
// two sides of that row are the same colour by construction, which is the
// only setting that closes the seam rather than narrowing it.
const UNDERSIDE_BODY_MIX: f32 = 1.0;
// **Where along the band that handover happens.** It used to be linear, and
// linear is why the underside read as fog: three quarters of the way down the
// band you are already three quarters of the way onto the landing row, so most
// of what should be a membrane showing the sky was instead one row of scene
// smeared flat across it. At night that row is a pale warm grey — brighter and
// far less blue than the night sky — and the result was a bright, hueless wash
// with the foam sitting in it as dark smudges.
//
// The handover belongs at the grazing END of the band, not spread over it, and
// for the same reason the topside's `REFLECT_SKY_CURVE` puts its compression
// at one end: the sight line only lies down past the critical angle in the
// last stretch before the waterline. Below that it is still a window, and a
// window shows what is behind it. The curve keeps the membrane's own colour —
// the sky, dark and blue at night — over most of the band and closes onto the
// body hard at the line, so the seam stays shut and the fog goes.
//
// It is steep because the foam strip now covers the last stretch before the
// waterline with a solid edge, so nothing about the seam depends on this
// handover being gentle any more — and every row it can be pulled off is a row
// of the pale wash that was burying the waterline at night.
const UNDERSIDE_BODY_CURVE: f32 = 6.0;

// ── Snell's window, and the mirror outside it ──────────────────────────
//
// **From under the water, most of the surface is not a window at all.**
// Everything the sky sends down is squeezed into a cone about 48.6° from the
// vertical — the whole hemisphere, horizon to horizon, folded into one patch
// overhead — and outside that cone the sheet is a MIRROR of the world under
// the water. The reflected share is what Fresnel says everywhere below the
// critical angle and is simply everything above it, so the shape of the thing
// is one curve rising toward grazing, with the critical angle as the point it
// has finished rising.
//
// The band is that entire view compressed into a strip, so the progression
// runs along it. At the screen-shoreline the sight line is steepest and looks
// up through the window, which is the membrane those rows already draw. Toward
// the waterline the sheet turns to silver and shows the terrain, the props and
// the seabed BELOW the waterline reflected back down. And the last
// rows before the waterline hand over to the body beyond it
// (`UNDERSIDE_BODY_CURVE`), which is the same statement about the grazing
// limit made one step further on — the mirror at that end is already sampling
// the row the landing samples, so the two now agree by construction where they
// used to be a wash meeting a colour.
//
// **The handover is a ramp across the whole band, and the first version of it
// was a cut.** It stood as a smoothstep from 0.62 to 0.78 of `across_band` —
// "narrow and soft", argued for on the grounds that a critical angle is
// physically a step and the eye reads a rapid change as a boundary. The user
// read it as a boundary, which is exactly what it was: sixteen hundredths of a
// band is nine screen rows, and the two sides of it are the brightest and the
// darkest things in the band — warm sky against deep water. A high-contrast
// change over nine rows is a line, whatever the curve on it says.
//
// Worse, that line could not be straight and could not be smooth. `shore_v`
// carries the shoreline's swell and is snapped to the virtual-pixel grid, so
// every row derived from it inherits both; a boundary pinned to a share of the
// band therefore stepped up and down a virtual pixel at a time across the
// frame, and the crossing came out as a comb of vertical dashes hanging under
// a ragged edge.
//
// So the mirror is not a zone with a border. It is a share that rises from
// almost nothing overhead to all of it at the grazing end — Fresnel's own
// shape, which is what the critical angle is the limit of — smoothstepped so
// the slope is ZERO at both ends of the band and never exceeds 1.5 per band
// anywhere in the middle. There is no row where the handover can be pointed
// at, because there is no row where it is happening more than anywhere else.
//
// `FULL` is where along the band it has become the mirror entirely. Short of 1
// so the last rows, which the foam and the landing own, are a settled mirror
// rather than a curve still moving.
const UNDERSIDE_MIRROR_FULL: f32 = 0.95;

// `shore_v` is passed in rather than recomputed. It carries a per-column
// wobble and a snap to the virtual-pixel grid that only the caller can apply
// once, and this band's own coordinate is measured from it — a second reading
// of `screen_shoreline_v` here would put a straight edge under a wavy line.
fn underside(
    uv: vec2<f32>,
    shore_v: f32,
    depth_world: f32,
    world_x: f32,
    tone: vec3<f32>,
) -> vec3<f32> {
    let water_v = env.params0.y;
    // The band's own coordinate: 0 at the waterline, 1 at the
    // screen-shoreline. The topside's `surface_depth` mirrored through the
    // line, and it ramps for the topside's reason — a sheet seen edge-on
    // shows none of its tilt, and the waterline is where this band and the
    // body below it have to meet without a seam.
    let band_v = max(water_v - shore_v, 1.0e-4);
    let across_band = saturate((water_v - uv.y) / band_v);
    let ripple = ripple_at(uv, water_v, env.params0.w, across_band * UNDERSIDE_REFRACT_GAIN);
    // What shows through, displaced by the sheet — and never taken from
    // below the waterline. Past that line the scene is the world UNDER the
    // water, and a ripple that reaches across it drags the seabed up into
    // the air in smears that swim with the current.
    let through = vec2<f32>(
        uv.x - ripple.offset.x,
        min(uv.y - ripple.offset.y, water_v),
    );
    let seen = textureSampleLevel(
        t_scene,
        s_scene,
        clamp(through, vec2<f32>(0.0), vec2<f32>(1.0)),
        0.0,
    ).rgb;
    let membrane = water_body(seen, depth_world, world_x, tone);

    // **The first row of honest water, and everything below hangs off it.**
    // Past the sky's overshoot and half a virtual pixel further, so the tap can
    // neither straddle the waterline nor land in the rows where `sky.wgsl` is
    // still drawing — and snapped to the virtual-pixel grid, because it is a
    // NEAREST tap. `water_v` is a continuous uniform that slides a fraction of
    // a pixel every frame the camera eases vertically, while every band edge in
    // this pass is compared against the snapped `uv`; an unsnapped row crossed
    // from one scene row to the next on its own schedule, several times per
    // virtual pixel of camera travel, and appeared as a sparse row of specks at
    // the waterline that swapped contents while everything around them held
    // still. On the grid it changes when its neighbours change.
    let landing_row = snap_v(water_v + SKY_OVERSHOOT_V + virtual_pixel_v() * 0.5);

    // **Outside the window the sheet is silver.** The scene at the row mirrored
    // across the waterline — which always lands BELOW it, in the water — read
    // back up into the band, so the terrain under the surface repeats upside
    // down on the underside of it.
    //
    // *The same sheet does the wobbling, with the sign of a reflection.* The
    // window displaces what shows through by `-offset`; a mirror deviates a ray
    // the other way, and the mirrored coordinate has already flipped `v`, so
    // both arguments land on the same answer — `+offset` here. It is the one
    // `ripple` this band took, not a second field, for the reason there is only
    // one `ripple_at` in the file: a sheet whose window and whose mirror
    // rippled differently would be two sheets.
    //
    // *And it is guarded at the waterline.* A tilt large enough to take the tap
    // back ABOVE the line would mirror the sky into itself — the one thing this
    // whole entry is about not doing — so the row is clamped to the first row of
    // water, the same clamp `through` makes in the opposite direction. At the
    // grazing end the mirror is therefore reading exactly the row `landing`
    // reads, which is why the two ends of this band now meet without a step.
    let mirror_v = max(2.0 * water_v - uv.y + ripple.offset.y, landing_row);
    let mirror_uv = clamp(
        vec2<f32>(uv.x + ripple.offset.x, mirror_v),
        vec2<f32>(0.0),
        vec2<f32>(1.0),
    );
    let mirror_scene = textureSampleLevel(t_scene, s_scene, mirror_uv, 0.0).rgb;
    // **At the depth of the REFLECTED path, not at this row's own.** This row's
    // depth is negative — it is above the waterline — and what the eye is
    // looking at down that path is the water at the mirrored row, which is this
    // row's depth with its sign turned round.
    //
    // **The ripple moves the tap and not the depth, and that is not a
    // shortcut.** Taking the depth off the DISPLACED row was the first version
    // and it printed as vertical grain through the whole mirror: the offset is
    // worth a dozen screen rows, which at this scale is the better part of a
    // world unit, and absorption over a world unit of water is tens of percent
    // per channel. So neighbouring columns came out at visibly different
    // brightnesses for no reason the eye could attach to a shape — the
    // displacement field is sampled at LOD 0 well past its Nyquist here, so
    // what varies column to column is aliasing, not a wave. The wobble belongs
    // to WHAT the mirror shows; how much water the light crossed on the way is
    // a property of the row, and the topside says the same thing when it
    // evaluates `body_at_line` at its own row's depth rather than at the
    // mirrored one's.
    let mirror_depth = max(-depth_world, 0.0);
    let mirrored = water_body(mirror_scene, mirror_depth, world_x, tone);

    // Window overhead, mirror at the grazing end, and the whole band spent
    // getting from one to the other. `across_band` is 1 at the
    // screen-shoreline and 0 at the waterline, so `grazing` is how far the
    // sight line has laid down — and the mirror's share is a smooth function
    // of it with no edge in it anywhere. See `UNDERSIDE_MIRROR_FULL`.
    let grazing = 1.0 - across_band;
    let mirror_share = smoothstep(0.0, UNDERSIDE_MIRROR_FULL, grazing);
    var result = mix(membrane, mirrored, mirror_share);

    // The glitter, on the SIGNED depth so its net is the continuation of the
    // caustics' net rather than a second one starting at the line, and faded
    // out at the waterline where the body's own caustics are still ramping
    // in — the two have to hand over across that row, not stack on it.
    let glitter = caustic_net(
        world_x - depth_world * refracted_drift(),
        depth_world,
        UNDERSIDE_GLITTER_STRENGTH * pow(across_band, UNDERSIDE_GLITTER_CURVE),
    );
    result += sun_light(tone) * glitter;

    // **The last rows are the body beyond them, and this is the grazing limit
    // stated once more.** Past the critical angle the sheet is already a
    // mirror; keep going and the sight line lies down until the mirror itself
    // is edge-on and there is nothing left of the surface to see — only the
    // water past it, which is exactly what the body on the far side of that row
    // is already drawing.
    //
    // So the band lands on that body rather than on a colour of its own: the
    // row nearest the waterline IS the body's first row, sampled where the body
    // samples it, so the two match by construction rather than by tuning. This
    // was the leading edge of the mirror above and it is now its far end —
    // straight and undisplaced where the mirror wobbles, which is what a plane
    // seen edge-on shows of its own tilt.
    // **And past the waterline it is this row, not that one.** The band runs a
    // little BELOW the line — `surface_bottom` hands it the rows `sky.wgsl`
    // overshoots into, so no bare row can ever open up between the two passes —
    // and over those rows the landing was still reading `landing_row` at depth
    // zero. Which is a stretched copy of one row of scene, unabsorbed, laid
    // across water that the body on the far side of it draws from its own row
    // at its own depth: two formulas for the same water, meeting inside the
    // frame. It printed as a flat warm bar a virtual pixel tall under the foam,
    // a local maximum in red between the mirror above it and the body below,
    // and it moved as the camera did, because which rows the overshoot claims
    // depends on where the waterline falls inside its own pixel.
    //
    // Both guards are `max`es against the row itself, so every row ABOVE the
    // waterline is bit-for-bit what it was: up there `uv.y` is smaller than
    // `landing_row` and `depth_world` is negative, and each max returns exactly
    // what stood here.
    let landing_scene = textureSampleLevel(
        t_scene,
        s_scene,
        vec2<f32>(uv.x, min(max(landing_row, uv.y), 1.0)),
        0.0,
    ).rgb;
    // At the depth that row has, which is zero to within a pixel. Evaluating
    // the body at the band's OWN depth is the tempting move and it is wrong
    // twice over here: the band's depth is negative, and it is the waterline
    // the band has to agree with, not itself.
    let landing = water_body(landing_scene, max(depth_world, 0.0), world_x, tone);
    return mix(
        result,
        landing,
        UNDERSIDE_BODY_MIX * pow(1.0 - across_band, UNDERSIDE_BODY_CURVE),
    );
}

// ── The churn at the waterline, seen from below ────────────────────────
//
// Seen from above the water breaks white where the sheet crests and along
// the edge that meets the air, and the topside band draws both. Seen from
// below there was nothing at all: `surface_top` skips the edge foam on this
// side and the underside carried no foam term, so the brightest thing at the
// waterline was one scene row stretched up the band — a sparse line of specks
// with no churn in it, which is not what surf looks like from underneath.
//
// From under it, breaking water is a lit ceiling: a broad bright strip along
// the line, holed rather than flecked, because a wave that has broken carries
// bubbles for a hand's width in every direction and you are looking at the
// underside of that whole raft rather than at its rim.
//
// Three things follow from that, and each is a constant below.
//
// *It is a WORLD width, not a screen one.* The raft of bubbles is a physical
// thickness of water, so it has to keep its size when the camera zooms and
// keep its place when the camera climbs. `depth_world` is already the signed
// distance from the waterline in world units, so the strip is a function of
// that and nothing else.
//
// *It reaches UP from the line and stops dead at it.* The bubbles rise, and
// more to the point the thing being looked at is the underside of the sheet:
// the whole raft is between the eye and the air, which on screen is the band
// ABOVE the waterline when you are under the water.
//
// **This used to cross the line, and crossing it was the mistake.** The
// argument was that a hard edge through the middle of the feature meant to
// hide the seam would show — and it was the wrong thing to want. Seen from
// above, the waterline is the crispest edge in the frame, air against water,
// and it has to stay that crisp when the camera drops below it. A raft
// straddling the line put ragged grey on both sides of it and turned the one
// boundary that says where the water surface IS into a soft zone you have to
// hunt for. The strip now ends exactly at the line, which gives that boundary
// back: torn churn above, clean water below, nothing across it.
const UNDERSIDE_FOAM_UP_WORLD: f32 = 0.85;
// And the last sliver against the line is not torn at all. The noise that
// breaks the raft into holes would otherwise break the edge itself into
// dashes, which is a dotted waterline rather than a crisp one. Solid for this
// much of a world unit above the line, then the tearing fades in — about a
// virtual pixel at zoom 1, so it reads as an edge and not as a second band.
const UNDERSIDE_FOAM_SOLID_WORLD: f32 = 0.16;
// A second octave of the same field. One octave alone comes out in lumps a
// sixth of the screen across and reads as a painted ribbon: the topside's
// noise is scaled to mottle an open surface, and the churn along a broken
// line is finer than that. This is the same texture on the same anchored
// coordinate at a few times the frequency — an octave of the one generator,
// not a second pattern, so nothing slides against the topside's foam.
const UNDERSIDE_FOAM_DETAIL_SCALE: f32 = 3.1;
const UNDERSIDE_FOAM_DETAIL_MIX: f32 = 0.5;
// How sharply the noise crosses from water to foam. Narrow, because foam has
// an edge; not zero, because a pixel grid this coarse would stair-step it.
const UNDERSIDE_FOAM_SOFT: f32 = 0.045;
// Where the shared noise counts as foam. Read against what the texture
// actually returns and not against 0..1 — see `FOAM_NOISE_MID` beside the
// generator. `CUT` sits about a quarter of the way up the field, so the strip
// comes out mostly covered with holes torn in it; the ragged edge below
// measures its wander from the field's median.
const UNDERSIDE_FOAM_CUT: f32 = 0.195;
// How far the strip's edge wanders, in world units, as the noise runs above
// and below its median.
//
// **The outline of a raft is a big shape; its holes are small — and this drew
// both off the same sample.** The argument for sharing it was that a column
// thin on foam should also be a column where the raft does not reach as far,
// which is true and is not what sharing that sample bought. `foam_noise_at`
// is asked for at a frequency where the texture is minified past its Nyquist
// and sampled at LOD 0, so what comes back column to column is aliasing:
// this edge did not undulate, it fizzed, and pushing the distance around by a
// per-pixel number turned the last stretch of the strip into a field of
// one-pixel flecks. Measured in the menu at `0 -7` noon, the eight screen rows
// above the waterline carried a high-frequency energy of 16-22 summed channels
// against 0.6 for the water below the line, decorrelating in a single virtual
// pixel — which is the definition of dither and not of foam.
//
// So the OUTLINE takes the same field at a raft's own size, through
// `foam_noise_scaled` so its drift slows to match — the treatment the
// shoreline's swell already gets from this generator, and the reason that
// function exists. The holes keep the fine octave. They are still one raft,
// because the fine field is an octave of the coarse one and its flecks
// therefore sit inside the shape the coarse one draws.
const UNDERSIDE_FOAM_EDGE_SCALE: f32 = 0.28;
const UNDERSIDE_FOAM_RAGGED_WORLD: f32 = 1.1;
// **And the holes stop before the top edge, for the reason they stop before
// the bottom one.** `SOLID_WORLD` keeps them off the waterline because a
// boundary with holes punched through it is a dotted line rather than a crisp
// one. The top of the strip is a boundary too — against clean water instead of
// against air — and it was left torn. Over the pale membrane that used to
// stand behind it the flecks read as churn; over the mirror they read as
// dither, which is what they always were. Past this share of the reach the
// tearing eases out and the raft thins as an unbroken veil, whose own edge
// still wanders on the coarse field and so is never a ruled horizontal.
const UNDERSIDE_FOAM_TEAR_REACH: f32 = 0.40;
// How white the strip goes at its core. Short of 1 so the water's own colour
// still shows through the churn — foam is air in water, not paint on it.
const UNDERSIDE_FOAM_ALPHA: f32 = 0.85;

fn underside_foam(uv: vec2<f32>, depth_world: f32, camera_x: f32) -> f32 {
    // How far above the waterline this row is, in world units. Negative depth
    // is the membrane side; at or past the line there is no foam at all, and
    // that hard stop IS the waterline.
    let up = -depth_world;
    if (up <= 0.0) {
        return 0.0;
    }
    let anchored = anchored_at(uv, env.params0.y, camera_x);
    let noise = mix(
        foam_noise_at(anchored),
        foam_noise_at(anchored * UNDERSIDE_FOAM_DETAIL_SCALE),
        UNDERSIDE_FOAM_DETAIL_MIX,
    );
    // **The noise moves the EDGE, it does not dim the strip.** Multiplying a
    // broken pattern by a distance fade leaves the fade's own shape showing:
    // the pattern dims, but it dims along a ruled line across the frame, and
    // a raft of foam never has one. Raising the noise THRESHOLD with distance
    // instead frays the edge properly but has no end to it — past the reach
    // the cut stops climbing and the top of the field still crosses it, which
    // put flecks of foam across the whole deep column. Pushing the DISTANCE
    // around does both: the edge lands wherever the noise says, and the fade
    // still closes hard at the reach because it is the same fade.
    //
    // On the coarse field, though, and not on the one that tears the holes —
    // see `UNDERSIDE_FOAM_EDGE_SCALE` for what a per-pixel number does to an
    // edge.
    let outline = foam_noise_scaled(anchored, UNDERSIDE_FOAM_EDGE_SCALE);
    let wander = (outline - FOAM_NOISE_MID) * UNDERSIDE_FOAM_RAGGED_WORLD;
    let ragged = max(up - wander, 0.0);
    // How far up its own reach this column's raft has got: 0 against the line,
    // 1 where it ends. Both the thinning and the tearing are read off it, so
    // they follow the raft rather than the frame.
    let along = saturate(ragged / max(UNDERSIDE_FOAM_UP_WORLD, 1.0e-4));
    // Flat-topped at the line and easing to nothing at the reach, so the
    // strip has a body rather than a peak — a raft of bubbles seen edge-on
    // has no single brightest row.
    let profile = 1.0 - smoothstep(0.0, 1.0, along);
    let broken = smoothstep(
        UNDERSIDE_FOAM_CUT,
        UNDERSIDE_FOAM_CUT + UNDERSIDE_FOAM_SOFT,
        noise,
    );
    // Solid against the line, torn through the body, and solid again as it
    // thins. The holes are what make the raft read as churn rather than as a
    // painted band, and they are exactly what must not reach either of its
    // edges: a boundary with holes punched through it is a dotted line, and
    // both ends of this strip are boundaries — the waterline below it and
    // clean water above.
    let breakup = mix(
        1.0,
        broken,
        smoothstep(0.0, UNDERSIDE_FOAM_SOLID_WORLD, up)
            * (1.0 - smoothstep(UNDERSIDE_FOAM_TEAR_REACH, 1.0, along)),
    );
    return profile * breakup * UNDERSIDE_FOAM_ALPHA;
}

// ── Foam patches on the open surface ───────────────────────────────────
//
// What breaks the surface band's mirror up: sparse rafts of foam lying ON the
// water, drifting with it. Not the crest foam, which is the sheet's own tilt
// going white where two displacement maps peak together and is therefore tied
// to the ripple's frequency; and not the edge foam, which is a strip along the
// waterline. This is the slow, cloud-scale thing between them, and the band
// wants very little of it — a mirror with occasional white on it, not a froth.
//
// **The term that used to stand here was dead.** It cut the shared field at
// `smoothstep(0.58, 0.82, n)`, which is above everything the field can return
// (see `FOAM_NOISE_MID`), so the surface band has been carrying a mirror with
// no foam patches in it at all rather than the mottled one this was written
// for. The cut is stated in half-spreads above the median now, which is the
// one form in this file that cannot silently miss the field.
//
// Two octaves, because a single one comes out in round lumps that read as
// paint rather than as foam — the same lesson the churn at the waterline
// taught. The finer one takes the COARSE one's clock: `foam_noise_scaled`
// moves a field a fixed distance per second in its own sample space, so
// asking for the detail at the patch's scale leaves it drifting slower across
// the world than the patch it breaks. That difference is the whole of the
// pattern's evolution — matched clocks would translate the two together and
// give a rigid stencil sliding past the camera, while a free-running detail
// octave boils. A few tens of seconds for a patch to reshape is what this is.
const SURFACE_FOAM_SCALE: f32 = 0.32;
const SURFACE_FOAM_DETAIL_SCALE: f32 = 2.6;
const SURFACE_FOAM_DETAIL_MIX: f32 = 0.25;
// How much the field is squashed vertically before it is cut.
//
// **A round patch in the anchored coordinate is a tall patch on screen, and
// tall is the one shape this cannot be.** `anchored_at` multiplies both axes
// by `TILING`, so one anchored unit is a full quarter of the screen's WIDTH
// and a quarter of its HEIGHT — 320 pixels against 180 at this window — and
// an isotropic blob comes out nearly twice as tall as it is wide. The band is
// a plane receding away from the camera, where the truth is the other way
// round: a raft of foam lying on it is foreshortened into a horizontal streak.
// Squashing the sample's `y` stretches the pattern along the band, which is
// also what stops a short band at a low camera from being crossed by columns.
const SURFACE_FOAM_SQUASH: f32 = 3.5;
// Where the field counts as a patch, in half-spreads above its median, and how
// softly it crosses. Well up the field's shoulder: this is the difference
// between occasional foam and a covered surface, and the reference look is
// mostly clear water.
const SURFACE_FOAM_CUT: f32 = 0.60;
const SURFACE_FOAM_SOFT: f32 = 0.35;
// Patches belong to the NEAR water. Across the band the sight line lies down
// until, at the waterline, it is grazing water a long way off — where real
// foam is packed below the size of a pixel and reads as a lightening of the
// water rather than as separate rafts, and where this band is doing its most
// valuable work as a mirror. So the patches fade out along the band and leave
// the far rows to the reflection and to the edge foam.
const SURFACE_FOAM_NEAR_START: f32 = 0.05;
const SURFACE_FOAM_NEAR_FULL: f32 = 0.70;
// How white a patch goes at its core. Foam is air in water: well short of
// covering what it lies on.
const SURFACE_FOAM_ALPHA: f32 = 0.65;
// The floor under a raft's colour, as a multiple of the luma of the water it
// covers — see `foam_over`. Gentler than the churn's at the waterline, which
// has to be the brightest thing in its frame; this one only has to stay on the
// pale side of the water, because a raft that goes darker than the band is a
// slick and not foam.
const SURFACE_FOAM_FLOOR: f32 = 2.0;

fn surface_foam(anchored: vec2<f32>, surface_depth: f32) -> f32 {
    let lying_flat = vec2<f32>(anchored.x, anchored.y * SURFACE_FOAM_SQUASH);
    let noise = mix(
        foam_noise_scaled(lying_flat, SURFACE_FOAM_SCALE),
        foam_noise_scaled(lying_flat * SURFACE_FOAM_DETAIL_SCALE, SURFACE_FOAM_SCALE),
        SURFACE_FOAM_DETAIL_MIX,
    );
    let above_median = (noise - FOAM_NOISE_MID) / FOAM_NOISE_SPREAD;
    let raft = smoothstep(
        SURFACE_FOAM_CUT,
        SURFACE_FOAM_CUT + SURFACE_FOAM_SOFT,
        above_median,
    );
    let near = smoothstep(SURFACE_FOAM_NEAR_START, SURFACE_FOAM_NEAR_FULL, surface_depth);
    return raft * near * SURFACE_FOAM_ALPHA;
}

// The swell along the screen-shoreline at this column, as an offset in screen
// v — see the constants above for why it is this field at this frequency.
//
// It is read on the row the line would sit at without it, so the wobble does
// not chase its own tail; a couple of virtual pixels of feedback would buy
// nothing a straight reading does not already give.
fn shoreline_wobble_v(uv_x: f32, base_shore_v: f32, camera_x: f32) -> f32 {
    let anchored = anchored_at(vec2<f32>(uv_x, base_shore_v), env.params0.y, camera_x);
    let time = env.params0.x;
    // Two trains on the sheet's own two clocks — see the constants above. The
    // carrier is the water's primary drift; the second train takes the detail
    // drift and walks across the field as it goes, so the sum travels with the
    // current while its crests rise and fall in place.
    let carrier = foam_noise_scaled(
        vec2<f32>(anchored.x + time / DISPLACEMENT_SPEED_DIVIDER, anchored.y),
        SHORELINE_WOBBLE_SCALE,
    );
    let second = foam_noise_scaled(
        vec2<f32>(
            anchored.x + time / DISPLACEMENT_DETAIL_SPEED_DIVIDER,
            anchored.y + time * SHORELINE_SWELL_BEAT,
        ),
        SHORELINE_WOBBLE_SCALE * SHORELINE_SWELL_TRAIN_SCALE,
    );
    // **Superposed, not averaged.** Two decorrelated trains blended together
    // cancel each other down to about two thirds of the height either one had,
    // and measured that way the swell lost a third of the wobble the user
    // explicitly kept — 1.21 virtual rows of standard deviation down to
    // 0.6-0.9. Waves do not average, they add: the carrier keeps its own
    // height and the second train rides on top of it, so where they agree the
    // swell stands taller and where they oppose it flattens. The clamp is
    // untouched, so the same ±`SHORELINE_WOBBLE_PX` bound holds as before.
    let swell = clamp(
        ((carrier - FOAM_NOISE_MID)
            + SHORELINE_SWELL_TRAIN_MIX * (second - FOAM_NOISE_MID))
            / FOAM_NOISE_SPREAD,
        -1.0,
        1.0,
    );
    let wobble = swell * SHORELINE_WOBBLE_PX * virtual_pixel_v();
    let limit = SHORELINE_WOBBLE_BAND_LIMIT * abs(base_shore_v - env.params0.y);
    return clamp(wobble, -limit, limit);
}

// What the sky itself paints at the waterline, in this pass's own terms.
//
// It is the fallback for `surface_tone` below, and reaching for
// `env.sky_bottom.rgb` raw — which is what stood here — was wrong three
// times over:
//
//   *the wrong space.* The uniform is an sRGB constant and everything in
//   this pass is linear; `WATER_TINT` is the same colour linearized once,
//   for the same reason. `sky.wgsl` linearizes with `pow(c, 2.2)`, so this
//   does too rather than inventing a second convention.
//
//   *the wrong brightness.* Nothing multiplied it by the ambient, so alone
//   in the frame it kept full daylight through the night — which is why the
//   pop it caused was worst at midnight, when every other term had dimmed
//   around it and this one had not.
//
//   *the wrong end of the gradient.* `sky.wgsl` pins the gradient's MIDPOINT
//   to the waterline (`params0.z` is the waterline's own v) and discards
//   every pixel below it. The colour the sky actually paints where the water
//   meets it is therefore `sky_mid`; `sky_bottom` is where a gradient that
//   is never drawn would have ended up, several shades off in hue.
fn horizon_tone() -> vec3<f32> {
    return pow(env.sky_mid.rgb, vec3<f32>(DISPLAY_GAMMA)) * env.ambient.rgb;
}

// A blend whose weight means on screen what it means on paper.
//
// **Coverage is an area; light is not proportional to area once the display
// curve has had it.** Half a row of white laid over a dark backdrop is half
// the LIGHT, and the sRGB encode this pass's target applies takes half the
// light about three quarters of the way up in brightness. So every
// partially-covered row of an antialiased line arrives three quarters lit
// instead of half, and a two-pixel line wears a grey fringe a pixel wide on
// each side of it. That fringe is what reads as a halo, and the line being too
// wide was never the cause: the blend was being done in the wrong space for
// the one quantity in this pass that is a SHAPE rather than an amount of light.
//
// So the line's partial rows are mixed where the eye reads them and the result
// is taken back to linear for the target. Nothing else in the pass uses this,
// because nothing else in the pass is a shape.
fn display_mix(under: vec3<f32>, over: vec3<f32>, t: f32) -> vec3<f32> {
    let encoded = mix(
        pow(max(under, vec3<f32>(0.0)), vec3<f32>(1.0 / DISPLAY_GAMMA)),
        pow(max(over, vec3<f32>(0.0)), vec3<f32>(1.0 / DISPLAY_GAMMA)),
        t,
    );
    return pow(encoded, vec3<f32>(DISPLAY_GAMMA));
}

// How far above the waterline the tone is read, and over what distance the
// reading gives way to `horizon_tone`. Both in world units, so they mean the
// same thing at any zoom.
const SURFACE_TONE_ROW_WORLD: f32 = 0.4;
const SURFACE_TONE_FADE_WORLD: f32 = 3.0;

// The tone of the scene just above the waterline at this column — what the
// water is standing under. Sampled as a short blur so a hard edge up there
// (an island against sky) eases across the water rather than cutting a
// vertical line down it, and taken from a row that HUGS the line for the
// reason the haze's rows do: further up lands mid-scene and picks up
// whatever bright content happens to sit there.
fn surface_tone(uv_x: f32, sea_v: f32, v_per_world: f32) -> vec3<f32> {
    let row = sea_v - SURFACE_TONE_ROW_WORLD * v_per_world;
    // The taps must OVERLAP — the same rule the haze's blur is under, and
    // for the same reason. Five taps 23 px apart drew one ghost bar per tap
    // straight down the water, which is the vertical striping this replaces.
    var sum = vec3<f32>(0.0);
    for (var i = 0; i < 9; i = i + 1) {
        let sx = clamp(uv_x + (f32(i) - 4.0) * 0.006, 0.0, 1.0);
        let sy = clamp(row, 0.0, 1.0);
        sum += textureSampleLevel(t_scene, s_scene, vec2<f32>(sx, sy), 0.0).rgb;
    }
    // **The reading runs out before the waterline leaves the screen, and it
    // has to hand over gradually.** Once the sampled row clamps to the top,
    // the taps are reading water back into the water's own tone; the sky's
    // colour at the horizon is the honest answer there. But this tone is
    // what tints the shafts, the caustics and the body's shallow colour, so
    // switching to it on a threshold pops every one of them at once — the
    // jump a descending camera showed the instant the waterline cleared the
    // top of the frame. Fading over a few world units of the last visible
    // scene spends that change across a stretch of travel instead.
    let scene_left = smoothstep(0.0, SURFACE_TONE_FADE_WORLD * v_per_world, row);
    return mix(horizon_tone(), sum / 9.0, scene_left);
}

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

@vertex
fn vs_main(@builtin(vertex_index) index: u32) -> VertexOutput {
    let corner = vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u));
    var out: VertexOutput;
    out.clip_position = vec4<f32>(corner * 2.0 - vec2<f32>(1.0, 1.0), 0.0, 1.0);
    out.uv = vec2<f32>(corner.x, 1.0 - corner.y);
    return out;
}

// The screen-shoreline for this column, wobbled but NOT snapped.
//
// One place, because the two readings of it have to be the same curve: the
// bands snap this to the grid so their edges land on whole virtual pixels,
// and the drawn line antialiases against it unsnapped so its height is
// continuous. Two expressions would be a line that drifts off the boundary it
// is supposed to mark.
fn shoreline_smooth_v(uv_x: f32, camera_x: f32) -> f32 {
    let base = screen_shoreline_v(env.params0.y);
    return base + shoreline_wobble_v(uv_x, base, camera_x);
}

// Everything the water pass draws EXCEPT the screen-shoreline itself.
//
// The line used to be an early return at the top of this function, which is
// the only way to draw it when it is a whole snapped row: it either owns the
// row or it does not. An antialiased line owns a FRACTION of the rows it
// touches, so it has to be composited over the finished picture instead —
// which is what `fs_main` below does, and why this is a function of its own.
fn water_pass(in: VertexOutput) -> vec4<f32> {
    // The water *surface* (reflection, displacement, foam, waterline) is the
    // environment and snaps to the virtual-pixel grid. The pass-through scene
    // blit and the on-water sprites (player, bait, boats) are the gameplay
    // layer, so they keep their native crisp resolution.
    let uv = pixelize_uv(in.uv);
    let scene_uv = in.uv;
    // The flat sea level in screen space: the water's edge sits exactly at the
    // world water height, drawn in front of any terrain dipping below it.
    let base_sea_v = env.params0.y;
    let water_v = base_sea_v;
    let reflection_v = base_sea_v;
    let camera_x = env.params0.w;
    let reflection_strength = env.params2.x;
    let water_opacity = env.params2.y;

    let scene = textureSampleLevel(t_scene, s_scene, scene_uv, 0.0);

    // The three bands. Both edges are compared against the PIXELIZED uv, so
    // they land on the same virtual-pixel grid as the rest of the
    // environment rather than crawling a subpixel as the camera moves.
    //
    // **The screen-shoreline is computed once, wobbled once, snapped once,
    // and everything below reads that one number.** Both halves of that
    // sentence are load-bearing.
    //
    // *Once, because the line marks a band edge.* The drawn line is not an
    // overlay on a boundary — it IS the boundary, so a wobble applied to the
    // line alone would put a wavy stripe in front of a ruled seam and show
    // both. `surface_top`, `surface_bottom`, `band_v`, `surface_depth` and
    // the underside's own `across_band` all descend from this value, which is
    // why the underside is now HANDED the line rather than recomputing it.
    //
    // *Snapped, because a band edge is a band of colour.* `uv.y` has already
    // been snapped to the middle of its virtual-pixel row, and an edge tested
    // against it on a finer grid would crawl a subpixel as the camera eases.
    // The stepping this leaves in the boundary is hidden by the drawn line,
    // which straddles it two pixels wide and is not snapped at all.
    let shore_v = snap_v(shoreline_smooth_v(uv.x, camera_x));
    // Which line is on top says which side of the surface the screen centre
    // is on. Below it, the surface band is the UNDERSIDE, and it sits above
    // the waterline — over rows that would otherwise pass the scene through,
    // which is how the water comes to cover the air and the terrain in it.
    let from_below = viewing_from_below();
    // **Seen from above the water starts AT the waterline, on the grid.** The
    // row that CONTAINS the line belongs to the water — that is what claims the
    // sky's overshoot below — and every row above it passes the scene through
    // untouched, which is what makes the boundary an edge. It used to start a
    // little higher so the edge foam could be drawn over the air; see
    // `EDGE_FOAM_WORLD` for what that cost.
    //
    // Snapped, because `water_v` is a continuous uniform and `uv.y` is not: an
    // unsnapped comparison walks the boundary from one row to the next on its
    // own schedule while every other edge in this pass holds still.
    let waterline_row = snap_v(water_v);
    let surface_top = select(waterline_row, shore_v, from_below);
    // **The underside claims the sky's overshoot.** `sky.wgsl` draws down to
    // `water_v + SKY_OVERSHOOT_V` rather than stopping on the line, so that
    // rounding can never leave a bare row between the two passes. From above
    // nothing notices, because the body does not start until the
    // screen-shoreline, a long way below. From below the body starts AT the
    // waterline, lands inside that overshoot and shows daylight sky through
    // the first row of water — one bright line along the waterline, invisible
    // while the band above it was a pale wash and glaring the moment the band
    // graded down to meet it. The rows the sky overshot belong to the water,
    // so the water draws them.
    let surface_bottom = select(shore_v, water_v + SKY_OVERSHOOT_V, from_below);

    // Above everything, the scene passes through as it always did.
    if (uv.y < surface_top) {
        return scene;
    }
    // Beyond the surface, under water: the scene tinted by the body of the
    // water, at the same opacity the surface lays its reflection over. The
    // surface TREATMENT stops here — reflection, foam and haze are things
    // the water does AT its surface, and running them the rest of the way
    // down was the old behaviour, which made the whole lower screen one
    // continuous mirror with no sense of the water having a far side.
    //
    // Both bands are the same body — one is the near face of it and one is
    // what lies past that face — so they run the same function and what
    // separates them is the drawn line above, not a change of colour.
    let v_per_world = max(env.params3.w, 1.0e-6);
    let depth_world = (uv.y - base_sea_v) / v_per_world;
    // World x of this column, so the caustics and shafts stay put in the
    // water while the view moves across it — and keep their size when the
    // camera zooms, which anchoring in uv would not.
    let px_per_world = max(v_per_world * env.params1.w, 1.0e-6);
    let world_x = (camera_x + (uv.x - 0.5) * env.params1.z) / px_per_world;
    let tone = surface_tone(uv.x, base_sea_v, v_per_world);
    // **Seen from below, the two bands are drawn together.** The underside
    // comes first because it is a surface, not a body: it runs the body's
    // colour but through a sheet of its own, and the test that used to send
    // it here — `|| from_below` — was the whole of why it read as plain
    // shallow water. What the two share is the churn at the waterline, which
    // is one raft of bubbles straddling the line and not two features meeting
    // at it, so the foam is laid over whichever of them this row belongs to
    // from a single mask.
    if (from_below) {
        var below: vec3<f32>;
        if (uv.y < surface_bottom) {
            below = underside(uv, shore_v, depth_world, world_x, tone);
        } else {
            below = water_body(scene.rgb, depth_world, world_x, tone);
        }
        let churn = underside_foam(uv, depth_world, camera_x);
        // Floored against the water it breaks on. Under a night sky the
        // ambient alone put the raft DARKER than the membrane around it, which
        // had it reading as soot floating in fog rather than as the brightest
        // thing at the waterline.
        let churn_color = foam_over(below, 1.0, FOAM_LEGIBILITY_FLOOR);
        return vec4<f32>(mix(below, churn_color, churn), 1.0);
    }
    if (uv.y >= surface_bottom) {
        return vec4<f32>(water_body(scene.rgb, depth_world, world_x, tone), 1.0);
    }

    // How far across the surface band this row sits, 0 at the waterline and
    // 1 at the screen-shoreline. It drives the ripple displacement and the
    // foam fade.
    //
    // **It used to ramp over a tenth of the screen**, from when the surface
    // ran to the bottom of it. The band is now a twentieth of the screen
    // tall, so the ramp reached under half strength before the band ended —
    // the ripple distortion barely engaged, and an almost-undistorted mirror
    // is exactly what made the band read as a pale strip rather than water.
    // The same mistake the haze had, in the same place, for the same reason.
    let band_v = max(shore_v - water_v, 1.0e-4);
    let surface_depth = saturate((uv.y - water_v) / band_v);

    let ripple = ripple_at(uv, base_sea_v, camera_x, surface_depth);
    let displacement = ripple.offset;

    // Mirror the lit scene across the flat sea plane, wobbled by displacement —
    // terrain, props and sky reflect in one sample, pre-world-layers style.
    // Where in the scene this row of water is looking. See REFLECT_SPAN_V:
    // a true mirror at the waterline plus the sky span folded into the near
    // rows. The span is wider than the band at every camera the shoreline
    // gain allows, but the guard keeps a degenerate one from inverting the
    // curve and walking the sample back down into the water.
    let sky_span = max(REFLECT_SPAN_V - band_v, 0.0);
    let mirror_y = reflection_v
        - (band_v * surface_depth + sky_span * pow(surface_depth, REFLECT_SKY_CURVE));
    let mirrored = vec2<f32>(uv.x, mirror_y) - displacement;
    let mirrored_uv = clamp(mirrored, vec2<f32>(0.0), vec2<f32>(1.0));
    var reflection = textureSampleLevel(t_scene, s_scene, mirrored_uv, 0.0).rgb;

    // Where a reflectable sprite sits at the mirrored spot, substitute the
    // clean sky/aurora source: its mirror image comes from the dedicated
    // bottom buffer below, so the scene mirror must not double it.
    let mirrored_top = textureSampleLevel(t_reflection_top, s_offscreen, mirrored_uv, 0.0);
    if (mirrored_top.a > 0.01) {
        let source_without_reflectables = textureSampleLevel(
            t_reflection_source,
            s_offscreen,
            mirrored_uv,
            0.0,
        ).rgb;
        reflection = mix(reflection, source_without_reflectables, mirrored_top.a);
    }

    // The bottom buffer holds an ALREADY-MIRRORED image, so the screen spot
    // showing scene point `mirrored` reads the bottom buffer at that point's
    // plain mirror below the line. Deriving it from `mirrored` — rather than
    // re-applying flip, displacement and foreshortening to `uv` — keeps one
    // shared warp for both reflections, so a sprite's reflection (the player)
    // stays glued to the terrain reflection it stands on. At zero perspective
    // this reduces to the old `(uv.x - d.x, uv.y + d.y)` sign-flipped wobble.
    let bottom_uv = clamp(
        vec2<f32>(mirrored.x, 2.0 * reflection_v - mirrored.y),
        vec2<f32>(0.0),
        vec2<f32>(1.0),
    );
    // The reflection sample mirrored back above the flat sea plane: where the
    // source sprite sits, so the scene lightmap there lights the mirrored buffer.
    let back_mirror_uv = mirrored_uv;

    // Mirrored reflectable sprites (player, bait, boats), lit at their source
    // position plus the reflected lights.
    let bottom_unlit = textureSampleLevel(t_reflection_bottom, s_offscreen, bottom_uv, 0.0);
    let bottom_reflection = apply_light_with_reflection(bottom_unlit, back_mirror_uv, bottom_uv);
    reflection = reflection * (1.0 - bottom_reflection.a) + bottom_reflection.rgb;
    reflection = reflection * reflection_strength;

    // Foam over the whole water surface, like the prototype: its `isFoam`
    // edge clause covers every water pixel (anything past it is clipped),
    // so the strength smoothstep over the *primary* displacement sum
    // mottles the entire surface — up to 0.5 where both maps peak — with
    // the bright line at the waterline on top.
    let foam_color = foam_tint();
    let offset_primary = ripple.primary;
    let foam_x = abs((offset_primary.x - 0.5) / DISPLACEMENT_AMOUNT_DIVIDER);
    let foam_y = abs((offset_primary.y - 0.5) / DISPLACEMENT_AMOUNT_DIVIDER);
    let foam_strength =
        smoothstep(FOAM_THRESHOLD * 0.5, FOAM_THRESHOLD * 1.5, max(foam_x, foam_y));

    var result = reflection;
    // The crest foam first, on the bare ambient — see `FOAM_LEGIBILITY_FLOOR`
    // for why the sheet's own whitecaps are left standing on it.
    result = mix(result, foam_color, foam_strength * FOAM_ALPHA);

    // The glints, where the light lands — see `GLINT_STRENGTH`. On the
    // caustics' own coordinate, so the net the surface throws back and the net
    // the seabed catches are the same field at the same place; over the
    // reflection, so the mirror is still what the band is; and under
    // everything the water breaks white with, because foam floating on the
    // surface is what a glint lands ON.
    let arriving = light_at(uv) + reflection_light_at(uv);
    let glint_near = smoothstep(GLINT_NEAR_START, GLINT_NEAR_FULL, surface_depth);
    let glint = caustic_net(
        world_x - depth_world * refracted_drift(),
        depth_world,
        GLINT_STRENGTH * glint_near,
    );
    let water_hue = WATER_TINT / max(luma(WATER_TINT), 1.0e-4);
    result += arriving * mix(vec3<f32>(1.0), water_hue, GLINT_WATER_TINT) * glint;
    // The strip at the waterline — solid from the line down, out within a
    // couple of virtual pixels. `below_line` is exactly zero on the first row
    // of water, because that row's centre IS `waterline_row`, so the boundary
    // row is fully foam rather than halfway up a ramp.
    let edge_reach = max(EDGE_FOAM_WORLD * v_per_world, virtual_pixel_v() * EDGE_FOAM_MIN_PX);
    let below_line = uv.y - waterline_row;
    let edge_foam = 1.0 - smoothstep(edge_reach * EDGE_FOAM_SOLID, edge_reach, below_line);
    // And the strip at the waterline over it, floored against the water it
    // breaks on — see `EDGE_FOAM_FLOOR`. It is laid over the crest rather than
    // `max`ed with it so the floor reads the water each row actually shows.
    result = mix(result, foam_over(result, 1.0, EDGE_FOAM_FLOOR), edge_foam * FOAM_ALPHA);

    // The slow rafts lying on the water, on the ripple's own anchored
    // coordinate so they travel with the sheet rather than across it.
    //
    // **These do take a floor, and they are the reason it is worth the
    // exception.** The argument for leaving the topside unfloored is about
    // the strip at the waterline: it is already the brightest row in every
    // frame anyone has looked at, and a floor would clip it to a harder white
    // line at noon. A raft out in the middle of the band is the opposite case
    // — under a night sky the ambient is almost nothing while the band is
    // still mirroring that sky, so rafts tinted by the ambient alone came out
    // as dark smears drifting across the water, which is the soot the
    // underside's churn was floored to stop being. Laid over the finished
    // reflection rather than folded into the same `max`, so the floor reads
    // the water each raft actually covers.
    let patch_foam = surface_foam(ripple.anchored, surface_depth);
    let patch_color = foam_over(result, 1.0, SURFACE_FOAM_FLOOR);
    result = mix(result, patch_color, patch_foam);

    // Haze toward the surface line, fading out over a fixed *world* depth below
    // the sea so the gradient is anchored in the water, not the camera frame.
    // Its color is the blurred scene just above the waterline at this column —
    // where the island backdrop meets the water the haze goes dark with it,
    // where sky shows through it stays airy — with a share of ambient mixed in
    // so it still reads as atmosphere rather than a hard copy of the backdrop.
    let haze_row_near = clamp(base_sea_v - HAZE_SAMPLE_NEAR_WORLD * v_per_world, 0.0, 1.0);
    let haze_row_far = clamp(base_sea_v - HAZE_SAMPLE_FAR_WORLD * v_per_world, 0.0, 1.0);
    var horizon_avg = vec3<f32>(0.0);
    let haze_center = f32(HAZE_BLUR_TAPS - 1) * 0.5;
    for (var i = 0; i < HAZE_BLUR_TAPS; i = i + 1) {
        let sx = clamp(uv.x + (f32(i) - haze_center) * HAZE_BLUR_STEP_UV, 0.0, 1.0);
        horizon_avg += textureSampleLevel(t_scene, s_scene, vec2<f32>(sx, haze_row_near), 0.0).rgb;
        horizon_avg += textureSampleLevel(t_scene, s_scene, vec2<f32>(sx, haze_row_far), 0.0).rgb;
    }
    horizon_avg = horizon_avg / f32(HAZE_BLUR_TAPS * 2);
    let haze_color = mix(horizon_avg, foam_color, 0.35);
    // Across the band, so the far edge is hazed and the near edge is not.
    // The band can close to nothing (waterline on the screen's centre); the
    // guard keeps that from dividing by zero into a full-strength wash.
    let haze_t = saturate((uv.y - water_v) / (band_v * HAZE_BAND_SHARE));
    let horizon = (1.0 - smoothstep(0.0, 1.0, haze_t)) * HAZE_MAX;
    result = mix(result, haze_color, horizon);

    // **Fresnel, in the one form a flat 2D slice can carry it.**
    //
    // The surface band is not a mirror, it is a mirror AND a window, and
    // which one dominates is the angle you are looking at it from. At the
    // waterline the surface is seen edge-on and reflects almost everything;
    // travelling down the band the view steepens and more of the body below
    // comes through, until at the screen-shoreline you are looking into the
    // water rather than off it — which is the definition of the band on the
    // far side of that line.
    //
    // So the band ends AT the body: the same `water_body` the under-water
    // band runs, at THIS row's own depth. Evaluating it at zero depth was
    // the first attempt and it left the gap wide open — the screen-shoreline
    // is not at the surface, it is a whole band below it, and at this camera
    // that is six world units of absorption the surface side was not
    // accounting for. Sharing the row's depth makes the two sides of the
    // line the same colour by construction rather than by tuning, and the
    // hue travels sky -> water across the band instead of jumping across it.
    //
    // **Two curves, and they are answering different halves of the question.**
    // `window_share` is how much of the body this row shows at all, and it is
    // what makes the band a mirror everywhere except its far edge — see
    // `SURFACE_WINDOW_START`. `body_texture` is how much of the body's own
    // volumetric content comes with it, and it starts later, because a shaft or
    // a caustic filament is something seen INSIDE the water and this band is
    // the top of it — see `SURFACE_BODY_TEXTURE_START`. Both reach 1 at the
    // screen-shoreline with zero slope, so the landing there is still the
    // under-water band's own first row, whole, and arrived at flat.
    let window_share = smoothstep(SURFACE_WINDOW_START, 1.0, surface_depth);
    let body_texture = smoothstep(SURFACE_BODY_TEXTURE_START, 1.0, surface_depth);
    let body_at_line =
        water_body_textured(scene.rgb, depth_world, world_x, tone, body_texture);
    let final_color = mix(
        mix(scene.rgb, result, water_opacity),
        body_at_line,
        SURFACE_BODY_MIX * window_share,
    );

    // Top reflection sprites are composited without water distortion so hulls,
    // the player, and bait remain visible on top of the water surface.
    let top_sprite_unlit = textureSampleLevel(t_reflection_top, s_offscreen, scene_uv, 0.0);
    let top_sprite = apply_light(top_sprite_unlit, scene_uv);
    let composited = final_color * (1.0 - top_sprite.a) + top_sprite.rgb;

    return vec4<f32>(composited, 1.0);
}

// How much of this row the drawn line covers: the overlap between the row's
// own extent, one virtual pixel tall, and a bar `SHORELINE_LINE_PX` virtual
// pixels tall centred on the CONTINUOUS shoreline.
//
// Both terms are half-widths in rows — the bar's, plus the row's own half —
// so the expression is the length of the intersection of two intervals and
// nothing else. It is 1 wherever the row is swallowed whole, falls linearly
// where the bar's edge crosses the row, and is 0 the moment the row clears the
// bar. Summed down a column it is `SHORELINE_LINE_PX` at every phase.
fn shoreline_coverage(uv_y: f32, shore_v: f32) -> f32 {
    let rows = abs(uv_y - shore_v) / virtual_pixel_v();
    return clamp(SHORELINE_LINE_PX * 0.5 + 0.5 - rows, 0.0, 1.0);
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let base = water_pass(in);
    // The line is drawn on the pixelized grid like the rest of the
    // environment, but its POSITION is the unsnapped shoreline — the whole
    // point of the coverage above.
    let uv = pixelize_uv(in.uv);
    let coverage = shoreline_coverage(uv.y, shoreline_smooth_v(uv.x, env.params0.w));
    if (coverage <= 0.0) {
        return base;
    }
    // Floored against what it covers, so it reads at every hour — see
    // `SHORELINE_LINE_FLOOR`. `base` is literally the pixel the line is about
    // to replace, which makes it the honest thing to measure against.
    //
    // **Saturated before it is blended, not after.** `GAIN` takes the line
    // well past 1 on a bright day — that is what makes it clip to white — and
    // a value of 5 blended at a fifth coverage still lands above 1 and clips
    // too. Every partial row therefore came out as solid white and a line
    // meant to be two pixels wide read as a fat white band four or five
    // pixels tall, with the antialiasing doing nothing except widen it.
    // Clamping first is what turns coverage back into a brightness: the core
    // is white, and the rows either side of it are genuinely part-covered.
    let line_color = min(
        foam_over(base.rgb, SHORELINE_LINE_GAIN, SHORELINE_LINE_FLOOR),
        vec3<f32>(1.0),
    );
    return vec4<f32>(display_mix(base.rgb, line_color, coverage), 1.0);
}
