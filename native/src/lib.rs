//! The height field, the road survey and everything raster, in native code.
//!
//! All of it is the same shape of work: a small piece of arithmetic asked for a
//! very large number of points. The height field is a handful of noise lookups
//! and the whole game is built on it -- every terrain chunk, every road cost,
//! every scatter placement, every missile flying down a valley. The router then
//! asks for it a few hundred thousand times per leg, and the map, the ground
//! mask and the road ribbons ask for it a few million times each.
//!
//! What is left on the script side is the part that is genuinely decisions
//! rather than arithmetic: where a town goes, what a road is for, what a chunk
//! of terrain is called. Anything that is a loop over a lot of points is here.
//!
//! - `field`  the land before anything is built on it, on the flat world
//! - `sphere` the same on the planet, and the chart laid over it
//! - `world`  what has been built on it: platforms, aerodromes, the corridor
//! - `router` where a road goes
//! - `survey` what height it was built to
//! - `raster` the mask, the ribbons, the road ink and the map
//! - `tree`   which leaves of the terrain quadtree should exist
//! - `chunk`  one leaf of the terrain quadtree, meshed
//! - `cloud`  the noise the weather layer is drawn from
//! - `index`  cell keys, and the segment grid the world is indexed on
//! - `drawn`  the ground as it is drawn, under a set of wheels
//! - `solid`  what stands on it, as boxes, and what a line meets of them
//! - `limp`   somebody who has fallen: his limbs, his joints and what they come up against
//! - `fallen` the same in the game, and what there is round him
//! - `sculpt` bodies and faces near to, as one closed surface
//! - `face`   a head as it is drawn from across a street
//! - `shapes` a mesh put together out of a few simple shapes
//! - `pool`   which threads any of it goes on
//!
//! What is left in this file is the boundary itself: the class the game calls
//! through, the marshalling either side of it, and the slots a raster is baked
//! in while the frame goes on without it. Nothing here decides anything.

mod chunk;
mod cloud;
mod decks;
mod dips;
mod discord;
mod drawn;
mod face;
mod fallen;
mod field;
mod flight;
mod index;
mod limp;
mod nav;
mod panels;
mod pieces;
mod pool;
mod raster;
mod router;
mod sculpt;
mod shapes;
mod solid;
mod sphere;
mod steelwork;
mod survey;
mod tree;
mod truss;
mod walls;
mod world;

use godot::prelude::*;
use rayon::prelude::*;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

use field::natural;
use world::{
    corridor, ground_at, publish_corridor, publish_world, road_surface, world, Airfield, Leg,
    Pad, World, G_ALL, G_FIELDS, G_ROADS,
};

struct FlightNative;

#[gdextension]
unsafe impl ExtensionLibrary for FlightNative {}

/// Nodes expanded and wall time of the last `route_many`, so the game can
/// report what the search actually cost.
static LAST_NODES: AtomicUsize = AtomicUsize::new(0);
static LAST_MS: AtomicUsize = AtomicUsize::new(0);

/// How many points of ground are sooner asked for one after another than handed
/// to the pool (`pool::each`): a microsecond or so each, against some tens of
/// them to wake it. What takes several samples a point has a share of it.
const FEW: usize = 128;

/// How far a road may wander before the connection is not worth making, as a
/// multiple of the distance between the two places it joins.
const ROUTE_DETOUR: f32 = 4.0;

/// A raster being baked off the main thread. One at a time per slot: the map
/// only ever wants the newest one, and a queue of stale windows is work nobody
/// is waiting for.
#[derive(Default)]
struct Bake {
    busy: bool,
    done: bool,
    data: Vec<u8>,
}

/// The globe's zoomed-in window, the chart's own close-in sheet, and the
/// climate the ground shader reads. A slot each, because they are asked for by
/// different things at different times and one would cancel another.
static PATCH: std::sync::OnceLock<Mutex<Bake>> = std::sync::OnceLock::new();
static SHEET: std::sync::OnceLock<Mutex<Bake>> = std::sync::OnceLock::new();
static CLIMATE: std::sync::OnceLock<Mutex<Bake>> = std::sync::OnceLock::new();
/// The planet body's window under the eye. Its own slot, not the globe's: the
/// map can be open over a view of the body, and the two would take each
/// other's pictures.
static BODY: std::sync::OnceLock<Mutex<Bake>> = std::sync::OnceLock::new();

fn slot(cell: &'static std::sync::OnceLock<Mutex<Bake>>) -> &'static Mutex<Bake> {
    cell.get_or_init(|| Mutex::new(Bake::default()))
}

/// Start a bake if the slot is free, and say whether it was. The work runs on
/// the pictures' own pool; nothing waits for it.
fn bake_start<F>(cell: &'static std::sync::OnceLock<Mutex<Bake>>, f: F) -> bool
where
    F: FnOnce() -> Vec<u8> + Send + 'static,
{
    {
        let mut g = slot(cell).lock().unwrap();
        if g.busy {
            return false;
        }
        g.busy = true;
        g.done = false;
    }
    pool::pictures().spawn(move || {
        let buf = f();
        let mut g = slot(cell).lock().unwrap();
        g.data = buf;
        g.busy = false;
        g.done = true;
    });
    true
}

fn bake_ready(cell: &'static std::sync::OnceLock<Mutex<Bake>>) -> bool {
    slot(cell).lock().unwrap().done
}

/// The finished bake, handed over: asking again returns nothing until another
/// has been requested.
fn bake_take(cell: &'static std::sync::OnceLock<Mutex<Bake>>) -> Vec<u8> {
    let mut g = slot(cell).lock().unwrap();
    if !g.done {
        return Vec::new();
    }
    g.done = false;
    std::mem::take(&mut g.data)
}

/// A canvas triangle array under construction: the four parallel arrays
/// `canvas_item_add_triangle_array` wants.
#[derive(Default)]
struct MeshOut {
    pts: Vec<Vector2>,
    uvs: Vec<Vector2>,
    cols: Vec<Color>,
    idx: Vec<i32>,
}

impl MeshOut {
    /// Where a direction lands on the sheet. Longitude east of the prime
    /// meridian, latitude from the pole -- the same mapping the sheet is baked
    /// with, or the picture would be indexed by one rule and drawn by another.
    fn uv_of(n: Vector3) -> Vector2 {
        let d = [n.x, n.y, n.z];
        let pole = sphere::NORTH;
        let home = sphere::HOME;
        let ex = [
            pole[1] * home[2] - pole[2] * home[1],
            pole[2] * home[0] - pole[0] * home[2],
            pole[0] * home[1] - pole[1] * home[0],
        ];
        let dot = |a: [f32; 3], b: [f32; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        let lat = dot(d, pole).clamp(-1.0, 1.0).asin();
        let lon = dot(d, ex).atan2(dot(d, home));
        Vector2::new(lon / std::f32::consts::TAU + 0.5,
            0.5 - lat / std::f32::consts::PI)
    }

    fn quad(&mut self, ns: &[Vector3; 4], org: Vector2, rad: f32, b: Basis,
            lit: Vector3, seam: bool) {
        let mut uvs = [Vector2::ZERO; 4];
        for k in 0..4 {
            uvs[k] = Self::uv_of(ns[k]);
        }
        if seam {
            // The quad that straddles the seam meridian gets UVs half a world
            // apart, and interpolating between them draws the entire map
            // squeezed into one triangle. Carrying the low side round past 1
            // makes the interpolation continuous, and the texture's repeat
            // brings it back to the same texels.
            let (mut lo, mut hi) = (1e9f32, -1e9f32);
            for uv in uvs.iter() {
                lo = lo.min(uv.x);
                hi = hi.max(uv.x);
            }
            if hi - lo > 0.5 {
                for uv in uvs.iter_mut() {
                    if uv.x < 0.5 {
                        uv.x += 1.0;
                    }
                }
            }
        }
        self.quad_uv(ns, &uvs, org, rad, b, lit);
    }

    fn quad_uv(&mut self, ns: &[Vector3; 4], uvs: &[Vector2; 4], org: Vector2,
            rad: f32, b: Basis, lit: Vector3) {
        let mut vs = [Vector3::ZERO; 4];
        let mut near = false;
        for k in 0..4 {
            vs[k] = b * ns[k];
            if vs[k].z > 0.0 {
                near = true;
            }
        }
        if !near {
            return;
        }
        let base = self.pts.len() as i32;
        for k in 0..4 {
            let v = vs[k];
            self.pts.push(Vector2::new(org.x + v.x * rad, org.y - v.y * rad));
            self.uvs.push(uvs[k]);
            // Lambert against the real sun.
            //
            // The floor was lifted to 0.45 once, to make the night side
            // readable -- and that washed the terminator out until the whole
            // globe read as lit, which is the one thing this shading exists to
            // show. The map has to agree with the ground: where it is night in
            // the game it is night on the map. A little ambient so the dark
            // side is a silhouette rather than a hole, and no more.
            let sh = v.dot(lit).clamp(0.0, 1.0);
            let g = 0.18 + 0.82 * sh;
            self.cols.push(Color::from_rgb(g, g, g));
        }
        for k in [0, 1, 2, 0, 2, 3] {
            self.idx.push(base + k);
        }
    }

    /// Points, UVs, colours and indices, in the order
    /// `canvas_item_add_triangle_array` takes them.
    fn into_arrays(self) -> Array<Variant> {
        let mut out: Array<Variant> = Array::new();
        out.push(&PackedVector2Array::from(self.pts.as_slice()).to_variant());
        out.push(&PackedVector2Array::from(self.uvs.as_slice()).to_variant());
        out.push(&PackedColorArray::from(self.cols.as_slice()).to_variant());
        out.push(&PackedInt32Array::from(self.idx.as_slice()).to_variant());
        out
    }
}

/// One meshed leaf, as the five arrays the script turns into a mesh: vertices,
/// normals, the seam the stitching left, the morph and the coarse normal.
fn push_chunk(out: &mut Array<Variant>, c: &chunk::Chunk) {
    let verts: Vec<Vector3> = c.verts.iter()
        .map(|v| Vector3::new(v[0], v[1], v[2])).collect();
    let nrms: Vec<Vector3> = c.nrms.iter()
        .map(|v| Vector3::new(v[0], v[1], v[2])).collect();
    let morph: Vec<Vector2> = c.morph.iter()
        .map(|v| Vector2::new(v[0], v[1])).collect();
    out.push(&PackedVector3Array::from(verts.as_slice()).to_variant());
    out.push(&PackedVector3Array::from(nrms.as_slice()).to_variant());
    out.push(&(c.residual as f64).to_variant());
    out.push(&PackedVector2Array::from(morph.as_slice()).to_variant());
    out.push(&PackedFloat32Array::from(c.cnrm.as_slice()).to_variant());
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct Terra {
    base: Base<RefCounted>,
}

#[godot_api]
impl Terra {
    // ---------------------------------------------------------- the field

    /// One point of untouched land. Kept for the odd caller that needs a single
    /// sample; anything asking for a grid should ask for the grid.
    #[func]
    fn natural_height(&self, x: f64, z: f64) -> f64 {
        natural(x as f32, z as f32) as f64
    }

    /// A square grid of untouched samples, `n` by `n`, starting at (x0, z0) and
    /// stepping by `cell`, row-major in z. Filled across every core.
    #[func]
    fn heights(&self, x0: f64, z0: f64, cell: f64, n: i64) -> PackedFloat32Array {
        let n = n.max(0) as usize;
        let (x0, z0, cell) = (x0 as f32, z0 as f32, cell as f32);
        let mut out = vec![0f32; n * n];
        out.par_chunks_mut(n.max(1)).enumerate().for_each(|(j, row)| {
            let z = z0 + j as f32 * cell;
            for (i, v) in row.iter_mut().enumerate() {
                *v = natural(x0 + i as f32 * cell, z);
            }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// Scattered samples rather than a grid: the points come in as x, z pairs
    /// and the heights come back in the same order.
    #[func]
    fn heights_at(&self, pts: PackedVector2Array) -> PackedFloat32Array {
        let p = pts.as_slice();
        let out = pool::each(p.len(), FEW, |k| natural(p[k].x, p[k].y));
        PackedFloat32Array::from(out.as_slice())
    }

    // ------------------------------------------------------ finished ground

    // ------------------------------------------------------------- the planet

    /// What the ground is painted by, and what from, for a picture of it kept
    /// on disk: the source here that decides how high it is and what colour
    /// (`build.rs`), and everything the land has been made into (`world::print`).
    #[func]
    fn ground_print(&self) -> GString {
        GString::from(format!("{}{:016x}", env!("PAINTERS"), world::print()).as_str())
    }

    /// The source here that the whole country comes out of, the roads and the
    /// sky with it: what the world bake is good for as long as it is the same.
    #[func]
    fn makers(&self) -> GString {
        GString::from(env!("MAKERS"))
    }

    /// Put the chart somewhere on the planet. Everything asked for in `(x, z)`
    /// afterwards is measured east and south from here, along the ground.
    /// Whether the world is a planet. Told to the extension because the router
    /// and the survey ask for the ground before anything was built on it, and
    /// which ground that is depends on the answer.
    #[func]
    fn set_globe(&self, on: bool) {
        crate::world::set_globe(on);
    }

    #[func]
    fn set_chart(&self, origin: Vector3, east: Vector3, south: Vector3,
            radius: f64) {
        sphere::set_chart(
            [origin.x, origin.y, origin.z],
            [east.x, east.y, east.z],
            [south.x, south.y, south.z],
            radius as f32,
        );
    }

    /// The planet's ground at a chart coordinate, in the same world `y` the flat
    /// field returns -- so this can stand in for `ground` wherever the world is
    /// round rather than flat.
    #[func]
    fn ground_globe(&self, x: f64, z: f64) -> f64 {
        let c = sphere::chart();
        sphere::ground_world_y(&c, x as f32, z as f32, G_ALL) as f64
    }

    /// Planetary ground with the carving selected.
    ///
    /// `ground_globe` always asks for all of it, which is right for anything
    /// standing on the world and wrong for anything siting something on it: a
    /// field is levelled to the height of its own site, so it has to be able
    /// to ask what that site was before the field was there. Without this the
    /// globe had no way to leave the aerodromes out, `register_field` read back
    /// the elevation the field already had, and re-siting the home strip was a
    /// fixed point that never moved it anywhere.
    #[func]
    fn ground_globe_flags(&self, x: f64, z: f64, flags: i64) -> f64 {
        let c = sphere::chart();
        sphere::ground_world_y(&c, x as f32, z as f32, flags as u32) as f64
    }

    // The ground dug as it is: see dips.rs and `Craters`.

    #[func]
    fn craters_clear(&self) {
        dips::clear();
    }

    /// Crater `i` as it is now.
    #[func]
    fn crater(&self, i: i64, x: f64, z: f64, r: f64, depth: f64) {
        dips::set(i.max(0) as usize, [x, z, r, depth]);
    }

    /// What the craters do to the ground at (x, z).
    #[func]
    fn dip(&self, x: f64, z: f64) -> f64 {
        dips::dip(x, z)
    }

    /// `ground_globe_flags` with the craters in it.
    #[func]
    fn land(&self, x: f64, z: f64, flags: i64) -> f64 {
        dips::land(x, z, flags as u32)
    }

    /// How far along a line that ground is met, as a fraction of it, or 2.
    #[func]
    fn land_line(&self, from: Vector3, to: Vector3, flags: i64) -> f64 {
        dips::line(from, to, flags as u32)
    }

    /// Which of the points `at` are within `reach` of `p`, leaving out those that
    /// are on side `mine` (`sides`, one each, or none at all) -- but not `but`.
    #[func]
    fn within(&self, at: PackedVector3Array, sides: PackedInt32Array, mine: i64, p: Vector3, reach: f64,
            but: i64) -> PackedInt32Array {
        let (at, sides) = (at.as_slice(), sides.as_slice());
        let near = reach * reach;
        let mut out: Vec<i32> = Vec::new();
        for (i, q) in at.iter().enumerate() {
            if q.distance_squared_to(p) as f64 <= near
                && (sides.get(i).is_none_or(|s| *s as i64 != mine) || i as i64 == but)
            {
                out.push(i as i32);
            }
        }
        PackedInt32Array::from(out.as_slice())
    }

    /// A square grid of it, which is what a terrain chunk asks for. Same shape
    /// as `grounds`, and parallel for the same reason.
    #[func]
    fn grounds_globe(&self, x0: f64, z0: f64, cell: f64, n: i64)
            -> PackedFloat32Array {
        let c = sphere::chart();
        let n = n.max(0) as usize;
        let (x0, z0, cell) = (x0 as f32, z0 as f32, cell as f32);
        let mut out = vec![0f32; n * n];
        out.par_chunks_mut(n.max(1)).enumerate().for_each(|(j, row)| {
            let z = z0 + j as f32 * cell;
            for (i, v) in row.iter_mut().enumerate() {
                *v = sphere::ground_world_y(&c, x0 + i as f32 * cell, z, G_ALL);
            }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// Height above sea level for a direction from the planet's centre. The
    /// map and the orbital body ask in directions rather than in chart pairs,
    /// because they are looking at the whole planet rather than standing on it.
    #[func]
    fn planet_height(&self, dir: Vector3) -> f64 {
        let c = sphere::chart();
        sphere::height([dir.x, dir.y, dir.z], c.radius, G_ALL) as f64
    }

    /// A batch of those, for baking a whole planet at once.
    #[func]
    fn planet_heights(&self, dirs: PackedVector3Array) -> PackedFloat32Array {
        let c = sphere::chart();
        let d = dirs.as_slice();
        let out = pool::each(d.len(), FEW,
            |k| sphere::height([d[k].x, d[k].y, d[k].z], c.radius, G_ALL));
        PackedFloat32Array::from(out.as_slice())
    }

    /// The close-in ground as the map draws it, on the planet. Blocking; the
    /// off-thread form is `sheet_request`.
    #[func]
    fn map_relief_globe(&self, n: i64, half: f64) -> PackedByteArray {
        let c = sphere::chart();
        PackedByteArray::from(
            sphere::relief_globe(&c, n.max(1) as usize, half as f32).as_slice())
    }

    /// The whole planet as one equirectangular RGB8 sheet.
    #[func]
    fn planet_sheet(&self, w: i64, h: i64, north: Vector3) -> PackedByteArray {
        let c = sphere::chart();
        let buf = sphere::sheet(w.max(1) as usize, h.max(1) as usize,
            [north.x, north.y, north.z], c.radius);
        PackedByteArray::from(buf.as_slice())
    }

    /// The aerodrome flattening weight the extension itself uses, for when the
    /// two sides disagree about whether a point is on a runway.
    #[func]
    fn field_flat(&self, x: f64, z: f64) -> f64 {
        let w = world::world();
        let mut best = 0.0f32;
        for f in &w.fields {
            let v = world::field_factor(f, x as f32, z as f32);
            if v > best {
                best = v;
            }
        }
        best as f64
    }

    /// Where the planet is in its year, from the clock: +1 at northern
    /// midsummer, -1 at northern midwinter. The biome rule reads it, so the
    /// snow line and the treeline move with the season.
    #[func]
    fn set_season(&self, s: f64) {
        sphere::set_season(s as f32);
    }

    /// The climate scale this side is using, so the other side can check that
    /// the two have not drifted apart. They are one number about the planet's
    /// tilt and they have been two copies of it more than once.
    #[func]
    fn climate_squeeze(&self) -> f64 {
        sphere::CLIMATE_SQUEEZE as f64
    }

    /// Where a country is, as a direction from the planet's centre.
    ///
    /// Asked rather than worked out again on the other side. Written out twice
    /// -- once here and once in GDScript -- the two copies disagreed about
    /// which way north was, and three of the six countries were sited in the
    /// ocean the generator had never been told to raise.
    #[func]
    fn homeland_dir(&self, i: i64) -> Vector3 {
        let d = sphere::homeland(i.max(0) as usize);
        Vector3::new(d[0], d[1], d[2])
    }

    /// The globe map's mesh: screen points, sheet UVs, shading and indices.
    ///
    /// Built in GDScript this was four and a half thousand quads -- eighteen
    /// thousand corners, each a little trigonometry and a basis multiply --
    /// every frame the map was open, and the map redraws every frame. It is a
    /// loop over a lot of points, so it lives here.
    ///
    /// Quads entirely round the back of the planet are dropped.
    #[func]
    fn globe_mesh(&self, rings: i64, segs: i64, org: Vector2, rad: f64,
            b: Basis, lit: Vector3) -> Array<Variant> {
        let rings = rings.max(1) as usize;
        let segs = segs.max(1) as usize;
        let mut m = MeshOut::default();
        for i in 0..rings {
            let t0 = std::f32::consts::PI * i as f32 / rings as f32;
            let t1 = std::f32::consts::PI * (i + 1) as f32 / rings as f32;
            for j in 0..segs {
                let p0 = std::f32::consts::TAU * j as f32 / segs as f32;
                let p1 = std::f32::consts::TAU * (j + 1) as f32 / segs as f32;
                // The sphere is walked about the world's own up, which is what
                // the chart is a cap on; the sheet is indexed from the pole.
                let corner = |t: f32, p: f32| -> Vector3 {
                    Vector3::new(t.sin() * p.cos(), t.cos(), t.sin() * p.sin())
                };
                let ns = [corner(t0, p0), corner(t0, p1),
                    corner(t1, p1), corner(t1, p0)];
                m.quad(&ns, org, rad as f32, b, lit, true);
            }
        }
        m.into_arrays()
    }

    /// The same, for the close-in detail patch: a grid over a window of the
    /// sheet rather than the whole sphere.
    #[func]
    fn globe_patch_mesh(&self, grid: i64, u0: f64, u1: f64, v0: f64, v1: f64,
            org: Vector2, rad: f64, b: Basis, lit: Vector3) -> Array<Variant> {
        let g = grid.max(1) as usize;
        let (u0, u1, v0, v1) = (u0 as f32, u1 as f32, v0 as f32, v1 as f32);
        let mut m = MeshOut::default();
        for i in 0..g {
            for j in 0..g {
                let fu0 = i as f32 / g as f32;
                let fu1 = (i + 1) as f32 / g as f32;
                let fv0 = j as f32 / g as f32;
                let fv1 = (j + 1) as f32 / g as f32;
                let at = |fu: f32, fv: f32| -> Vector3 {
                    let d = sphere::at_lat_lon(
                        (0.5 - (v0 + fv * (v1 - v0))) * std::f32::consts::PI,
                        ((u0 + fu * (u1 - u0)) - 0.5) * std::f32::consts::TAU,
                        sphere::NORTH);
                    Vector3::new(d[0], d[1], d[2])
                };
                let ns = [at(fu0, fv0), at(fu1, fv0), at(fu1, fv1), at(fu0, fv1)];
                let uvs = [Vector2::new(fu0, fv0), Vector2::new(fu1, fv0),
                    Vector2::new(fu1, fv1), Vector2::new(fu0, fv1)];
                m.quad_uv(&ns, &uvs, org, rad as f32, b, lit);
            }
        }
        m.into_arrays()
    }

    /// Somewhere near a point with room for an aerodrome on dry land.
    ///
    /// A spiral outward, and at each stop the whole footprint is checked --
    /// nine by nine over two kilometres by four -- because a field needs more
    /// than a dry point: a headland that is dry in the middle and sea at both
    /// ends gets a runway with its approach lights under water.
    ///
    /// Written in GDScript this was twenty-one thousand separate calls across
    /// the binding for each country, and there are six of them. It is a loop
    /// over a great many points, which is what this side is for.
    ///
    /// Returns an infinite vector when there is nowhere.
    #[func]
    fn dry_field_site(&self, cx: f64, cz: f64, r0: f64, dr: f64, da: f64,
            tries: i64, bound: f64) -> Vector2 {
        let c = sphere::chart();
        let globe = world::is_globe();
        let w = world::world();
        let corr = world::corridor();
        let wet = |x: f32, z: f32| -> bool {
            if globe {
                sphere::ground_world_y(&c, x, z, G_ALL)
                    < sphere::sea_at(&c, x, z) + 25.0
            } else {
                // Both sides of the flat comparison carry the same drop, so it
                // cancels and this is the sea level the field works in.
                world::ground_at(w, corr, x, z, G_ALL)
                    < crate::field::WATER_LEVEL + 25.0
            }
        };
        for k in 0..tries.max(0) {
            let a = 2.3 + k as f32 * da as f32;
            let r = r0 as f32 + k as f32 * dr as f32;
            let qx = cx as f32 + a.cos() * r;
            let qz = cz as f32 + a.sin() * r;
            if bound > 0.0 && (qx.abs() > bound as f32 || qz.abs() > bound as f32) {
                continue;
            }
            let mut dry = true;
            'foot: for i in 0..9 {
                for j in 0..9 {
                    let px = qx + (i as f32 - 4.0) * 700.0;
                    let pz = qz + (j as f32 - 4.0) * 900.0;
                    if wet(px, pz) {
                        dry = false;
                        break 'foot;
                    }
                }
            }
            if dry {
                return Vector2::new(qx, qz);
            }
        }
        Vector2::new(f32::INFINITY, f32::INFINITY)
    }

    /// Ask for a window of the sheet to be baked in the background.
    ///
    /// Returns false if one is already being baked. The bake is half a million
    /// texels of the full height field and takes about forty milliseconds,
    /// which is a visible hitch every time the map is zoomed. The thread is
    /// spawned here rather than in GDScript because everything it touches is
    /// this side's -- the noise tables, the chart, the carving -- and a script
    /// thread reaching back in through the binding is a different question
    /// with a worse answer.
    #[func]
    fn patch_request(&self, w: i64, h: i64, north: Vector3,
            u0: f64, u1: f64, v0: f64, v1: f64) -> bool {
        let radius = sphere::chart().radius;
        let n = [north.x, north.y, north.z];
        let (w, h) = (w.max(1) as usize, h.max(1) as usize);
        let (u0, u1, v0, v1) = (u0 as f32, u1 as f32, v0 as f32, v1 as f32);
        bake_start(&PATCH, move || {
            sphere::sheet_window(w, h, n, radius, u0, u1, v0, v1)
        })
    }

    /// Whether a requested bake has finished.
    #[func]
    fn patch_ready(&self) -> bool {
        bake_ready(&PATCH)
    }

    /// The finished bake, and it is handed over: asking again returns nothing
    /// until another has been requested.
    #[func]
    fn patch_take(&self) -> PackedByteArray {
        PackedByteArray::from(bake_take(&PATCH).as_slice())
    }

    /// The lakes and inland seas near a point of the chart: x and z of the
    /// middle, the rim's radius and the surface above sea level, four floats
    /// each. What the game draws them from and floats things on.
    #[func]
    fn lakes_in(&self, x: f64, z: f64, reach: f64) -> PackedFloat32Array {
        let c = sphere::chart();
        PackedFloat32Array::from(
            sphere::lakes_in(&c, x as f32, z as f32, reach as f32).as_slice())
    }

    /// The planet body's window under the eye, baked in the background:
    /// `sphere::body_window`, `n` texels square with its mips after it.
    #[func]
    fn body_patch_request(&self, n: i64, north: Vector3,
            u0: f64, u1: f64, v0: f64, v1: f64) -> bool {
        let radius = sphere::chart().radius;
        let nn = [north.x, north.y, north.z];
        let n = n.max(1) as usize;
        let (u0, u1, v0, v1) = (u0 as f32, u1 as f32, v0 as f32, v1 as f32);
        bake_start(&BODY, move || sphere::body_window(n, nn, radius, u0, u1, v0, v1))
    }

    #[func]
    fn body_patch_ready(&self) -> bool {
        bake_ready(&BODY)
    }

    #[func]
    fn body_patch_take(&self) -> PackedByteArray {
        PackedByteArray::from(bake_take(&BODY).as_slice())
    }

    /// The close-in sheet, baked off the main thread.
    ///
    /// This is the same picture `map_relief_globe` draws, asked for rather than
    /// waited on. The chart moves whenever the player gets 150 km from the
    /// middle of it, and everything laid out on it is renumbered at once --
    /// which used to include rasterising four million texels of relief on the
    /// frame the move happened. Measured, a chart move was a 1352 ms freeze in
    /// flight and 1183 ms of it was this. The map draws the sheet it has until
    /// the new one lands, which is a picture a few seconds stale rather than a
    /// second and a third of nothing at all.
    #[func]
    fn sheet_request(&self, n: i64, half: f64) -> bool {
        let c = sphere::chart();
        let n = n.max(1) as usize;
        let half = half as f32;
        bake_start(&SHEET, move || sphere::relief_globe(&c, n, half))
    }

    #[func]
    fn sheet_ready(&self) -> bool {
        bake_ready(&SHEET)
    }

    #[func]
    fn sheet_take(&self) -> PackedByteArray {
        PackedByteArray::from(bake_take(&SHEET).as_slice())
    }

    /// A window of the planet sheet, for the map's close zooms.
    ///
    /// `u0..u1` and `v0..v1` are the sheet's own coordinates. The map works out
    /// which cap it is looking at and asks for that, so the picture gets finer
    /// as it is zoomed rather than showing the same two texels magnified.
    #[func]
    fn planet_patch(&self, w: i64, h: i64, north: Vector3,
            u0: f64, u1: f64, v0: f64, v1: f64) -> PackedByteArray {
        let c = sphere::chart();
        let buf = sphere::sheet_window(w.max(1) as usize, h.max(1) as usize,
            [north.x, north.y, north.z], c.radius,
            u0 as f32, u1 as f32, v0 as f32, v1 as f32);
        PackedByteArray::from(buf.as_slice())
    }

    /// Scattered points of planetary ground, for a chunk's edge skirt.
    #[func]
    fn grounds_at_globe(&self, pts: PackedVector2Array) -> PackedFloat32Array {
        let c = sphere::chart();
        let p = pts.as_slice();
        let out = pool::each(p.len(), FEW,
            |k| sphere::ground_world_y(&c, p[k].x, p[k].y, G_ALL));
        PackedFloat32Array::from(out.as_slice())
    }

    /// The same error-and-highest-point measure the quadtree splits on, taken
    /// against the planetary field. The tree cannot be driven by one field and
    /// meshed from another: it would refine where the flat world has a ridge and
    /// leave the planet's own ranges as four triangles.
    #[func]
    fn node_stats_globe(&self, nodes: PackedFloat32Array, cells: i64)
            -> PackedFloat32Array {
        let ch = sphere::chart();
        let cn = cells.max(1) as usize;
        let n = cn + 1;
        let src = nodes.as_slice().to_vec();
        let out: Vec<[f32; 2]> = src
            .par_chunks_exact(3)
            .map(|q| {
                let (x0, z0, span) = (q[0], q[1], q[2]);
                let cell = span / cn as f32;
                let mut g = vec![0f32; n * n];
                let mut top = -1e9f32;
                for j in 0..n {
                    let z = z0 + j as f32 * cell;
                    for i in 0..n {
                        let h = sphere::ground_world_y(
                            &ch, x0 + i as f32 * cell, z, G_ALL);
                        g[j * n + i] = h;
                        if h > top {
                            top = h;
                        }
                    }
                }
                let mut e = 0.0f32;
                for j in (0..cn).step_by(2) {
                    for i in (0..cn).step_by(2) {
                        let drawn = (g[j * n + i] + g[(j + 1) * n + i + 1]) * 0.5;
                        let truth = sphere::ground_world_y(
                            &ch,
                            x0 + (i as f32 + 0.5) * cell,
                            z0 + (j as f32 + 0.5) * cell,
                            G_ALL,
                        );
                        e = e.max((truth - drawn).abs());
                    }
                }
                [e, top]
            })
            .collect();
        let mut flat = Vec::with_capacity(out.len() * 2);
        for v in out {
            flat.push(v[0]);
            flat.push(v[1]);
        }
        PackedFloat32Array::from(flat.as_slice())
    }

    // ---------------------------------------------------------- the clouds

    /// The cloud layer's noise volume: an `n` cube of two channels, the weather
    /// system and the clouds within it, with the octaves already summed.
    ///
    /// The layer used to sum four samples of a cube of random bytes for each of
    /// them, per march step, per pixel -- and the finest octave of the result
    /// was 47 m of sky against a march that steps 571 m. Summed once here, into
    /// a field whose finest content is about a kilometre, the shader fetches
    /// each channel once and the detail is a size it can actually see.
    #[func]
    fn cloud_volume(&self, n: i64) -> PackedByteArray {
        PackedByteArray::from(cloud::volume(n.max(2) as usize).as_slice())
    }

    // ----------------------------------------------------------- the tree

    /// The leaves that should exist for this eye position.
    ///
    /// Twelve numbers a leaf: depth, the two grid indices, what each of the
    /// four edges meets, a bit per edge that faces a *finer* neighbour, and the
    /// four unclamped lookups the harness checks against a full descent.
    ///
    /// The descent, the error measure and the neighbour lookups are all here.
    /// In script it was 4.1 ms every time the eye moved 120 m -- a dropped
    /// frame twice a second at cruise -- and every node the tree had not seen
    /// before paid 353 height samples for its error one node at a time, on the
    /// thread walking the tree. Here a level is measured in one parallel pass.
    #[func]
    fn terrain_tree(&self, eye: Vector3) -> PackedInt32Array {
        let leaves = tree::wanted([eye.x, eye.y, eye.z]);
        let mut out = Vec::with_capacity(leaves.len() * 12);
        for l in &leaves {
            out.extend_from_slice(&[l.depth, l.ix, l.iz, l.nb[0], l.nb[1],
                l.nb[2], l.nb[3], l.fine as i32, l.raw[0], l.raw[1], l.raw[2],
                l.raw[3]]);
        }
        PackedInt32Array::from(out.as_slice())
    }

    /// What depth the tree draws a point at, by descent from the root. The
    /// harness's second opinion about every neighbour lookup.
    #[func]
    fn terrain_depth_at(&self, x: f64, z: f64, eye: Vector3) -> i64 {
        tree::depth_at(x as f32, z as f32, [eye.x, eye.y, eye.z]) as i64
    }

    /// The highest ground in a node, measured if nobody has asked yet.
    #[func]
    fn terrain_node_top(&self, depth: i64, ix: i64, iz: i64) -> f64 {
        tree::node_top(depth as i32, ix as i32, iz as i32) as f64
    }

    /// What the tree has measured, for the bake, and back again.
    ///
    /// A node's error and high point are a property of the height field alone,
    /// so what one run learned is what the next one starts with -- and the two
    /// travel together, which they did not when the table lived in script: the
    /// errors went to disk and the high points did not, so a run off a bake
    /// read every node's high ground as zero.
    #[func]
    fn terrain_stats_take(&self) -> PackedByteArray {
        PackedByteArray::from(tree::export().as_slice())
    }

    #[func]
    fn terrain_stats_put(&self, data: PackedByteArray) {
        tree::import(data.as_slice());
    }

    // --------------------------------------------------------- the chunks

    /// The landable platforms, which are the one part of the world that moves.
    ///
    /// Pushed in before a batch of chunks goes out rather than published once
    /// with the roads and the aerodromes: a carrier under way carries her deck
    /// with her. Seven numbers each -- origin x and z, cos and sin of the
    /// negated yaw, the two half extents, and the deck height.
    #[func]
    fn set_decks(&self, data: PackedFloat32Array) {
        world::set_decks(data.as_slice());
    }

    /// Every queued leaf in one call.
    ///
    /// `jobs` is a flat run of eight numbers a chunk -- depth, the two grid
    /// indices, what each of the four edges meets, and the finer-neighbour bits
    /// -- and what comes back is five entries a chunk in the same order, the
    /// same five `chunk_build` hands back for one.
    ///
    /// One call because the engine's worker pool was not parallelising these:
    /// three hundred and forty chunks measure 95 ms built one after another on
    /// a single thread, and took about 120 ms of wall clock spread over eight
    /// of the pool's. Here the arithmetic goes out across the cores and only
    /// the marshalling is left on the calling thread.
    #[func]
    fn chunk_build_many(&self, jobs: PackedInt32Array) -> Array<Variant> {
        let src = jobs.as_slice();
        // Gathered once for the whole batch rather than once a chunk: it is a
        // lock and a list read, and three hundred threads taking it to learn
        // the same answer is contention for nothing.
        let g = world::Ground::land().drawn();
        let built: Vec<chunk::Chunk> = src
            .par_chunks_exact(8)
            .map(|q| {
                chunk::build(&g, q[0], q[1], q[2], [q[3], q[4], q[5], q[6]],
                    q[7] as u32)
            })
            .collect();
        let mut out: Array<Variant> = Array::new();
        for c in &built {
            push_chunk(&mut out, c);
        }
        out
    }

    /// One leaf of the terrain quadtree, meshed.
    ///
    /// Everything from the height field to the vertex arrays: the grid, the
    /// edges conformed to a coarser neighbour, the morph target the level above
    /// draws, both sets of normals and the skirt. This was a four hundred line
    /// loop in script running on a worker, and it was the largest single item
    /// in world generation.
    ///
    /// Comes back as the script left it: vertices, normals, the seam the
    /// stitching left, the morph, and the coarse normal as a tangent array.
    #[func]
    fn chunk_build(&self, depth: i64, ix: i64, iz: i64, nb: PackedInt32Array,
            fine: i64) -> Array<Variant> {
        let n = nb.as_slice();
        let nbs = [
            n.first().copied().unwrap_or(0),
            n.get(1).copied().unwrap_or(0),
            n.get(2).copied().unwrap_or(0),
            n.get(3).copied().unwrap_or(0),
        ];
        let c = chunk::build(&world::Ground::land().drawn(), depth as i32, ix as i32,
            iz as i32, nbs, fine as u32);
        let mut out: Array<Variant> = Array::new();
        push_chunk(&mut out, &c);
        out
    }

    /// One point of finished ground. `flags` is 1 for the made roads and 2 for
    /// the aerodromes; the town platforms are always in.
    #[func]
    fn ground(&self, x: f64, z: f64, flags: i64) -> f64 {
        ground_at(world(), corridor(), x as f32, z as f32, flags as u32) as f64
    }

    /// A square grid of finished ground, the call a terrain chunk makes.
    ///
    /// This is the call that matters: a chunk is 289 points and the game builds
    /// hundreds of them, and asking as a block rather than as 289 separate
    /// calls removes the per-call overhead as well as using all the cores.
    #[func]
    fn grounds(&self, x0: f64, z0: f64, cell: f64, n: i64, flags: i64)
            -> PackedFloat32Array {
        let w = world();
        let c = corridor();
        let f = flags as u32;
        let n = n.max(0) as usize;
        let (x0, z0, cell) = (x0 as f32, z0 as f32, cell as f32);
        let mut out = vec![0f32; n * n];
        out.par_chunks_mut(n.max(1)).enumerate().for_each(|(j, row)| {
            let z = z0 + j as f32 * cell;
            for (i, v) in row.iter_mut().enumerate() {
                *v = ground_at(w, c, x0 + i as f32 * cell, z, f);
            }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// Scattered points of finished ground, in the order they came in.
    #[func]
    fn grounds_at(&self, pts: PackedVector2Array, flags: i64) -> PackedFloat32Array {
        let w = world();
        let c = corridor();
        let f = flags as u32;
        let p = pts.as_slice();
        let out = pool::each(p.len(), FEW, |k| ground_at(w, c, p[k].x, p[k].y, f));
        PackedFloat32Array::from(out.as_slice())
    }

    /// Which ground is the ground the aerodrome stands on, as one byte a cell:
    /// the grid thresholded against the sea under each point, then flood filled
    /// from the middle. Empty when the middle is not on land at all.
    #[func]
    fn landmass(&self, half: f64, n: i64) -> PackedByteArray {
        PackedByteArray::from(
            world::landmass(half as f32, n.max(1) as usize).as_slice())
    }

    /// Is there ground in the way, for each of a list of sight lines?
    ///
    /// One byte a line. The head-up display's radar scope asks this of every
    /// contact on it, every frame -- a contact behind a ridge is not a return,
    /// and painting it and then refusing to lock it is worse than not painting
    /// it -- and each ask is up to forty-eight height queries. Fourteen
    /// aircraft in a fight is seven hundred crossings of the boundary a frame,
    /// and measured that panel alone was 1.0 ms of a 13 ms frame.
    #[func]
    fn sight_lines(&self, from: PackedVector3Array, to: PackedVector3Array,
            skip: f64) -> PackedByteArray {
        let g = world::Ground::now();
        let a = from.as_slice();
        let b = to.as_slice();
        let out = pool::each(a.len().min(b.len()), FEW / 32,
            |k| world::line_of_sight(&g, [a[k].x, a[k].y, a[k].z],
                [b[k].x, b[k].y, b[k].z], skip) as u8);
        PackedByteArray::from(out.as_slice())
    }

    /// The ground under a set of wheels: five numbers each -- the height, the
    /// three of the ground normal, and the grip -- in the order they came in.
    ///
    /// A tank has fourteen road wheels and every one of them used to ask for
    /// itself: a height, four more for the normal and one for the surface, so
    /// eighty-four crossings of this boundary per vehicle per physics step. A
    /// sector's garrison on the move is forty-five vehicles at 120 Hz, and
    /// measured that was 87 ms of a hundred millisecond frame -- a frame the
    /// physics then needs twelve steps to catch up on, which makes the next one
    /// worse. The suspension is the same arithmetic either way; this is only
    /// where the asking happens.
    ///
    /// A wheel in the air gets its height and nothing else, which is the short
    /// circuit the script already made: without a contact there is no normal to
    /// stand on and no surface to grip.
    ///
    /// Deliberately serial. The work is fourteen points and the answer is
    /// wanted inside the physics step that asked for it; handing that to a
    /// thread pool costs more to dispatch than the arithmetic costs to do.
    #[func]
    fn wheel_ground(&self, pts: PackedVector3Array, radii: PackedFloat64Array)
            -> PackedFloat64Array {
        PackedFloat64Array::from(drawn::on_field(pts.as_slice(), radii.as_slice()).as_slice())
    }

    /// `wheel_ground` on the ground as it is drawn: the terrain mesh's own
    /// triangle under each point, at the detail the mesh has there, morphed
    /// the way the ground shader morphs it, and that triangle's slope. Same
    /// rows. `tree_eye` is where the terrain tree was last laid out from,
    /// which says what detail is drawn where; `cam` is the camera this step,
    /// which says how far each vertex is blended towards the level above.
    ///
    /// The field is the ground everything is computed from and the mesh is it
    /// sampled every 7.5 to 30 metres near the eye and drawn flat between.
    /// Where the field bends inside a cell -- the side of an embankment, a
    /// cutting, a bank -- the two are a metre and more apart, and a car on
    /// the field was seen sunk to its axles in grass it was not touching. The
    /// man on foot stands on the drawn ground (`Terrain.drawn_ground`); now a
    /// vehicle near the eye does too.
    ///
    /// And on the morph, not the bare level: the shader slides every vertex
    /// towards the coarser level's surface as the camera draws away from it
    /// (`vertex()` in terrain.gd), so the drawn ground never jumps when the
    /// detail changes. Read off the bare level, the car's ground jumped
    /// where the picture did not.
    ///
    /// A flight deck, or anywhere outside the tree, is the field as before.
    #[func]
    fn drawn_wheel_ground(&self, pts: PackedVector3Array, radii: PackedFloat64Array,
            tree_eye: Vector3, cam: Vector3) -> PackedFloat64Array {
        PackedFloat64Array::from(
            drawn::on_mesh(pts.as_slice(), radii.as_slice(), tree_eye, cam).as_slice())
    }

    /// The nearest point on any of a set of lines, for each of a set of points.
    ///
    /// `lines` is a flat run of ax, az, bx, bz. Which trunk road a town's own
    /// street runs out to meet is this question, asked once per town against
    /// the whole network -- twenty-nine thousand legs times forty-eight towns,
    /// a million and a half segment tests, and in script that was 156 ms of
    /// every launch whether the network came off disk or not.
    ///
    /// Worked out the way the script did, down to which parts are single and
    /// which double: a `Vector2` holds singles and `maxf` is a double, so the
    /// projection divides in double and narrows once. These land the end of a
    /// street, and a street is drawn where its end is.
    #[func]
    fn nearest_on_lines(&self, lines: PackedFloat32Array, pts: PackedVector2Array)
            -> PackedVector2Array {
        let lines = lines.as_slice();
        let src = pts.as_slice();
        let few = FEW * 32 / (lines.len() / 4).max(1);
        let out = pool::each(src.len(), few, |k| {
            let p = src[k];
            let mut best = f32::INFINITY;
            let mut at = p;
            for l in lines.chunks_exact(4) {
                let (abx, abz) = (l[2] - l[0], l[3] - l[1]);
                let dot = (p.x - l[0]) * abx + (p.y - l[1]) * abz;
                let len2 = abx * abx + abz * abz;
                let t = ((dot as f64) / (len2 as f64).max(0.001)).clamp(0.0, 1.0)
                    as f32;
                let q = Vector2::new(l[0] + abx * t, l[1] + abz * t);
                let d = (p - q).length();
                if d < best {
                    best = d;
                    at = q;
                }
            }
            at
        });
        PackedVector2Array::from(out.as_slice())
    }

    /// How rough the ground is over a disc, for every site being considered.
    ///
    /// The mean of `1 - normal.y` over a seven by seven grid inside the circle:
    /// what a town is chosen by. Asked for a point at a time it is 49 normals,
    /// each of them four heights, each of those its own crossing of the
    /// extension boundary -- 196 crossings a candidate, and siting the world's
    /// forty-eight settlements tries forty-nine candidates apiece. That is four
    /// hundred and sixty thousand crossings, and measured it was 550 ms of a
    /// four second cold start: the largest single thing in laying out the road
    /// network, and none of it arithmetic that had to be done in script.
    ///
    /// The rule is unchanged, down to the order the sum is accumulated in --
    /// this picks *where a town goes*, and a different rounding puts it
    /// somewhere else.
    #[func]
    fn roughness_at(&self, centres: PackedVector2Array, radii: PackedFloat64Array)
            -> PackedFloat64Array {
        let g = world::Ground::now();
        let c = centres.as_slice();
        let r = radii.as_slice();
        let out = pool::each(c.len(), 1,
            |k| world::roughness(&g, [c[k].x, c[k].y], *r.get(k).unwrap_or(&1.0)));
        PackedFloat64Array::from(out.as_slice())
    }

    /// The upward component of the ground normal at each point -- how flat it
    /// is there. Four ground samples apiece, which is why it is worth asking
    /// for a whole scatter's worth at once rather than one tree at a time.
    #[func]
    fn slopes_at(&self, pts: PackedVector2Array) -> PackedFloat32Array {
        let w = world();
        let c = corridor();
        const E: f32 = 3.0;
        let src = pts.as_slice();
        let out = pool::each(src.len(), FEW / 4, |k| {
            let p = src[k];
            let hl = ground_at(w, c, p.x - E, p.y, G_ALL);
            let hr = ground_at(w, c, p.x + E, p.y, G_ALL);
            let hd = ground_at(w, c, p.x, p.y - E, G_ALL);
            let hu = ground_at(w, c, p.x, p.y + E, G_ALL);
            let len = ((hl - hr) * (hl - hr)
                + (2.0 * E) * (2.0 * E)
                + (hd - hu) * (hd - hu))
                .sqrt();
            if len > 0.0 { 2.0 * E / len } else { 1.0 }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// The ground as the mesh actually draws it: the four corners of the cell
    /// the point falls in, interpolated across whichever of the two triangles
    /// the chunk splits that cell into. A tree stood on the analytic height
    /// hangs above the triangles as soon as the cells get coarse.
    #[func]
    fn surfaces_at(&self, pts: PackedVector2Array, cell: f64) -> PackedFloat32Array {
        // In the frame the game measures heights in -- what `Sim.height_at`
        // answers, drop and all. It used to answer in the flat field's own
        // frame and leave every caller to take the drop off afterwards, which
        // is a footgun with two callers and would have been a bug with three:
        // the drop belongs under the interpolation, not over it.
        let g = world::Ground::land().drawn();
        let cell = cell as f32;
        let src = pts.as_slice();
        let out = pool::each(src.len(), FEW / 4, |k| {
            let p = src[k];
            let x0 = (p.x / cell).floor() * cell;
            let z0 = (p.y / cell).floor() * cell;
            let tx = (p.x - x0) / cell;
            let tz = (p.y - z0) / cell;
            let h00 = g.world_y(x0, z0);
            let h10 = g.world_y(x0 + cell, z0);
            let h11 = g.world_y(x0 + cell, z0 + cell);
            let h01 = g.world_y(x0, z0 + cell);
            // the chunk splits each cell as (a,b,c) then (a,c,d), so the
            // diagonal runs from (0,0) to (1,1)
            if tz <= tx {
                h00 + (h10 - h00) * tx + (h11 - h10) * tz
            } else {
                h00 + (h11 - h01) * tx + (h01 - h00) * tz
            }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// How far the drawn surface of a terrain node stands off the height field,
    /// and how high the ground in it reaches -- the two numbers the quadtree
    /// splits on, for a whole batch of nodes at once.
    ///
    /// `nodes` is a flat run of x0, z0, span per node, and what comes back is
    /// error and top per node. In script this was 353 separate height queries
    /// for every node the tree looked at.
    #[func]
    fn node_stats(&self, nodes: PackedFloat32Array, cells: i64) -> PackedFloat32Array {
        let w = world();
        let c = corridor();
        let cn = cells.max(1) as usize;
        let n = cn + 1;
        let src = nodes.as_slice().to_vec();
        let out: Vec<[f32; 2]> = src
            .par_chunks_exact(3)
            .map(|q| {
                let (x0, z0, span) = (q[0], q[1], q[2]);
                let cell = span / cn as f32;
                let mut g = vec![0f32; n * n];
                let mut top = -1e9f32;
                for j in 0..n {
                    let z = z0 + j as f32 * cell;
                    for i in 0..n {
                        let h = ground_at(w, c, x0 + i as f32 * cell, z, G_ALL);
                        g[j * n + i] = h;
                        if h > top {
                            top = h;
                        }
                    }
                }
                // At a cell's centre both of its triangles read the mean of the
                // two corners the shared diagonal runs through, so the drawn
                // height there is exact and needs no interpolation. Every other
                // cell is plenty to find a ridge.
                let mut e = 0.0f32;
                for j in (0..cn).step_by(2) {
                    for i in (0..cn).step_by(2) {
                        let drawn = (g[j * n + i] + g[(j + 1) * n + i + 1]) * 0.5;
                        let truth = ground_at(
                            w, c,
                            x0 + (i as f32 + 0.5) * cell,
                            z0 + (j as f32 + 0.5) * cell,
                            G_ALL,
                        );
                        e = e.max((truth - drawn).abs());
                    }
                }
                [e, top]
            })
            .collect();
        let mut flat = Vec::with_capacity(out.len() * 2);
        for v in out {
            flat.push(v[0]);
            flat.push(v[1]);
        }
        PackedFloat32Array::from(flat.as_slice())
    }

    // ------------------------------------------------------- what is built

    /// The levelled town platforms, as (x, z, radius, height) quadruples, and
    /// the aerodromes as (x, z, yaw, elevation). Both have to be in before any
    /// road is routed: a road is surveyed against the ground as the towns have
    /// already left it, and steered around the runways. `over`: platforms laid
    /// after the aerodromes (`World::over`), as `pads`.
    #[func]
    fn set_world(&self, pads: PackedFloat32Array, fields: PackedFloat32Array, over: PackedFloat32Array) {
        let mut w = World::default();
        for (list, to) in [(&pads, &mut w.pads), (&over, &mut w.over)] {
            for c in list.as_slice().chunks_exact(4) {
                to.push(Pad { x: c[0], z: c[1], r: c[2], y: c[3] });
            }
        }
        for f in fields.as_slice().chunks_exact(4) {
            w.fields.push(Airfield { x: f[0], z: f[1], yaw: f[2], elev: f[3] });
        }
        publish_world(w);
    }

    /// The corridor: every leg as (ax, az, bx, bz, made a, made b, natural a,
    /// natural b, which ends are an abutment, half width or 0 for a trunk
    /// road's), and every deck end as (x, z, the deck's direction x and z, its
    /// design height, the deck's grade away from it): see `world::Abut`. Stamped into a grid here, once,
    /// rather than walked per query.
    #[func]
    fn set_corridor(&self, data: PackedFloat32Array, abuts: PackedFloat32Array) {
        let ends: Vec<world::Abut> = abuts.as_slice().chunks_exact(6)
            .map(|q| world::Abut { x: q[0], z: q[1], ux: q[2], uz: q[3], y: q[4], grade: q[5] })
            .collect();
        let mut legs = Vec::with_capacity(data.len() / 10);
        for q in data.as_slice().chunks_exact(10) {
            legs.push(Leg {
                ax: q[0], az: q[1], bx: q[2], bz: q[3],
                ya: q[4], yb: q[5], na: q[6], nb: q[7],
                ends: q[8] as u8,
                half: if q[9] > 0.0 { q[9] } else { world::ROAD_HALF },
            });
        }
        publish_corridor(legs, ends);
    }

    /// Take the road network to paint into the ground: see
    /// `raster::publish_road_pieces`. How many pieces it came to.
    #[func]
    fn publish_road_pieces(&self, legs: PackedFloat32Array) -> i64 {
        raster::publish_road_pieces(legs.as_slice()) as i64
    }

    /// The roads painted into an `n` texel square, `half` metres either side of
    /// `centre`, RGBA8: asphalt, kerb, paint. See `raster::road_paint`.
    #[func]
    fn road_paint(&self, n: i64, half: f64, centre: Vector2, lines: bool) -> PackedByteArray {
        PackedByteArray::from(pool::by_caller(|| raster::road_paint(n.max(1) as usize, half as f32,
            centre.x, centre.y, lines)).as_slice())
    }

    /// Where a street from `a` to `b` is clear of every bank, as t0, t1 pairs:
    /// see `raster::street_clear`.
    #[func]
    fn street_clear(&self, a: Vector2, b: Vector2, half: f64) -> PackedFloat32Array {
        PackedFloat32Array::from(raster::street_clear(a.x, a.y, b.x, b.y, half as f32).as_slice())
    }

    /// How far (x, z) is from the nearest road of the network, out to 200 m.
    #[func]
    fn trunk_distance(&self, x: f64, z: f64) -> f64 {
        world::trunk_distance(corridor(), x as f32, z as f32, 200.0) as f64
    }

    /// Where every street meets a road of the network: see
    /// `world::street_crossings`. Eight floats a meeting.
    #[func]
    fn street_crossings(&self, streets: PackedFloat32Array) -> PackedFloat32Array {
        PackedFloat32Array::from(world::street_crossings(streets.as_slice()).as_slice())
    }

    /// Every road and street on the map, as a flat run of ax, az, bx, bz, for
    /// the distance queries. Indexed on a uniform grid so a query looks at a
    /// handful of segments rather than at all nine thousand.
    #[func]
    fn set_segments(&self, data: PackedFloat32Array) {
        index::publish_segments(data.as_slice(), 256.0);
    }

    /// The made surface at a point, as (height, how much of it applies, the
    /// ground it was cut from).
    #[func]
    fn road_surface_at(&self, x: f64, z: f64) -> Vector3 {
        let (y, w, g) = road_surface(corridor(), x as f32, z as f32);
        Vector3::new(y, w, g)
    }

    /// Metres to the nearest road or street centreline, exactly. `far` is how
    /// wide the search spreads before it gives up and answers that.
    #[func]
    fn road_distance_at(&self, x: f64, z: f64, far: f64) -> f64 {
        match index::segments() {
            Some(g) => g.distance(x as f32, z as f32, far as f32) as f64,
            None => far,
        }
    }

    /// One surface made of `shapes` -- [vertices, normals, indices] each -- one
    /// of them for every entry of `what`, moved by that entry of `to` and of
    /// that `colour`: its vertices, normals, colours and indices. See shapes.rs.
    #[func]
    fn put_together(&self, shapes: Array<Variant>, what: PackedByteArray, to: Array<Transform3D>,
            colour: PackedColorArray) -> Array<Variant> {
        let kept: Vec<(PackedVector3Array, PackedVector3Array, PackedInt32Array)> = shapes
            .iter_shared()
            .filter_map(|s| {
                let s = s.try_to::<Array<Variant>>().ok()?;
                Some((s.get(0)?.try_to().ok()?, s.get(1)?.try_to().ok()?, s.get(2)?.try_to().ok()?))
            })
            .collect();
        let mut lot = shapes::Lot::default();
        for (k, w) in what.as_slice().iter().enumerate() {
            let (Some(s), Some(to), Some(c)) = (kept.get(*w as usize), to.get(k), colour.get(k)) else {
                continue;
            };
            let shape =
                shapes::Shape { at: s.0.as_slice(), normal: s.1.as_slice(), index: s.2.as_slice() };
            lot.add(&shape, &to, c);
        }
        let mut out: Array<Variant> = Array::new();
        out.push(&PackedVector3Array::from(lot.at.as_slice()).to_variant());
        out.push(&PackedVector3Array::from(lot.normal.as_slice()).to_variant());
        out.push(&PackedColorArray::from(lot.colour.as_slice()).to_variant());
        out.push(&PackedInt32Array::from(lot.index.as_slice()).to_variant());
        out
    }

    // ------------------------------------------------------------- a route grid
    // See pieces.rs and `CqbMatch`.

    /// Which connected piece of open ground each cell of an `n` by `n` grid is in,
    /// -1 for solid. `open` is 1 for a cell that is open.
    #[func]
    fn grid_pieces(&self, open: PackedByteArray, n: i64) -> PackedInt32Array {
        PackedInt32Array::from(pieces::pieces(open.as_slice(), n.max(0) as usize).as_slice())
    }

    /// The men's grid, `n` by `n` cells of `cell` metres from `corner`, over its
    /// cells `lo` to `hi` as it is now: the cells that are not what `was` says, each
    /// with what it is -- 0 shut, 1 open, 2 open with something shut beside it.
    #[func]
    fn grid_men(&self, corner: Vector2, cell: f64, n: i64, lo: Vector2i, hi: Vector2i, was: PackedByteArray,
            doors: PackedInt32Array) -> PackedInt32Array {
        let grid = pieces::Grid { corner, cell, n: n as i32 };
        let out = pieces::men(&grid, [lo.x, lo.y], [hi.x, hi.y], was.as_slice(), doors.as_slice());
        PackedInt32Array::from(out.as_slice())
    }

    /// Cells of that grid a man at `from` could go to: `hidden`, where what stands about
    /// stops a round from `mark` and from each of `others` reaching him on one knee; or
    /// where there is a clear way to `mark` for him to shoot along. Rings `rings` round
    /// `home`, the nearest first, `most` of them at the most; `apart` is how near the mark
    /// and how far from it, and `piece` which piece of open ground (any, below nought).
    #[func]
    fn grid_places(&self, corner: Vector2, cell: f64, n: i64, pieces: PackedInt32Array, home: Vector2i,
            rings: Vector2i, from: Vector3, mark: Vector3, hidden: bool, others: PackedVector3Array,
            apart: Vector2, piece: i64, most: i64) -> PackedInt32Array {
        let grid = pieces::Grid { corner, cell, n: n as i32 };
        let wanted = pieces::Wanted {
            from,
            mark,
            hidden,
            others: others.as_slice(),
            apart: (apart.x, apart.y),
            piece: piece as i32,
        };
        let out = pieces::places(&grid, pieces.as_slice(), [home.x, home.y], (rings.x, rings.y), &wanted,
            most.max(1) as usize);
        PackedInt32Array::from(out.as_slice())
    }

    /// The same grid as a picture, a point a cell (RGBA8).
    #[func]
    fn grid_picture(&self, open: PackedByteArray, solid: Color, street: Color) -> PackedByteArray {
        let bytes = |c: Color| [c.r, c.g, c.b, c.a].map(|v| (v as f64 * 255.0).round().clamp(0.0, 255.0) as u8);
        PackedByteArray::from(pieces::picture(open.as_slice(), bytes(solid), bytes(street)).as_slice())
    }

    // ------------------------------------------------------------- a car's body
    // See panels.rs, `CarWreck` and `CarDamage`.

    /// One surface of a car's body wrecked: its vertices, normals and colours.
    /// `how` and `paint` are laid out as `CarWreck.make` lays them.
    #[func]
    fn wreck_panels(&self, at: PackedVector3Array, normal: PackedVector3Array, colour: PackedColorArray,
            index: PackedInt32Array, how: PackedFloat64Array, paint: PackedColorArray) -> Array<Variant> {
        let mut out: Array<Variant> = Array::new();
        let (h, c) = (how.as_slice(), paint.as_slice());
        if h.len() < 20 || c.len() < 6 {
            return out;
        }
        let w = panels::Wreck {
            seed: h[0],
            y0: h[1],
            h: h[2],
            belt: h[3],
            roof: h[4],
            low: h[5],
            sag: h[6],
            shove: Vector2::new(h[7] as f32, h[8] as f32),
            mid: Vector3::new(h[9] as f32, h[10] as f32, h[11] as f32),
            half: Vector2::new(h[12] as f32, h[13] as f32),
            drop: h[14],
            lean: h[15],
            corner: Vector2::new(h[16] as f32, h[17] as f32),
            dent: h[18],
            burnt: h[19] > 0.5,
            rubber: [c[0], c[1]],
            soot: c[2],
            rust: c[3],
            ash: c[4],
            rim: c[5],
        };
        let (mut at, mut colour) = (at, colour);
        panels::wreck(&w, at.as_mut_slice(), colour.as_mut_slice());
        let n = panels::normals(at.as_slice(), index.as_slice(), normal.as_slice());
        out.push(&at.to_variant());
        out.push(&PackedVector3Array::from(n.as_slice()).to_variant());
        out.push(&colour.to_variant());
        out
    }

    /// A knock into a car's body at `p` along `d`: how far round it reaches, how
    /// deep, and the furthest any of it may be from `rest`, as it was built. Its
    /// vertices and normals, or nothing if none of it moved.
    #[func]
    fn dent_panels(&self, at: PackedVector3Array, rest: PackedVector3Array, normal: PackedVector3Array,
            p: Vector3, d: Vector3, reach: f64, depth: f64, most: f64) -> Array<Variant> {
        let mut at = at;
        let mut out: Array<Variant> = Array::new();
        if panels::dent(at.as_mut_slice(), rest.as_slice(), p, d, reach, depth, most) {
            let n = panels::normals(at.as_slice(), &[], normal.as_slice());
            out.push(&at.to_variant());
            out.push(&PackedVector3Array::from(n.as_slice()).to_variant());
        }
        out
    }

    /// Points on a car whose frame has been bent about `z`: one end of it (`end`,
    /// -1 the front and 1 the back) kinked by `turn`, or, `end` nought, the whole
    /// of it bowed in by `by` over `span` either way.
    #[func]
    fn bend_panels(&self, at: PackedVector3Array, z: f64, end: f64, turn: Basis, span: f64, by: f64)
            -> PackedVector3Array {
        let bend = if end == 0.0 {
            panels::Bend::Bow { z, span, by }
        } else {
            panels::Bend::Kink { z, end, turn }
        };
        let mut at = at;
        for v in at.as_mut_slice() {
            *v = bend.of(*v);
        }
        at
    }

    /// Flat normals for the triangles `at`, facing the way `was` did.
    #[func]
    fn flat_normals(&self, at: PackedVector3Array, was: PackedVector3Array) -> PackedVector3Array {
        PackedVector3Array::from(panels::normals(at.as_slice(), &[], was.as_slice()).as_slice())
    }

    // ------------------------------------------------------------- a broken wall
    // See walls.rs and `BuildingShell`.

    /// A stretch of wall that has been broken up, as it is drawn: its triangles and
    /// their normals, then those of the cracks in it and where on a crack each
    /// corner is. `how` is laid out as `BuildingShell._piece_arrays` lays it.
    #[func]
    fn broken_wall(&self, how: PackedFloat64Array, mid: Vector3, outline: PackedVector2Array,
            cracked: PackedFloat64Array, seeds: PackedInt64Array) -> Array<Variant> {
        let mut out: Array<Variant> = Array::new();
        let &[along, up, long, high, thick, across, tall, runs_x, deep] = how.as_slice() else {
            return out;
        };
        let drawn = walls::Wall {
            along: along as usize,
            up: up as usize,
            size: [long, high, thick],
            cell: [across, tall],
            runs_x: runs_x > 0.5,
            mid,
            deep,
            outline: outline.as_slice(),
            cracked: cracked.as_slice(),
            seeds: seeds.as_slice(),
            seen: [true, true],
        }
        .draw();
        for corners in [&drawn.at, &drawn.normal, &drawn.crack_at, &drawn.crack_normal] {
            out.push(&PackedVector3Array::from(corners.as_slice()).to_variant());
        }
        out.push(&PackedVector2Array::from(drawn.crack_uv.as_slice()).to_variant());
        out
    }

    /// A column that something has come off: what `broken_wall` gives, of its cover, and
    /// then the triangles of what is behind it, which way they face and their colours.
    /// `how` is laid out as `BuildingShell._draw_column` lays it.
    #[func]
    fn broken_column(&self, how: PackedFloat64Array, mid: Vector3, outline: PackedVector2Array,
            cracked: PackedFloat64Array, seeds: PackedInt64Array, eaten: PackedFloat64Array) -> Array<Variant> {
        let mut out: Array<Variant> = Array::new();
        let &[wide, high, cover, up, a, b, c, d, deep, foot, head] = how.as_slice() else {
            return out;
        };
        let (drawn, rough) = walls::Column {
            size: [wide, high, cover],
            mid,
            up: up as usize,
            across: [a, b, c, d].map(|n| n as usize),
            deep,
            outline: outline.as_slice(),
            cracked: cracked.as_slice(),
            seeds: seeds.as_slice(),
            eaten: eaten.as_slice(),
            broken: [foot > 0.5, head > 0.5],
        }
        .draw();
        for corners in [&drawn.at, &drawn.normal, &drawn.crack_at, &drawn.crack_normal] {
            out.push(&PackedVector3Array::from(corners.as_slice()).to_variant());
        }
        out.push(&PackedVector2Array::from(drawn.crack_uv.as_slice()).to_variant());
        for corners in [&rough.at, &rough.normal] {
            out.push(&PackedVector3Array::from(corners.as_slice()).to_variant());
        }
        out.push(&PackedColorArray::from(rough.colour.as_slice()).to_variant());
        out
    }

    /// Boxes as they are drawn, [corners, the way each faces]: `corners` and `faces`
    /// are one box a metre across, `boxes` the size and the middle of each of them.
    #[func]
    fn stamped(&self, corners: PackedVector3Array, faces: PackedVector3Array, boxes: PackedVector3Array) -> Array<Variant> {
        let (at, normal) = walls::stamped(corners.as_slice(), faces.as_slice(), boxes.as_slice());
        [at, normal].iter().map(|v| PackedVector3Array::from(v.as_slice()).to_variant()).collect()
    }

    /// Which pieces of the first `asked` of some parts of a building have nothing
    /// to hold them up: [part, piece] each. As `BuildingShell._drop_loose` lays it
    /// all out.
    #[func]
    fn loose_pieces(&self, parts: PackedVector3Array, grid: PackedInt32Array, standing: PackedByteArray,
            asked: i64, ground: f64, block: f64) -> PackedInt32Array {
        let out = walls::loose(parts.as_slice(), grid.as_slice(), standing.as_slice(), asked.max(0) as usize,
            ground, block);
        PackedInt32Array::from(out.as_slice())
    }

    // ------------------------------------------------------------- a head
    // See face.rs, and `Anatomy`.

    /// A head with a face of cast `cast` (nose, jaw, brow, cheek, lips, chin,
    /// female, gape), or what grows on one: `layer` "skin", "hair", "beard" or
    /// "brows", `style` which hair or beard, `thick` how thick the brows. Its
    /// vertices, normals and colours, and how far out its coarser levels are.
    #[func]
    fn face_shell(&self, layer: GString, style: GString, thick: f64, cast: PackedFloat64Array)
            -> Array<Variant> {
        let c = cast.as_slice();
        let mut out: Array<Variant> = Array::new();
        if c.len() < 8 {
            return out;
        }
        let cast = face::Cast {
            nose: c[0],
            jaw: c[1],
            brow: c[2],
            cheek: c[3],
            lips: c[4],
            chin: c[5],
            female: c[6] > 0.5,
            gape: c[7] > 0.5,
        };
        let style = style.to_string();
        let layer = match layer.to_string().as_str() {
            "hair" => face::Layer::Hair(&style),
            "beard" => face::Layer::Beard(&style),
            "brows" => face::Layer::Brows(thick),
            _ => face::Layer::Skin,
        };
        let s = face::shell(&cast, &layer);
        out.push(&PackedVector3Array::from(s.at.as_slice()).to_variant());
        out.push(&PackedVector3Array::from(s.normal.as_slice()).to_variant());
        out.push(&PackedColorArray::from(s.colour.as_slice()).to_variant());
        out.push(&PackedFloat32Array::from(s.out_by.as_slice()).to_variant());
        out
    }

    /// The triangles of any head, taking every `step` lines of its grid.
    #[func]
    fn face_grid(&self, step: i64) -> PackedInt32Array {
        PackedInt32Array::from(face::grid(step.clamp(1, 8) as usize).as_slice())
    }

    #[func]
    fn face_uvs(&self) -> PackedVector2Array {
        PackedVector2Array::from(face::uvs().as_slice())
    }

    // ------------------------------------------------- what stands on it
    // See solid.rs: the boxes `Obstacles` keeps, and what is asked of them.

    #[func]
    fn solid_clear(&self) {
        solid::clear();
    }

    /// The road bridges' decks, a length of one to a row, and the lengths of
    /// them that are down: see `RoadNet._tell_decks`.
    #[func]
    fn decks_lay(&self, rows: PackedFloat64Array, down: PackedInt32Array) {
        decks::lay(rows.as_slice(), down.as_slice());
    }

    #[func]
    fn decks_cut(&self, down: PackedInt32Array) {
        decks::cut(down.as_slice());
    }

    /// How far along a line a standing deck is, as a fraction of it, or 1.
    #[func]
    fn decks_line(&self, from: Vector3, to: Vector3) -> f64 {
        decks::line(from, to)
    }

    /// Is something `r` across standing at `p` inside a deck or the girder under
    /// it, from `lo` over its feet up to `hi`?
    #[func]
    fn decks_overlap(&self, p: Vector3, r: f64, lo: f64, hi: f64) -> bool {
        decks::overlaps(p, r, lo, hi)
    }

    /// The top of a deck at (x, z) no more than a step over `y`, or -1e9.
    #[func]
    fn decks_floor(&self, x: f64, z: f64, y: f64) -> f64 {
        decks::floor(x, z, y)
    }

    /// A pane of glass for rounds to go through, by its number in `Glass`; a
    /// `window` is set in whatever stands round it now.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn air_pane(&self, id: i64, mid: Vector3, face: Vector3, along: Vector3, up: Vector3, half_w: f64,
            half_h: f64, window: bool) {
        flight::pane(id, mid, face, along, up, half_w, half_h, window);
    }

    /// Those of some windows that have lost any of the wall they were set in.
    #[func]
    fn air_panes_loose(&self, ids: PackedInt32Array) -> PackedInt32Array {
        PackedInt32Array::from(flight::panes_loose(ids.as_slice()).as_slice())
    }

    #[func]
    fn air_pane_gone(&self, id: i64) {
        flight::pane_gone(id);
    }

    /// Every street lamp's lantern, and how near a round puts one out.
    #[func]
    fn air_lanterns(&self, at: PackedVector3Array, near: f64) {
        flight::lanterns(at.as_slice(), near);
    }

    /// Lamps in buildings: so many more, or, `afresh`, all there are.
    #[func]
    fn air_lamps(&self, at: PackedVector3Array, near: f64, afresh: bool) {
        flight::lamps(at.as_slice(), near, afresh);
    }

    /// What moves, this tick: see `Tracer._look_about`.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn air_about(&self, spin: Vector3, men: PackedVector3Array, men_side: PackedInt32Array, men_reach: f64,
            things: PackedVector3Array, side: PackedInt32Array, reach: PackedFloat32Array,
            rest: PackedVector4Array, pools: PackedVector4Array) {
        flight::about(spin, [
            (men.as_slice(), men_side.as_slice(), &[men_reach as f32]),
            (things.as_slice(), side.as_slice(), reach.as_slice()),
        ], rest.as_slice(), pools.as_slice());
    }

    /// A round's velocity after a tick (x, y, z), and whether there is nothing
    /// in the way of it (w, 1) or there may be (0 or less, by what: `Met`).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn air_fly(&self, from: Vector3, vel: Vector3, drag: f64, dt: f64, flown: f64, side: i64,
            flags: i64) -> Vector4 {
        flight::fly(from, vel, drag, dt, flown, side, flags as u32)
    }

    /// How far on a bomb comes down from where it is let go: `flight::carry`.
    #[func]
    fn air_carry(&self, base: f64, height: f64, speed: f64, drag: f64, spin: Vector3) -> f64 {
        flight::carry(base, height, speed, drag, spin)
    }

    /// The boxes `ids` as they are in `Obstacles._ent` and `_dead` now.
    #[func]
    fn solid_take(&self, ent: PackedFloat32Array, dead: PackedByteArray, ids: PackedInt32Array) {
        solid::take(ent.as_slice(), dead.as_slice(), ids.as_slice());
    }

    /// Box `id` is a frame round glass: nothing at all to a round.
    #[func]
    fn solid_open(&self, id: i64) {
        solid::open(id);
    }

    /// Box `id` is a door, shut: a route goes through it.
    #[func]
    fn solid_door(&self, id: i64) {
        solid::door(id);
    }

    /// Box `id` hides who is behind it, and stops nothing: a hedge, a car's panels.
    #[func]
    fn solid_light(&self, id: i64) {
        solid::light(id);
    }

    /// The boxes `ids` are part of a building that has been opened up, or no
    /// more: left off the map, which has its outline.
    #[func]
    fn solid_indoor(&self, ids: PackedInt32Array, on: bool) {
        solid::indoor(ids.as_slice(), on);
    }

    /// What a map draws of a rectangle of ground, [corners, colours], three
    /// corners to a triangle, in metres from `at`. See `Obstacles.mapped`.
    #[func]
    fn solid_map(&self, lo: Vector2, hi: Vector2, at: Vector2, limit: i64, thin: f64,
            rows: PackedFloat32Array, hides: i64, high: Color, low: Color) -> VarArray {
        let (corners, paint) = solid::map(lo, hi, at, limit.max(0) as usize, thin, rows.as_slice(),
            hides.max(0) as usize, [high, low]);
        varray![
            &PackedVector2Array::from(corners.as_slice()),
            &PackedColorArray::from(paint.as_slice()),
        ]
    }

    /// How far along a line the first box is, as a fraction of it. What it was
    /// is `solid_met`, and how far along the line comes out of it `solid_exit`.
    #[func]
    fn solid_segment(&self, from: Vector3, to: Vector3) -> f64 {
        solid::segment(from, to)
    }

    #[func]
    fn solid_met(&self) -> i64 {
        solid::met().0
    }

    #[func]
    fn solid_exit(&self) -> f64 {
        solid::met().1
    }

    /// The first box within `r` of `p` across the ground that stands anywhere
    /// between `from` and `to` over it, or -1.
    #[func]
    fn solid_stands(&self, p: Vector3, r: f64, from: f64, to: f64, rails: bool) -> i64 {
        solid::stands(p, r, from, to, rails)
    }

    /// The highest top at (x, z) no more than a step over `y`, or `best`.
    #[func]
    fn solid_floor(&self, x: f64, z: f64, y: f64, best: f64) -> f64 {
        solid::floor(x, z, y, best)
    }

    /// The highest top at (x, z) of what starts below `below`.
    #[func]
    fn solid_clear_over(&self, x: f64, z: f64, below: f64) -> f64 {
        solid::clear_over(x, z, below)
    }

    #[func]
    fn solid_top(&self, x: f64, z: f64) -> f64 {
        solid::top(x, z)
    }

    /// Every box standing that is filed in a rectangle of ground, once each.
    #[func]
    fn solid_ids(&self, lo: Vector2, hi: Vector2, soft: bool) -> PackedInt32Array {
        PackedInt32Array::from(solid::ids_in(lo, hi, soft).as_slice())
    }

    /// Those of them that are no narrower than `least` either way from their middles.
    #[func]
    fn solid_wide(&self, lo: Vector2, hi: Vector2, least: f64) -> PackedInt32Array {
        PackedInt32Array::from(solid::wide_in(lo, hi, least as f32).as_slice())
    }

    /// The boxes standing within `within` of `at` on the flat, the nearest first and
    /// no more than `most` of them.
    #[func]
    fn solid_near(&self, at: Vector3, within: f64, most: i64) -> PackedInt32Array {
        PackedInt32Array::from(solid::near(at, within, most.max(0) as usize).as_slice())
    }

    /// Squares with anything in them, boxes filed in them all told, and the
    /// most in one.
    #[func]
    fn solid_filed(&self) -> Vector3i {
        let (squares, all, most) = solid::filed();
        Vector3i::new(squares as i32, all as i32, most as i32)
    }

    // --------------------------------------------------------- route planning
    // See nav.rs: routes across the whole map, found on the pool.

    /// Where the obstacle field has changed since last time (x0, z0, x1, z1
    /// each); `all` to look again at everything.
    #[func]
    fn nav_changed(&self, rects: PackedFloat32Array, all: bool) {
        nav::changed(rects.as_slice(), all);
    }

    /// The bridge decks: an Array of PackedVector2Array, and an Array of
    /// PackedByteArray, one per deck, 1 where a segment has come down.
    #[func]
    fn nav_set_decks(&self, lines: Array<Variant>, tops: Array<Variant>, cuts: Array<Variant>) {
        let mut ls = Vec::new();
        let mut ys = Vec::new();
        let mut cs = Vec::new();
        for i in 0..lines.len() {
            let pl: PackedVector2Array = lines.at(i).try_to().unwrap_or_default();
            ls.push(pl.as_slice().iter().map(|p| [p.x, p.y]).collect::<Vec<_>>());
            let ty: PackedFloat32Array = if i < tops.len() {
                tops.at(i).try_to().unwrap_or_default()
            } else {
                PackedFloat32Array::new()
            };
            ys.push(ty.as_slice().to_vec());
            let cb: PackedByteArray = if i < cuts.len() {
                cuts.at(i).try_to().unwrap_or_default()
            } else {
                PackedByteArray::new()
            };
            cs.push(cb.as_slice().iter().map(|b| *b != 0).collect::<Vec<_>>());
        }
        nav::set_decks(ls, ys, cs);
    }

    /// Forget every cost tile: the chart moved or the world was built again.
    #[func]
    fn nav_reset(&self) {
        nav::reset();
    }

    /// Find a ground route on the pool, for `who` 0 (on foot) or 1 (wheels).
    #[func]
    fn nav_ground(&self, id: i64, who: i64, from: Vector3, to: Vector3) {
        nav::request_ground(id, who.clamp(0, 1) as usize, from.x, from.y, from.z, to.x, to.y, to.z);
    }

    /// Find an air route on the pool: `threats` is x, z, radius each.
    #[func]
    fn nav_air(&self, id: i64, from: Vector3, to: Vector3, agl: f64, climb: f64,
            threats: PackedFloat32Array) {
        nav::request_air(id, from.x, from.z, to.x, to.z, agl as f32, climb as f32,
            threats.as_slice().to_vec());
    }

    /// The routes finished since last asked: [id, points, reached, ms] each.
    #[func]
    fn nav_take(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for d in nav::take() {
            let pts: Vec<Vector3> = d.pts.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect();
            let mut e = Array::<Variant>::new();
            e.push(&d.id.to_variant());
            e.push(&PackedVector3Array::from(pts.as_slice()).to_variant());
            e.push(&d.reached.to_variant());
            e.push(&(d.ms as f64).to_variant());
            out.push(&e.to_variant());
        }
        out
    }

    /// Ground route now, on this thread, for a test that wants to time it.
    #[func]
    fn nav_ground_now(&self, who: i64, from: Vector3, to: Vector3) -> PackedVector3Array {
        let (pts, _) = nav::ground_route(who.clamp(0, 1) as usize, from.x, from.y, from.z,
            to.x, to.y, to.z);
        let v: Vec<Vector3> = pts.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect();
        PackedVector3Array::from(v.as_slice())
    }

    /// The same, for a whole batch of points at once.
    #[func]
    fn road_distances_at(&self, pts: PackedVector2Array, far: f64)
            -> PackedFloat32Array {
        let far = far as f32;
        let p = pts.as_slice();
        let out = match index::segments() {
            Some(g) => pool::each(p.len(), FEW / 2, |k| g.distance(p[k].x, p[k].y, far)),
            None => vec![far; p.len()],
        };
        PackedFloat32Array::from(out.as_slice())
    }

    // ------------------------------------------------------------ routing

    /// Every leg at once. `ends` is a flat run of a, b, a, b... and what comes
    /// back is one polyline per pair, empty where there is no route -- or where
    /// the only route was a causeway across open sea.
    ///
    /// The whole search is in here: the cost function reads the height field
    /// directly, so a hundred thousand node expansions cross no boundary at
    /// all, and the legs themselves run on every core.
    #[func]
    fn route_many(&self, ends: PackedVector2Array) -> Array<PackedVector2Array> {
        let w = world();
        let jobs: Vec<((f32, f32), (f32, f32))> = ends
            .as_slice()
            .chunks_exact(2)
            .map(|c| ((c[0].x, c[0].y), (c[1].x, c[1].y)))
            .collect();
        let clock = std::time::Instant::now();
        let nodes = AtomicUsize::new(0);
        let done: Vec<Vec<(f32, f32)>> = jobs
            .par_iter()
            .map(|(a, b)| {
                let (line, n) = router::route(w, *a, *b);
                nodes.fetch_add(n, Ordering::Relaxed);
                line
            })
            .collect();
        LAST_NODES.store(nodes.load(Ordering::Relaxed), Ordering::Relaxed);
        LAST_MS.store(clock.elapsed().as_millis() as usize, Ordering::Relaxed);
        let mut out: Array<PackedVector2Array> = Array::new();
        for (line, (a, b)) in done.into_iter().zip(jobs.iter()) {
            // A leg that walks several times the distance between its own ends
            // is not a road anybody would build.
            //
            // The router will always find *a* way round, and where the way
            // round is an airfield's approach keep-out or the far bank of a
            // firth, what it finds is a route that leaves a place, goes eight
            // kilometres past where it was going, and comes back -- which is
            // the looping this was reported for. The same judgement is already
            // made about water: past `MAX_CROSSING` the leg is abandoned "and
            // the network is left to find another way round, or to leave that
            // place unconnected, which is the truth about it". Two places you
            // cannot get between in less than four times the distance are not
            // neighbours, and the network reaches them another way.
            let direct = ((a.0 - b.0).powi(2) + (a.1 - b.1).powi(2)).sqrt();
            let mut walked = 0.0f32;
            for pair in line.windows(2) {
                walked += ((pair[1].0 - pair[0].0).powi(2)
                    + (pair[1].1 - pair[0].1).powi(2)).sqrt();
            }
            if direct > 2000.0 && walked > direct * ROUTE_DETOUR {
                out.push(&PackedVector2Array::new());
                continue;
            }
            let mut pa = PackedVector2Array::new();
            for p in line {
                pa.push(Vector2::new(p.0, p.1));
            }
            out.push(&pa);
        }
        out
    }

    /// Nodes expanded and wall time of the last `route_many`.
    #[func]
    fn route_stats(&self) -> Vector2 {
        Vector2::new(
            LAST_NODES.load(Ordering::Relaxed) as f32,
            LAST_MS.load(Ordering::Relaxed) as f32,
        )
    }

    // ------------------------------------------------------------- survey

    /// The whole road survey, from the routed polylines to the finished
    /// alignment: stations at survey spacing, a design profile for each line,
    /// the relaxation that makes roads meeting at a junction agree, and the
    /// classification of what has to be carried on a deck or bored through.
    ///
    /// `lines` is every routed polyline end to end and `starts` where each one
    /// begins, plus a final entry holding the total. What comes back is the
    /// stations, the profile, the untouched ground under them, the per-station
    /// structure flag, and the new starts -- the stations are chained here, so
    /// there are far more of them coming out than went in.
    ///
    /// All of it in one call. Handing it back a pass at a time was eighty
    /// thousand stations crossing the boundary twenty-odd times, and it was the
    /// longest thing left in world generation once routing went native.
    #[func]
    fn survey(&self, lines: PackedVector2Array, starts: PackedInt32Array,
            passes: i64) -> Array<Variant> {
        let src = lines.as_slice();
        let st = starts.as_slice();
        let n_lines = st.len().saturating_sub(1);
        // stations, line by line, at survey spacing
        let chained: Vec<Vec<(f32, f32)>> = (0..n_lines)
            .into_par_iter()
            .map(|li| {
                let seg: Vec<(f32, f32)> = src[st[li] as usize..st[li + 1] as usize]
                    .iter()
                    .map(|v| (v.x, v.y))
                    .collect();
                survey::chain(&survey::fillet(&seg), survey::SURVEY_STEP)
            })
            .collect();
        let mut p: Vec<(f32, f32)> = Vec::new();
        let mut out_starts: Vec<i32> = Vec::with_capacity(n_lines + 1);
        for line in &chained {
            out_starts.push(p.len() as i32);
            p.extend_from_slice(line);
        }
        out_starts.push(p.len() as i32);
        // the ground under every station, before any road is on it
        let w = world();
        let sample = |p: &[(f32, f32)]| -> Vec<f32> {
            p.par_iter()
                .map(|q| ground_at(w, corridor(), q.0, q.1, G_FIELDS))
                .collect()
        };
        let mut g: Vec<f32> = sample(&p);
        // the valleys worth a viaduct, found before the design can settle into
        // them -- and carried through, because what is a structure is decided
        // again at the end against the same marks
        let mut deck = survey::vales(&p, &g, &out_starts);
        // and each one laid straight across, then found again on the new line
        if let Some((np, ns)) = survey::straighten(&p, &out_starts, &deck) {
            p = np;
            out_starts = ns;
            g = sample(&p);
            deck = survey::vales(&p, &g, &out_starts);
        }
        // the design profile and the gradient allowance it needed, then the
        // relaxation between lines
        let mut y = vec![0f32; p.len()];
        let mut gr = vec![0f32; p.len()];
        {
            let parts: Vec<(usize, Vec<f32>, Vec<f32>)> = (0..n_lines)
                .into_par_iter()
                .map(|li| {
                    let (a0, a1) =
                        (out_starts[li] as usize, out_starts[li + 1] as usize);
                    let (seg, allow) =
                        survey::design(&p[a0..a1], &g[a0..a1], &deck[a0..a1]);
                    (a0, seg, allow)
                })
                .collect();
            for (a0, seg, allow) in parts {
                y[a0..a0 + seg.len()].copy_from_slice(&seg);
                gr[a0..a0 + allow.len()].copy_from_slice(&allow);
            }
        }
        survey::relax(&mut p, &mut y, &gr, &out_starts, passes as i32);
        // Welding moved the stations, so the ground under them is not the
        // ground the design was drawn against any more.
        let g: Vec<f32> = p
            .par_iter()
            .map(|q| ground_at(w, corridor(), q.0, q.1, G_FIELDS))
            .collect();
        let (y, flags) = survey::finish(&p, &y, &g, &gr, &out_starts, &deck);
        let mut out: Array<Variant> = Array::new();
        let pv: Vec<Vector2> = p.iter().map(|q| Vector2::new(q.0, q.1)).collect();
        out.push(&PackedVector2Array::from(pv.as_slice()).to_variant());
        out.push(&PackedFloat32Array::from(y.as_slice()).to_variant());
        out.push(&PackedFloat32Array::from(g.as_slice()).to_variant());
        out.push(&PackedByteArray::from(flags.as_slice()).to_variant());
        out.push(&PackedInt32Array::from(out_starts.as_slice()).to_variant());
        out
    }

    /// The largest height difference a driver would see between the road under
    /// the wheels and another stretch running alongside it. Measured rather
    /// than assumed, and only asked for by the harness.
    #[func]
    fn worst_tie(&self, pts: PackedVector2Array, ys: PackedFloat32Array,
            flags: PackedByteArray, starts: PackedInt32Array) -> f64 {
        let p: Vec<(f32, f32)> = pts.as_slice().iter().map(|v| (v.x, v.y)).collect();
        survey::worst_tie(&p, ys.as_slice(), flags.as_slice(), starts.as_slice())
            as f64
    }

    // ------------------------------------------------------------- raster

    /// The road network and the town footprints, rasterised into the two
    /// channel mask the ground shader paints from. `discs` is (x, z, solid,
    /// fade, channel) and `caps` is (ax, az, bx, bz, solid, fade, channel).
    #[func]
    fn ground_mask(&self, discs: PackedFloat32Array, caps: PackedFloat32Array,
            n: i64, half: f64, centre: Vector2) -> Array<Variant> {
        let mut stamps: Vec<raster::Stamp> = Vec::new();
        for q in discs.as_slice().chunks_exact(5) {
            stamps.push(raster::Stamp {
                ax: q[0], az: q[1], bx: q[0], bz: q[1],
                solid: q[2], fade: q[3], channel: q[4] as u8,
            });
        }
        for q in caps.as_slice().chunks_exact(7) {
            stamps.push(raster::Stamp {
                ax: q[0], az: q[1], bx: q[2], bz: q[3],
                solid: q[4], fade: q[5], channel: q[6] as u8,
            });
        }
        let (buf, road, town) = pool::by_caller(|| raster::ground_mask(&stamps, n.max(0) as usize,
            half as f32, centre.x, centre.y));
        let mut out: Array<Variant> = Array::new();
        out.push(&PackedByteArray::from(buf.as_slice()).to_variant());
        out.push(&Vector2::new(road as f32, town as f32).to_variant());
        out
    }

    /// Temperature and moisture over the whole world, as the half float pairs
    /// `Image.FORMAT_RGH` holds.
    #[func]
    fn climate_map(&self, n: i64, half: f64) -> PackedByteArray {
        let buf = raster::climate_map(n.max(0) as usize, half as f32);
        PackedByteArray::from(buf.as_slice())
    }

    /// The same picture on the planet: sampled on the direction, so a place
    /// keeps its climate when the chart moves off it.
    #[func]
    fn climate_map_globe(&self, n: i64, half: f64) -> PackedByteArray {
        let c = sphere::chart();
        PackedByteArray::from(
            sphere::climate_globe(&c, n.max(1) as usize, half as f32).as_slice())
    }

    /// The same, off the main thread. The ground keeps the climate it has until
    /// this lands, which after a chart move is a few frames of colour drawn for
    /// the country next door rather than half a second of nothing at all.
    #[func]
    fn climate_request(&self, n: i64, half: f64) -> bool {
        let c = sphere::chart();
        let n = n.max(1) as usize;
        let half = half as f32;
        bake_start(&CLIMATE, move || sphere::climate_globe(&c, n, half))
    }

    #[func]
    fn climate_ready(&self) -> bool {
        bake_ready(&CLIMATE)
    }

    #[func]
    fn climate_take(&self) -> PackedByteArray {
        PackedByteArray::from(bake_take(&CLIMATE).as_slice())
    }



    /// The tactical map's background: hill-shaded relief in biome colour with
    /// the road network over it, as RGB8.
    #[func]
    fn map_relief(&self, n: i64, half: f64) -> PackedByteArray {
        static EMPTY: std::sync::OnceLock<index::SegGrid> =
            std::sync::OnceLock::new();
        let segs = index::segments()
            .unwrap_or_else(|| EMPTY.get_or_init(|| index::SegGrid::build(&[], 256.0)));
        let buf = raster::relief(n.max(0) as usize, half as f32, segs);
        PackedByteArray::from(buf.as_slice())
    }

    /// The blended biome weights at a point, in the order snow, rock, forest,
    /// grass, steppe, sand, marsh.
    #[func]
    fn biome_weights(&self, x: f64, z: f64, y: f64, slope: f64)
            -> PackedFloat32Array {
        let w = raster::biome_weights(x as f32, z as f32, y as f32, slope as f32);
        PackedFloat32Array::from(w.as_slice())
    }

    // ------------------------------------------------------------- reporting

    /// Loading is over: from here on this thread, the one that asks, does not
    /// wait behind what the scripts' own threads ask for. See `pool`.
    #[func]
    fn playing(&self) {
        pool::playing();
    }

    /// How many threads the pool will actually use, so the game can say so.
    #[func]
    fn threads(&self) -> i64 {
        rayon::current_num_threads() as i64
    }

    /// What the survey builds to: the ruling gradient, what it may be pushed
    /// to, the hairpin nothing may exceed, the ordinary cutting and embankment,
    /// and the deepest and tallest either is ever allowed to reach. Read rather
    /// than written down twice, so a harness measures the road against the
    /// numbers the road was actually built to.
    #[func]
    fn survey_limits(&self) -> PackedFloat32Array {
        PackedFloat32Array::from([
            survey::ROAD_GRADE,
            survey::ROAD_GRADE_MAX,
            survey::GRADE_HAIRPIN,
            survey::ROAD_CUT_MAX,
            survey::ROAD_FILL_MAX,
            survey::CUT_HARD,
            survey::FILL_HARD,
            survey::SURVEY_STEP,
        ].as_slice())
    }

    /// The flag values `ground` and its batch forms take, so the two sides
    /// cannot disagree about what they mean.
    #[func]
    fn ground_flags(&self) -> Vector3 {
        Vector3::new(G_ROADS as f32, G_FIELDS as f32, G_ALL as f32)
    }
}
