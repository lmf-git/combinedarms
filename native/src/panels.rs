//! Sheet metal: a car's body crushed, burnt out, dented or bent.
//!
//! What a car looks like after something has happened to it is worked out a
//! corner at a time over the whole of its body (`CarWreck`, `CarDamage`), and in
//! script that was the frame a blast in a car park went off in: a tenth of a
//! second and more for each car it reached. The sums are the script's own, in
//! the same order and the same width -- the world's numbers are singles and what
//! is done to them is done in doubles -- so a wreck is the wreck it was.

use godot::prelude::{Basis, Color, Vector2, Vector3};

/// How a car is wrecked, as `CarWreck.make` settles it.
pub struct Wreck {
    /// Which car it is, so that no two are crumpled alike.
    pub seed: f64,
    /// The bottom of it, how tall it is, and the bottom of its windows.
    pub y0: f64,
    pub h: f64,
    pub belt: f64,
    /// What is left of the height over the windows and under them, and how much
    /// further in the middle of the roof goes.
    pub roof: f64,
    pub low: f64,
    pub sag: f64,
    /// The way the roof folds, the middle of the car and half its size.
    pub shove: Vector2,
    pub mid: Vector3,
    pub half: Vector2,
    /// How far down it sits, how much further at one corner, and which.
    pub drop: f64,
    pub lean: f64,
    pub corner: Vector2,
    /// How deep the dents are.
    pub dent: f64,
    /// Its paint gone to soot and rust.
    pub burnt: bool,
    /// The colours of what does not crumple, the tyres and the hubs; and those it
    /// burns to: soot, rust, ash, and a rim with the rubber gone.
    pub rubber: [Color; 2],
    pub soot: Color,
    pub rust: Color,
    pub ash: Color,
    pub rim: Color,
}

fn near(a: Color, b: Color) -> bool {
    (a.r as f64 - b.r as f64).abs() + (a.g as f64 - b.g as f64).abs() + (a.b as f64 - b.b as f64).abs()
        < 0.04
}

fn hash(p: Vector3, s: f64) -> f64 {
    let q = (p.x as f64 * 12.9898 + p.y as f64 * 78.233 + p.z as f64 * 37.719 + s * 0.731).sin()
        * 43758.5453;
    q - q.floor()
}

fn mix(a: Color, b: Color, t: f64) -> Color {
    let t = t as f32;
    Color {
        r: a.r + t * (b.r - a.r),
        g: a.g + t * (b.g - a.g),
        b: a.b + t * (b.b - a.b),
        a: a.a + t * (b.a - a.a),
    }
}

/// Every corner of one surface wrecked. `colour` is as long as `at`, or empty.
pub fn wreck(w: &Wreck, at: &mut [Vector3], colour: &mut [Color]) {
    let coloured = colour.len() == at.len();
    for (i, p) in at.iter_mut().enumerate() {
        let mut v = *p;
        let n1 = hash(v, w.seed);
        let n2 = hash(v * 1.7 + Vector3::new(3.1, 0.0, 7.7), w.seed);
        let tyre = coloured && (near(colour[i], w.rubber[0]) || near(colour[i], w.rubber[1]));
        // the top folded down onto the waist, most in the middle of the roof
        if v.y as f64 > w.belt {
            let over = v.y as f64 - w.belt;
            let mid_z = 1.0 - (v.z as f64 - w.mid.z as f64).abs() / w.half.y as f64;
            let k = w.roof - 0.12 * mid_z * w.sag;
            let t = over / (w.y0 + w.h - w.belt).max(0.01);
            v.x = (v.x as f64 + w.shove.x as f64 * t) as f32;
            v.z = (v.z as f64 + w.shove.y as f64 * t) as f32;
            v.y = (w.belt + over * k.clamp(0.08, 1.0)) as f32;
        } else {
            v.y = (w.y0 + (v.y as f64 - w.y0) * w.low) as f32;
        }
        // dents: the same at the same place, so the panels stay joined
        if !tyre {
            // the roof crumpled more than the doors
            let dent = if v.y as f64 > w.belt { w.dent * 1.6 } else { w.dent };
            v.x = (v.x as f64 + (n1 - 0.5) * dent) as f32;
            v.y = (v.y as f64 + (n2 - 0.5) * dent * 0.8) as f32;
        }
        // sat down, and lower at one corner
        let cx = ((v.x as f64 - w.mid.x as f64) / w.half.x as f64 * w.corner.x as f64).clamp(-1.0, 1.0);
        let cz = ((v.z as f64 - w.mid.z as f64) / w.half.y as f64 * w.corner.y as f64).clamp(-1.0, 1.0);
        v.y = (v.y as f64 - (w.drop + w.lean * (cx + cz).max(0.0) * 0.5)) as f32;
        *p = v;
        if coloured && w.burnt {
            colour[i] = if tyre {
                w.rim
            } else if n1 < 0.45 {
                w.soot
            } else if n1 < 0.8 {
                mix(w.rust, w.soot, n2 * 0.6)
            } else {
                mix(w.ash, colour[i], 0.12)
            };
        }
    }
}

/// Godot winds a front face clockwise: its normal is (c - a) x (b - a).
fn face(a: Vector3, b: Vector3, c: Vector3) -> Vector3 {
    (c - a).cross(b - a)
}

fn unit(v: Vector3) -> Vector3 {
    let l = v.length();
    if l > 0.0 { v / l } else { Vector3::ZERO }
}

/// Flat normals, a face at a time, for triangles indexed or not, facing the way
/// `was` did: a face bent is still the same side out.
pub fn normals(at: &[Vector3], index: &[i32], was: &[Vector3]) -> Vec<Vector3> {
    let known = was.len() == at.len();
    let mut out = vec![Vector3::ZERO; at.len()];
    if index.len() >= 3 {
        for t in index.chunks_exact(3) {
            let (a, b, c) = (t[0] as usize, t[1] as usize, t[2] as usize);
            if a >= at.len() || b >= at.len() || c >= at.len() {
                continue;
            }
            let mut n = face(at[a], at[b], at[c]);
            if known && n.dot(was[a] + was[b] + was[c]) < 0.0 {
                n = -n;
            }
            for k in [a, b, c] {
                out[k] += n;
            }
        }
        for n in &mut out {
            *n = if n.length_squared() as f64 > 1e-12 { unit(*n) } else { Vector3::UP };
        }
        return out;
    }
    for t in 0..at.len() / 3 {
        let k = t * 3;
        let mut n = unit(face(at[k], at[k + 1], at[k + 2]));
        if n == Vector3::ZERO {
            n = if known { was[k] } else { Vector3::UP };
        } else if known && n.dot(was[k] + was[k + 1] + was[k + 2]) < 0.0 {
            n = -n;
        }
        out[k..k + 3].fill(n);
    }
    out
}

/// A knock at `p` along `d` (both in the body's frame), driven `depth` in at the
/// middle and nothing at `reach`, no corner further than `most` from where it was
/// built (`rest`, as long as `at` or empty). Whether it moved any of it.
pub fn dent(at: &mut [Vector3], rest: &[Vector3], p: Vector3, d: Vector3, reach: f64, depth: f64,
        most: f64) -> bool {
    let mut moved = false;
    for (i, v) in at.iter_mut().enumerate() {
        let q = *v;
        let far = q.distance_to(p) as f64;
        if far >= reach {
            continue;
        }
        let f = 1.0 - far / reach;
        let f = f * f;
        // crumpled, not pressed: a little of it each way
        let crinkle = 0.75 + 0.5 * (q.x as f64 * 37.0 + q.y as f64 * 53.0 + q.z as f64 * 29.0).sin().abs();
        let mut to = q + d * (depth as f32) * (f as f32) * (crinkle as f32);
        if let Some(r) = rest.get(i) {
            let off = to - *r;
            if off.length() as f64 > most {
                to = *r + unit(off) * (most as f32);
            }
        }
        *v = to;
        moved = true;
    }
    moved
}

/// What a harder knock does to the frame of it.
pub enum Bend {
    /// One end kinked about its crumple line, `z`, by `turn`: `end` is -1 for the
    /// front and 1 for the back.
    Kink { z: f64, end: f64, turn: Basis },
    /// The whole car bowed in by `by` about `z`, over `span` either way.
    Bow { z: f64, span: f64, by: f64 },
}

impl Bend {
    pub fn of(&self, q: Vector3) -> Vector3 {
        match self {
            Bend::Kink { z, end, turn } => {
                let w = ((q.z as f64 - z) * end / 0.35).clamp(0.0, 1.0);
                if w <= 0.0 {
                    return q;
                }
                let h = Vector3::new(0.0, 0.5, *z as f32);
                let to = h + *turn * (q - h);
                q + (to - q) * w as f32
            }
            Bend::Bow { z, span, by } => {
                let t = (q.z as f64 - z) / span;
                q + Vector3::new(*by as f32, 0.0, 0.0) * (1.0 - t * t).max(0.0) as f32
            }
        }
    }
}
