//! The ground as it is now: the holes blown in it (`Craters`, which keeps
//! them), and where a line first goes into it.
//!
//! Every height the game asks for has the craters taken off it, and a round
//! flying at the height of a man's chest wants eight of them a step, to be sure
//! no hump in the road was in its way: each was three calls and a look through
//! the craters in script, and with sixteen a side firing down a street that was
//! seven hundred a frame.

use crate::index::{key, Map};
use crate::sphere;
use crate::world::{edition, Edition};
use godot::prelude::Vector3;
use std::cell::RefCell;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::RwLock;

/// As `Craters` has them: the squares they are filed by, how far past the bowl
/// one is filed, and the deepest the ground goes however many land in a place.
const HASH: f64 = 16.0;
const LIP: f64 = 0.35;
const DEEPEST: f64 = 90.0;

#[derive(Default)]
struct Holes {
    /// x, z, how far across the bowl is and how deep
    each: Vec<[f64; 4]>,
    squares: Map<i64, Vec<u32>>,
}

static HOLES: RwLock<Option<Holes>> = RwLock::new(None);
static ANY: AtomicBool = AtomicBool::new(false);

fn square(v: f64) -> i32 {
    (v / HASH).floor() as i32
}

/// The squares one is filed under.
fn squares_of(c: &[f64; 4]) -> impl Iterator<Item = i64> {
    let reach = c[2] * (1.0 + LIP);
    let (i0, i1) = (square(c[0] - reach), square(c[0] + reach));
    let (j0, j1) = (square(c[1] - reach), square(c[1] + reach));
    (j0..=j1).flat_map(move |j| (i0..=i1).map(move |i| key(i, j)))
}

pub fn clear() {
    ANY.store(false, Ordering::Relaxed);
    if let Ok(mut h) = HOLES.write() {
        *h = None;
    }
}

/// Crater `i` as it is now: dug, or made bigger.
pub fn set(i: usize, c: [f64; 4]) {
    let Ok(mut held) = HOLES.write() else { return };
    let h = held.get_or_insert_with(Holes::default);
    if let Some(was) = h.each.get(i).copied() {
        for k in squares_of(&was) {
            if let Some(sq) = h.squares.get_mut(&k) {
                sq.retain(|n| *n != i as u32);
            }
        }
        h.each[i] = c;
    } else if i == h.each.len() {
        h.each.push(c);
    } else {
        return;
    }
    for k in squares_of(&c) {
        h.squares.entry(k).or_default().push(i as u32);
    }
    ANY.store(true, Ordering::Relaxed);
}

/// What the craters do to the ground at (x, z): nought, or how far down it goes.
#[inline]
pub fn dip(x: f64, z: f64) -> f64 {
    if !ANY.load(Ordering::Relaxed) {
        return 0.0;
    }
    let Ok(held) = HOLES.read() else { return 0.0 };
    held.as_ref().map_or(0.0, |h| h.dip(x, z))
}

impl Holes {
    fn dip(&self, x: f64, z: f64) -> f64 {
        let Some(sq) = self.squares.get(&key(square(x), square(z))) else { return 0.0 };
        let mut dy = 0.0;
        for i in sq {
            let [cx, cz, r, depth] = self.each[*i as usize];
            let (dx, dz) = (x - cx, z - cz);
            let s = (dx * dx + dz * dz).sqrt() / r;
            if s < 1.0 {
                let b = 1.0 - s * s;
                dy -= depth * b * b;
            }
        }
        dy.max(-DEEPEST)
    }
}

/// The planet's ground at (x, z), dug as it is.
#[inline]
pub fn land(x: f64, z: f64, flags: u32) -> f64 {
    let c = sphere::chart();
    sphere::ground_world_y(&c, x as f32, z as f32, flags) as f64 + dip(x, z)
}

/// The side of the squares whose highest ground is kept, metres, and how far
/// apart it is looked at.
const PATCH: f64 = 8.0;
const APART: f64 = 1.0;
/// How far over the highest of those places the ground between them might go.
const SPARE: f64 = 0.4;
/// The highest ground of a square is found once it has been asked about this
/// often: a shot across open country passes over a thousand of them, once.
const WORTH_IT: u8 = 3;
/// More squares than this kept, and it starts again.
const KEPT: usize = 40_000;

/// How high the ground goes in each square a round has been down.
struct Tops {
    of: Edition,
    flags: u32,
    /// times asked, and then the height nothing in it is over
    each: Map<i64, (u8, f32)>,
}

thread_local! {
    static TOPS: RefCell<Tops> =
        RefCell::new(Tops { of: Edition::NONE, flags: 0, each: Map::default() });
}

impl Tops {
    /// Is a line all of it over the ground? No, if it is not known.
    fn under(&mut self, from: Vector3, to: Vector3, flags: u32) -> bool {
        let now = edition();
        if self.of != now || self.flags != flags || self.each.len() > KEPT {
            *self = Tops { of: now, flags, each: Map::default() };
        }
        let low = from.y.min(to.y);
        let of = |v: f32| (v as f64 / PATCH).floor() as i32;
        let (i0, i1) = (of(from.x.min(to.x)), of(from.x.max(to.x)));
        let (j0, j1) = (of(from.z.min(to.z)), of(from.z.max(to.z)));
        if (i1 as i64 - i0 as i64 + 1) * (j1 as i64 - j0 as i64 + 1) > 16 {
            return false;
        }
        let mut clear = true;
        for j in j0..=j1 {
            for i in i0..=i1 {
                let (asked, top) = self.each.entry(key(i, j)).or_insert((0, f32::INFINITY));
                if *asked < WORTH_IT {
                    *asked += 1;
                    if *asked == WORTH_IT {
                        *top = highest(i, j, flags);
                    }
                }
                clear &= low > *top;
            }
        }
        clear
    }
}

/// A height no ground in square (i, j) is over. The holes blown in it only ever
/// take it down, so they are left out.
fn highest(i: i32, j: i32, flags: u32) -> f32 {
    let c = sphere::chart();
    let n = (PATCH / APART) as i32;
    let mut top = f32::NEG_INFINITY;
    for b in 0..=n {
        for a in 0..=n {
            let (x, z) = (i as f64 * PATCH + a as f64 * APART, j as f64 * PATCH + b as f64 * APART);
            top = top.max(sphere::ground_world_y(&c, x as f32, z as f32, flags));
        }
    }
    top + SPARE as f32
}

/// How far along a line the ground is met, as a fraction of it, or 2.
///
/// Looked for every metre and a quarter, then pinned down by halving. Nearly
/// every round is well over the street it is fired down, and is known to be from
/// how high the ground goes there.
pub fn line(from: Vector3, to: Vector3, flags: u32) -> f64 {
    if TOPS.with_borrow_mut(|t| t.under(from, to, flags)) {
        return 2.0;
    }
    let over = |p: Vector3| p.y as f64 - land(p.x as f64, p.z as f64, flags);
    // well clear at both ends: no hump in a few metres reaches it
    if over(from) > 3.0 && over(to) > 3.0 {
        return 2.0;
    }
    let along = |t: f64| from + (to - from) * t as f32;
    let n = ((from.distance_to(to) as f64 / 1.25).ceil() as i64).clamp(1, 16);
    let mut lo = 0.0;
    for i in 1..=n {
        let t = i as f64 / n as f64;
        if over(along(t)) < 0.0 {
            let mut hi = t;
            for _ in 0..6 {
                let m = (lo + hi) * 0.5;
                if over(along(m)) < 0.0 {
                    hi = m;
                } else {
                    lo = m;
                }
            }
            return hi;
        }
        lo = t;
    }
    2.0
}
