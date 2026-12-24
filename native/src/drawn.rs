//! The ground under a vehicle: the height, the slope and the grip at each of a
//! set of points, off the field (`on_field`) or, near the eye, off the terrain
//! mesh as it is drawn (`on_mesh`).
//!
//! A point on the mesh needs the three corners of the triangle under it, and
//! a corner is the whole of the planet's field worked out at one place. A car
//! asks about its four wheels and twenty-two points of its underside, all of
//! them within a few metres, a hundred and twenty times a second -- the same
//! handful of corners every time. Worked out afresh for every point they were
//! five of the nine milliseconds a frame that a race spent on its cars, so
//! they are kept (`Corners`).

use crate::chunk;
use crate::tree;
use crate::world::{edition, Edition, Ground};
use godot::builtin::Vector3;
use std::cell::RefCell;

/// How many corners are kept. A car is over a cell for a fifth of a second and
/// touches a dozen corners while it is; a grid of them is a few hundred.
const KEPT_BITS: u32 = 12;

/// The heights of the mesh corners lately asked about, in the frame the mesh
/// is built in (`Ground::at`).
///
/// A corner is on the grid, so the same one comes to the same two numbers to
/// the last bit, and is looked up by them. What its height rests on is which
/// world this is, and when that changes everything kept is forgotten.
struct Corners {
    of: Edition,
    kept: Vec<(u32, u32, f32)>,
}

/// No corner is at this: it is not a number.
const NONE: (u32, u32, f32) = (u32::MAX, u32::MAX, 0.0);

thread_local! {
    static CORNERS: RefCell<Corners> = const {
        RefCell::new(Corners { of: Edition::NONE, kept: Vec::new() })
    };
}

impl Corners {
    fn turn_to(&mut self, now: Edition) {
        if self.of != now || self.kept.is_empty() {
            self.of = now;
            self.kept.clear();
            self.kept.resize(1 << KEPT_BITS, NONE);
        }
    }

    #[inline]
    fn at(&mut self, g: &Ground, x: f32, z: f32) -> f32 {
        let (kx, kz) = (x.to_bits(), z.to_bits());
        let h = kx.wrapping_mul(0x9E37_79B1) ^ kz.wrapping_mul(0x85EB_CA77);
        let slot = &mut self.kept[(h >> (32 - KEPT_BITS)) as usize];
        if slot.0 != kx || slot.1 != kz {
            *slot = (kx, kz, g.at(x, z));
        }
        slot.2
    }
}

/// How far either side of a wheel the field's slope is taken: `Sim.normal_at`.
const E: f32 = 3.0;

/// One point on the field, as `Sim.height_at`, `Sim.normal_at` and
/// `Sim.surface_grip` have it.
///
/// In the air it is given its height and nothing else: without a contact there
/// is no normal to stand on and no surface to grip.
fn field_row(g: &Ground, w: Vector3, r: f64, out: &mut [f64]) {
    let h = g.height(w.x, w.z);
    out[0] = h;
    if h + r <= w.y as f64 {
        return;
    }
    // narrowed into a `Vector3` and normalised there, because that is what the
    // script does with it
    let dx = (g.height(w.x - E, w.z) - g.height(w.x + E, w.z)) as f32;
    let dz = (g.height(w.x, w.z - E) - g.height(w.x, w.z + E)) as f32;
    lean(dx, 2.0 * E, dz, out);
    out[4] = g.grip(w.x, w.z) as f64;
}

/// A normal that points along (x, y, z), into its three places in a row.
fn lean(x: f32, y: f32, z: f32, out: &mut [f64]) {
    let len = (x * x + y * y + z * z).sqrt();
    let inv = if len > 0.0 { 1.0 / len } else { 0.0 };
    out[1] = (x * inv) as f64;
    out[2] = (y * inv) as f64;
    out[3] = (z * inv) as f64;
}

/// Every point on the field: five numbers each.
pub fn on_field(pts: &[Vector3], radii: &[f64]) -> Vec<f64> {
    let g = Ground::now();
    let mut out = vec![0f64; pts.len() * 5];
    for (k, row) in out.chunks_exact_mut(5).enumerate() {
        field_row(&g, pts[k], radii.get(k).copied().unwrap_or(0.0), row);
    }
    out
}

/// Every point on the mesh: the terrain tree's own triangle under it, at the
/// detail the tree has there, its corners morphed as the ground shader morphs
/// them, and that triangle's slope. `tree_eye` is where the tree was last laid
/// out from, which says what detail is drawn where; `cam` is the camera now,
/// which says how far each corner is blended towards the level above.
///
/// A flight deck, or anywhere outside the tree, is the field.
pub fn on_mesh(pts: &[Vector3], radii: &[f64], tree_eye: Vector3, cam: Vector3) -> Vec<f64> {
    // Asked before the ground is: were a new world published between the two,
    // this one's heights would be kept as the old one's, and forgotten.
    let now = edition();
    CORNERS.with_borrow_mut(|c| {
        c.turn_to(now);
        mesh_rows(c, pts, radii, tree_eye, cam)
    })
}

fn mesh_rows(c: &mut Corners, pts: &[Vector3], radii: &[f64], tree_eye: Vector3, cam: Vector3)
        -> Vec<f64> {
    // Mirrors `SPLIT_K` in the ground shader: a corner starts towards the level
    // above at SPLIT_K of its chunk's spans and is all the way there at twice
    // that.
    const SPLIT_K: f32 = 2.0;
    let g = Ground::now();
    let d = Ground::land().drawn();
    let eye = [tree_eye.x, tree_eye.y, tree_eye.z];
    let mut out = vec![0f64; pts.len() * 5];
    // The leaf of the tree the last point was in: its depth, its corner and
    // how big it is. The next is nearly always in it as well, and finding one
    // is a walk down from the root with the tree's own locks held.
    let mut leaf = (0i32, 0f32, 0f32, -1f32);
    for (k, row) in out.chunks_exact_mut(5).enumerate() {
        let w = pts[k];
        let r = radii.get(k).copied().unwrap_or(0.0);
        if !tree::in_root(w.x, w.z) || g.on_deck(w.x, w.z) {
            field_row(&g, w, r, row);
            continue;
        }
        let (_, lx, lz, size) = leaf;
        if !(w.x >= lx && w.z >= lz && w.x < lx + size && w.z < lz + size) {
            let depth = tree::depth_at(w.x, w.z, eye);
            let size = chunk::span_at(depth);
            leaf = (depth, (w.x / size).floor() * size, (w.z / size).floor() * size, size);
        }
        let span = leaf.3;
        if leaf.0 <= 0 {
            field_row(&g, w, r, row);
            continue;
        }
        let cell = span / chunk::CELLS as f32;
        let lo = SPLIT_K * span;
        let x0 = (w.x / cell).floor() * cell;
        let z0 = (w.z / cell).floor() * cell;
        let tx = (w.x - x0) / cell;
        let tz = (w.z - z0) / cell;
        // the triangle's three corners, as (x, z) offsets in cells: the chunk
        // splits each cell (0,0)-(1,1), as `surfaces_at` has it
        let lower = tz <= tx;
        let corners: [(f32, f32); 3] = if lower {
            [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0)]
        } else {
            [(0.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        };
        let mut hv = [0f32; 3];
        for (hc, &(ox, oz)) in hv.iter_mut().zip(corners.iter()) {
            let vx = x0 + ox * cell;
            let vz = z0 + oz * cell;
            // As the mesh holds it, which on the flat world is before the
            // planet's curve is taken off, and is where the shader measures
            // from.
            let held = c.at(&d, vx, vz);
            let h = d.to_world(held, vx, vz);
            let (dxc, dyc, dzc) = (vx - cam.x, held - cam.y, vz - cam.z);
            let dist = (dxc * dxc + dyc * dyc + dzc * dzc).sqrt();
            let m = ((dist - lo) / lo.max(1.0)).clamp(0.0, 1.0);
            *hc = if m > 0.0 { h + m * (level_above(c, &d, vx, vz, cell) - h) } else { h };
        }
        // rise per cell across and along, on the morphed triangle
        let (sx, sz) = if lower {
            (hv[1] - hv[0], hv[2] - hv[1])
        } else {
            (hv[1] - hv[2], hv[2] - hv[0])
        };
        let h = (hv[0] + sx * tx + sz * tz) as f64;
        row[0] = h;
        if h + r <= w.y as f64 {
            continue;
        }
        lean(-sx / cell, 1.0, -sz / cell, row);
        row[4] = g.grip(w.x, w.z) as f64;
    }
    out
}

/// The surface of the level above at one of our corners: its cells are two of
/// ours, on a grid that lines up with ours, split on the same diagonal.
fn level_above(c: &mut Corners, d: &Ground, vx: f32, vz: f32, cell: f32) -> f32 {
    let mut y = |x: f32, z: f32| {
        let h = c.at(d, x, z);
        d.to_world(h, x, z)
    };
    let big = cell * 2.0;
    let x0 = (vx / big).floor() * big;
    let z0 = (vz / big).floor() * big;
    let tx = (vx - x0) / big;
    let tz = (vz - z0) / big;
    if tx < 1e-4 && tz < 1e-4 {
        return y(vx, vz);
    }
    let h00 = y(x0, z0);
    let h10 = y(x0 + big, z0);
    let h11 = y(x0 + big, z0 + big);
    let h01 = y(x0, z0 + big);
    if tz <= tx {
        h00 + (h10 - h00) * tx + (h11 - h10) * tz
    } else {
        h00 + (h11 - h01) * tx + (h01 - h00) * tz
    }
}
