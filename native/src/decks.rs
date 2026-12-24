//! The road bridges' decks: what a line meets of one, and the floor of one.
//!
//! `RoadNet` lays them out, a length of deck from each station to the next
//! (`RoadNet.Span`), and says here when it has and when any has come down.
//! These two questions are asked for every round, every line of sight, every
//! man and every wheel, nearly all of them nowhere near a bridge.
//!
//! In the script's own widths: vectors are singles, a number on its own is a
//! double.

use crate::index::{key, Map};
use crate::world::is_globe;
use crate::sphere;
use godot::prelude::{Vector2, Vector3};
use std::sync::RwLock;

/// As `RoadNet` has them.
const HALF: f64 = 8.5;
const LAP: f64 = 2.5;
const STEP: f64 = 0.6;
const GIRDER: f64 = 1.9;
const LAP_N: usize = 9;
const CELL: f32 = 64.0;
const BESIDE: f64 = 3.0;
/// The numbers `RoadNet._tell_decks` gives for each.
pub const ROW: usize = 28 + LAP_N * 2;

struct Span {
    /// which bridge, and which length of it
    which: (i32, i32),
    /// there is an end panel before it, and after it
    head: bool,
    tail: bool,
    a: Vector2,
    dir: Vector2,
    left: Vector2,
    run: f64,
    back: f64,
    on: f64,
    ya: f64,
    yb: f64,
    /// as something solid: its middle, the way it lies and half its size
    mid: Vector3,
    axes: [Vector3; 3],
    lo: Vector3,
    size: Vector3,
    laps: [f64; LAP_N * 2],
    down: bool,
}

struct Decks {
    spans: Vec<Span>,
    squares: Map<i64, Vec<u32>>,
}

static DECKS: RwLock<Option<Decks>> = RwLock::new(None);

fn square(v: f32) -> i32 {
    (v / CELL).floor() as i32
}

/// Every length there is, `ROW` numbers each, and which of them are down.
pub fn lay(rows: &[f64], down: &[i32]) {
    let one = |r: &[f64]| {
        let v3 = |k: usize| Vector3::new(r[k] as f32, r[k + 1] as f32, r[k + 2] as f32);
        let dir = Vector2::new(r[6] as f32, r[7] as f32);
        let mut laps = [0.0; LAP_N * 2];
        laps.copy_from_slice(&r[28..ROW]);
        Span {
            which: (r[0] as i32, r[1] as i32),
            head: r[2] > 0.5,
            tail: r[3] > 0.5,
            a: Vector2::new(r[4] as f32, r[5] as f32),
            dir,
            left: Vector2::new(-dir.y, dir.x),
            run: r[8],
            back: r[9],
            on: r[10],
            ya: r[11],
            yb: r[12],
            mid: v3(13),
            axes: [v3(16), v3(19), v3(22)],
            size: v3(25),
            lo: v3(25) * -0.5,
            laps,
            down: false,
        }
    };
    let spans: Vec<Span> = rows.chunks_exact(ROW).map(one).collect();
    let mut squares: Map<i64, Vec<u32>> = Map::default();
    for (n, sp) in spans.iter().enumerate() {
        let p0 = sp.a - sp.dir * sp.back as f32;
        let p1 = sp.a + sp.dir * (sp.run + sp.on) as f32;
        let m = Vector2::ONE * (HALF + BESIDE) as f32;
        let (lo, hi) = (p0.coord_min(p1) - m, p0.coord_max(p1) + m);
        for j in square(lo.y)..=square(hi.y) {
            for i in square(lo.x)..=square(hi.x) {
                squares.entry(key(i, j)).or_default().push(n as u32);
            }
        }
    }
    let mut decks = Decks { spans, squares };
    decks.fell(down);
    if let Ok(mut held) = DECKS.write() {
        *held = Some(decks);
    }
}

/// The lengths that have come down, all of them: bridge and length by turns.
pub fn cut(down: &[i32]) {
    if let Ok(mut held) = DECKS.write() {
        if let Some(d) = held.as_mut() {
            d.fell(down);
        }
    }
}

impl Decks {
    fn fell(&mut self, down: &[i32]) {
        for sp in &mut self.spans {
            sp.down = down.chunks_exact(2).any(|d| (d[0], d[1]) == sp.which);
        }
    }
}

impl Span {
    /// How far along a line from `from` to `to` it is met, or 1.
    fn met(&self, from: Vector3, to: Vector3) -> f64 {
        let own = |p: Vector3| {
            let q = p - self.mid;
            Vector3::new(self.axes[0].dot(q), self.axes[1].dot(q), self.axes[2].dot(q))
        };
        let (a, b) = (own(from), own(to));
        let Some(t) = into_box(self.lo, self.size, a, b) else { return 1.0 };
        let at = a + (b - a) * t;
        a.distance_to(at) as f64 / (a.distance_to(b) as f64).max(1e-6)
    }

    fn lap(&self, at: usize, across: f64) -> f64 {
        let f = (across * (LAP_N - 1) as f64).clamp(0.0, (LAP_N - 1) as f64);
        let k = (f as usize).min(LAP_N - 2);
        lerp(self.laps[at + k], self.laps[at + k + 1], f - k as f64)
    }
}

fn lerp(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

/// Where the line from `a` to `b` goes into a box, as `AABB.intersects_segment`
/// has it: at once, for one that starts inside.
fn into_box(lo: Vector3, size: Vector3, a: Vector3, b: Vector3) -> Option<f32> {
    let (mut min, mut max) = (0.0f32, 1.0f32);
    for (f, t, begin, size) in [(a.x, b.x, lo.x, size.x), (a.y, b.y, lo.y, size.y), (a.z, b.z, lo.z, size.z)] {
        let end = begin + size;
        let (near, far) = if f < t { (begin, end) } else { (end, begin) };
        if f < t {
            if f > end || t < begin {
                return None;
            }
        } else if t > end || f < begin {
            return None;
        }
        let long = t - f;
        let before = if f < t { f < begin } else { f > end };
        let past = if f < t { t > end } else { t < begin };
        min = min.max(if before { (near - f) / long } else { 0.0 });
        max = max.min(if past { (far - f) / long } else { 1.0 });
        if max < min {
            return None;
        }
    }
    Some(min)
}

/// How far along the line from `from` to `to` a standing deck is, or 1.
///
/// By the squares it goes over, or, where it goes over more of them than there
/// are lengths of deck -- a sight line across a valley -- by the lengths.
pub fn line(from: Vector3, to: Vector3) -> f64 {
    if !from.is_finite() || !to.is_finite() {
        return 1.0;
    }
    let held = DECKS.read();
    let Some(d) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return 1.0 };
    let (i0, i1) = (square(from.x.min(to.x)), square(from.x.max(to.x)));
    let (j0, j1) = (square(from.z.min(to.z)), square(from.z.max(to.z)));
    let mut best = 1.0f64;
    let mut meet = |sp: &Span| {
        if !sp.down {
            best = best.min(sp.met(from, to));
        }
    };
    if (i1 as i64 - i0 as i64 + 1).saturating_mul(j1 as i64 - j0 as i64 + 1) > d.spans.len() as i64 {
        d.spans.iter().for_each(&mut meet);
    } else {
        for j in j0..=j1 {
            for i in i0..=i1 {
                for n in d.squares.get(&key(i, j)).into_iter().flatten() {
                    meet(&d.spans[*n as usize]);
                }
            }
        }
    }
    best
}

/// `Sim.planet_drop`.
fn drop(x: f64, z: f64) -> f64 {
    let r = sphere::chart().radius as f64;
    if is_globe() {
        r * (1.0 - ((x * x + z * z).sqrt() / r).cos())
    } else {
        (x * x + z * z) / (2.0 * r)
    }
}

/// Is there any deck over the rectangle `lo` to `hi`, or near it?
pub fn near(lo: Vector2, hi: Vector2) -> bool {
    let held = DECKS.read();
    let Some(d) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return false };
    (square(lo.y)..=square(hi.y)).any(|j| (square(lo.x)..=square(hi.x)).any(|i| d.squares.contains_key(&key(i, j))))
}

/// Is something `r` across standing at `p` inside a deck or the girder under it,
/// from `lo` over its feet up to `hi`?
pub fn overlaps(p: Vector3, r: f64, lo: f64, hi: f64) -> bool {
    let held = DECKS.read();
    let Some(d) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return false };
    let q = Vector2::new(p.x, p.z);
    let y = p.y as f64;
    let m = r as f32;
    (square(q.y - m)..=square(q.y + m)).any(|j| {
        (square(q.x - m)..=square(q.x + m)).any(|i| {
            d.squares.get(&key(i, j)).into_iter().flatten().map(|n| &d.spans[*n as usize]).any(|sp| {
                // the nearest place to it on the middle line of this length
                let u = ((q - sp.a).dot(sp.dir) as f64).clamp(-sp.back, sp.run + sp.on);
                if sp.down || q.distance_to(sp.a + sp.dir * u as f32) as f64 > HALF + r {
                    return false;
                }
                let top = lerp(sp.ya, sp.yb, (u / sp.run).clamp(0.0, 1.0)) - drop(p.x as f64, p.z as f64);
                y + hi > top - GIRDER && y + lo < top
            })
        })
    })
}

/// The top of a deck at (x, z), for something at height `y`: -1e9 when there is
/// none there, or it is more than a step above.
pub fn floor(x: f64, z: f64, y: f64) -> f64 {
    let mut best = -1e9;
    let held = DECKS.read();
    let Some(d) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return best };
    let q = Vector2::new(x as f32, z as f32);
    let at = key((x / CELL as f64).floor() as i32, (z / CELL as f64).floor() as i32);
    for n in d.squares.get(&at).into_iter().flatten() {
        let sp = &d.spans[*n as usize];
        // how far on it is from the first station, and how far out to the left
        let u = (q - sp.a).dot(sp.dir) as f64;
        if u < -sp.back || u > sp.run + sp.on {
            continue;
        }
        let out = (q - sp.a).dot(sp.left) as f64;
        if out.abs() > HALF || sp.down {
            continue;
        }
        // along the station-to-station profile, as the deck is drawn
        let mut top = lerp(sp.ya, sp.yb, (u / sp.run).clamp(0.0, 1.0)) - drop(x, z);
        // ...and on an end panel, falling to the road at its outer edge, corner
        // by corner across it: 0 on the deck's left edge, 1 on its right
        let across = (0.5 - out / (HALF * 2.0)).clamp(0.0, 1.0);
        if sp.head && u < 0.0 {
            top -= sp.lap(0, across) * u / LAP;
        } else if sp.tail && u > sp.run {
            top += sp.lap(LAP_N, across) * (u - sp.run) / LAP;
        }
        if top <= y + STEP && top > best {
            best = top;
        }
    }
    best
}
