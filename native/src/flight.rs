//! A tick of a round's flight, when there is nothing in its way.
//!
//! Sixteen a side in a street have seventy rounds in the air, each flown a
//! hundred and twenty times a second, and for each the script asked in turn
//! after window panes, street lamps, walls, bridges, the ground, men,
//! machines, the dead, the hulls of transports, grenades and petrol: a dozen
//! questions, to be told by nearly every one of them that there was nothing
//! there. Here they are one question, with one of two answers: nothing at all,
//! and here is how fast it is going now; or something, perhaps -- and then the
//! script goes the long way round, as it always has, and what becomes of the
//! round is decided there and nowhere else.
//!
//! So everything here may say "perhaps" too often and never too seldom.

use crate::index::Map;
use crate::{decks, dips, solid, sphere};
use godot::prelude::{Vector3, Vector4};
use std::sync::RwLock;

/// The side of the cubes of air that glass and lamps are filed by, metres:
/// about what a rifle round flies in a tick.
const CUBE: f32 = 8.0;
/// A leg through more cubes than this is not looked at here.
const FAR: i64 = 64;
/// Reckoned a little bigger than it is, for the last place of a sum done here
/// and done again over there, metres.
const NEAR: f32 = 0.02;

/// As `Ballistics` has them.
const G0: f64 = 9.81;
const RHO_SCALE: f64 = 8500.0;
const PLAIN: f64 = 30.0;

/// Things filed by the cubes of air they reach into, each under its number.
struct Filed<T> {
    cubes: Map<i64, Vec<(i64, T)>>,
    boxes: Map<i64, (Vector3, Vector3)>,
}

impl<T> Default for Filed<T> {
    fn default() -> Self {
        Filed { cubes: Map::default(), boxes: Map::default() }
    }
}

type Cube = (i32, i32, i32);

fn cube_of(p: Vector3) -> Cube {
    let of = |v: f32| (v / CUBE).floor() as i32;
    (of(p.x), of(p.y), of(p.z))
}

/// Twenty-three bits each way across the country, and eighteen up it.
fn cube_key(x: i32, y: i32, z: i32) -> i64 {
    ((x as i64 & 0x7f_ffff) << 41) | ((z as i64 & 0x7f_ffff) << 18) | (y as i64 & 0x3_ffff)
}

fn how_many(a: Cube, b: Cube) -> i64 {
    let n = |a: i32, b: i32| b as i64 - a as i64 + 1;
    n(a.0, b.0).saturating_mul(n(a.1, b.1)).saturating_mul(n(a.2, b.2))
}

fn cubes(a: Cube, b: Cube) -> impl Iterator<Item = i64> {
    (a.0..=b.0).flat_map(move |x| (a.1..=b.1).flat_map(move |y| (a.2..=b.2).map(move |z| cube_key(x, y, z))))
}

impl<T: Copy> Filed<T> {
    fn put(&mut self, id: i64, lo: Vector3, hi: Vector3, what: T) {
        self.take(id);
        let (a, b) = (cube_of(lo), cube_of(hi));
        if !lo.is_finite() || !hi.is_finite() || how_many(a, b) > 4096 {
            return;
        }
        for k in cubes(a, b) {
            self.cubes.entry(k).or_default().push((id, what));
        }
        self.boxes.insert(id, (lo, hi));
    }

    fn take(&mut self, id: i64) {
        let Some((lo, hi)) = self.boxes.remove(&id) else { return };
        for k in cubes(cube_of(lo), cube_of(hi)) {
            if let Some(v) = self.cubes.get_mut(&k) {
                v.retain(|(n, _)| *n != id);
                if v.is_empty() {
                    self.cubes.remove(&k);
                }
            }
        }
    }

    fn get(&self, id: i64) -> Option<T> {
        let (x, y, z) = cube_of(self.boxes.get(&id)?.0);
        self.cubes.get(&cube_key(x, y, z))?.iter().find(|(n, _)| *n == id).map(|(_, t)| *t)
    }

    fn any(&self, a: Cube, b: Cube, met: impl Fn(&T) -> bool) -> bool {
        !self.cubes.is_empty()
            && cubes(a, b).any(|k| self.cubes.get(&k).is_some_and(|v| v.iter().any(|(_, t)| met(t))))
    }
}

#[derive(Clone, Copy)]
struct Pane {
    mid: Vector3,
    face: Vector3,
    along: Vector3,
    up: Vector3,
    half_w: f32,
    half_h: f32,
    /// a window: what of a wall was round it when it was put in (`set_in`)
    held: u32,
}

/// How far outside a pane's edge the wall it is set in is looked for, metres.
const REBATE: f32 = 0.05;
/// And in how many places along each of its sides. A broken wall's pieces are
/// half a metre across at the least: none falls between two of them.
const LOOKS: u32 = 5;

impl Pane {
    /// Where there is something standing round it: a bit for each place looked at.
    fn set_in(&self) -> u32 {
        let (w, h) = (self.along * self.half_w, self.up * self.half_h);
        let (dw, dh) = (self.along * REBATE, self.up * REBATE);
        let mut held = 0;
        for (side, (edge, run)) in [(w + dw, h), (-w - dw, h), (h + dh, w), (-h - dh, w)].into_iter().enumerate() {
            for k in 0..LOOKS {
                let t = (k as f32 * 2.0 / (LOOKS - 1) as f32 - 1.0) * 0.95;
                if solid::stands(self.mid + edge + run * t, 0.0, 0.0, 0.0, false) >= 0 {
                    held |= 1 << (side as u32 * LOOKS + k);
                }
            }
        }
        held
    }

    fn crossed(&self, a: Vector3, b: Vector3) -> bool {
        let (d0, d1) = ((a - self.mid).dot(self.face), (b - self.mid).dot(self.face));
        if d0.min(d1) > NEAR || d0.max(d1) < -NEAR {
            return false;
        }
        let t = if (d0 - d1).abs() > 1e-6 { (d0 / (d0 - d1)).clamp(0.0, 1.0) } else { 0.0 };
        let q = a + (b - a) * t - self.mid;
        // (near enough edge on, where it crosses is anywhere along it)
        let loose = NEAR + if (d0 - d1).abs() < 0.1 { a.distance_to(b) } else { 0.0 };
        q.dot(self.along).abs() <= self.half_w + loose && q.dot(self.up).abs() <= self.half_h + loose
    }
}

/// What a round is not flown past here within `reach` of `at`: but its own
/// `side`'s are.
struct Ball {
    at: Vector3,
    reach: f32,
    side: i64,
}

/// On no side: in the way of everybody's.
const NOBODYS: i64 = i64::MIN;

/// Petrol on the ground, lit by a round that goes into it: how far over it and
/// under it a round is still in it is `TankerLoad.fuel_shot`'s.
struct Pool {
    at: Vector3,
    r: f32,
}

impl Pool {
    fn crossed(&self, a: Vector3, b: Vector3) -> bool {
        if a.y.min(b.y) > self.at.y + 0.25 + NEAR || a.y.max(b.y) < self.at.y - 0.5 - NEAR {
            return false;
        }
        let d = Vector3::new(b.x - a.x, 0.0, b.z - a.z);
        let to = Vector3::new(self.at.x - a.x, 0.0, self.at.z - a.z);
        let t = (to.dot(d) / d.length_squared().max(1e-12)).clamp(0.0, 1.0);
        (to - d * t).length() <= self.r
    }
}

/// What `Air::met` finds in the way of a round, or that there is nothing.
#[derive(Clone, Copy, PartialEq)]
#[repr(i8)]
pub enum Met {
    Nothing = 1,
    Something = 0,
    Wall = -1,
    Deck = -2,
    Pane = -3,
    Lamp = -4,
    Ground = -5,
    Petrol = -6,
    TooFar = -7,
}

#[derive(Default)]
struct Air {
    panes: Filed<Pane>,
    lanterns: Filed<Vector3>,
    lamps: Filed<Vector3>,
    /// how near a round has to go by each of those to put it out
    lit: f32,
    about: Vec<Ball>,
    pools: Vec<Pool>,
    spin: Vector3,
}

static AIR: RwLock<Option<Air>> = RwLock::new(None);

fn change(f: impl FnOnce(&mut Air)) {
    if let Ok(mut held) = AIR.write() {
        f(held.get_or_insert_with(Air::default));
    }
}

/// A pane of glass standing, by its number in `Glass`: a `window`, in the wall
/// that is round it now.
#[allow(clippy::too_many_arguments)]
pub fn pane(id: i64, mid: Vector3, face: Vector3, along: Vector3, up: Vector3, half_w: f64, half_h: f64,
        window: bool) {
    let mut p = Pane { mid, face, along, up, half_w: half_w as f32, half_h: half_h as f32, held: 0 };
    if window {
        p.held = p.set_in();
    }
    let r = along.abs() * p.half_w + up.abs() * p.half_h + Vector3::ONE * (0.05 + NEAR);
    change(|a| a.panes.put(id, mid - r, mid + r, p));
}

pub fn pane_gone(id: i64) {
    change(|a| a.panes.take(id));
}

/// Those of `ids` that have lost any of the wall they were set in.
pub fn panes_loose(ids: &[i32]) -> Vec<i32> {
    let held = AIR.read();
    let Some(air) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return Vec::new() };
    let loose = |p: Pane| p.held & !p.set_in() != 0;
    ids.iter().copied().filter(|&id| air.panes.get(id as i64).is_some_and(loose)).collect()
}

fn hang(f: &mut Filed<Vector3>, id: i64, at: Vector3, lit: f32) {
    let r = Vector3::ONE * lit;
    f.put(id, at - r, at + r, at);
}

/// Every street lamp's lantern, where they are now; and how near a round has to
/// pass one of them, or a lamp in a building, to put it out.
pub fn lanterns(at: &[Vector3], near: f64) {
    change(|a| {
        a.lit = near as f32 + NEAR;
        a.lanterns = Filed::default();
        for (i, p) in at.iter().enumerate() {
            hang(&mut a.lanterns, i as i64, *p, a.lit);
        }
    });
}

/// Lamps hung in a building: `afresh`, all there are, and otherwise so many
/// more.
pub fn lamps(at: &[Vector3], near: f64, afresh: bool) {
    change(|a| {
        a.lit = a.lit.max(near as f32 + NEAR);
        if afresh {
            a.lamps = Filed::default();
        }
        let first = a.lamps.boxes.len() as i64;
        for (i, p) in at.iter().enumerate() {
            hang(&mut a.lamps, first + i as i64, *p, a.lit);
        }
    });
}

/// What is about this tick that moves, or comes and goes: men and machines, to
/// everybody but their own side; the rest, a place and a reach each, to all;
/// and pools of petrol, the same.
pub fn about(spin: Vector3, sided: [(&[Vector3], &[i32], &[f32]); 2], rest: &[Vector4], pools: &[Vector4]) {
    change(|a| {
        a.spin = spin;
        a.about.clear();
        for (at, sides, reach) in sided {
            // one reach for all of them, or each its own
            let far = |i: usize| reach.get(i).or(reach.last()).copied().unwrap_or(0.0) + NEAR;
            a.about.extend(at.iter().enumerate().map(|(i, p)| Ball {
                at: *p,
                reach: far(i),
                side: sides.get(i).map_or(NOBODYS, |s| *s as i64),
            }));
        }
        a.about.extend(rest.iter().map(|q| Ball {
            at: Vector3::new(q.x, q.y, q.z),
            reach: q.w + NEAR,
            side: NOBODYS,
        }));
        a.pools.clear();
        a.pools.extend(pools.iter().map(|q| Pool { at: Vector3::new(q.x, q.y, q.z), r: q.w + NEAR }));
    });
}

/// `Ballistics.step`, on the ground's side of space.
fn step(p: Vector3, v: Vector3, drag: f64, dt: f64, flown: f64, spin: Vector3) -> Vector3 {
    if flown < PLAIN {
        return v + Vector3::DOWN * G0 as f32 * dt as f32;
    }
    let radius = sphere::chart().radius as f64;
    let r = p - Vector3::new(0.0, -radius as f32, 0.0);
    let rl = (r.length() as f64).max(1.0);
    let q = radius / rl;
    let mut a = r * (-G0 * q * q / rl) as f32;
    a -= spin.cross(v) * 2.0;
    if drag > 0.0 {
        let h = (rl - radius).clamp(-500.0, 80000.0);
        a -= v * (v.length() as f64 * drag * (-h / RHO_SCALE).exp()) as f32;
    }
    v + a * dt as f32
}

/// How far on from where it is let go a bomb comes down, dropped at `height` over
/// ground at `base` by something doing `speed`: flown tick by tick, as it will fly.
pub fn carry(base: f64, height: f64, speed: f64, drag: f64, spin: Vector3) -> f64 {
    let dt = 1.0 / 120.0;
    let mut p = Vector3::new(0.0, (base + height) as f32, 0.0);
    let mut v = Vector3::new(0.0, 0.0, -speed as f32);
    let (mut flown, mut t) = (0.0, 0.0);
    while p.y as f64 > base && t < 60.0 {
        v = step(p, v, drag, dt, flown, spin);
        p += v / 120.0;
        flown += v.length() as f64 / 120.0;
        t += dt;
    }
    -p.z as f64
}

impl Air {
    /// What there may be between `from` and `to` that could matter to a round of
    /// `side`'s: the first thing thought of, or nothing whatever.
    fn met(&self, from: Vector3, to: Vector3, side: i64, ground: u32) -> Met {
        let mid = (from + to) * 0.5;
        let half = from.distance_to(to) * 0.5;
        let by = |b: &Ball| {
            let r = b.reach + half;
            b.at.distance_squared_to(mid) <= r * r && (b.side != side || b.side == NOBODYS)
        };
        if self.about.iter().any(by) {
            return Met::Something;
        }
        if self.pools.iter().any(|p| p.crossed(from, to)) {
            return Met::Petrol;
        }
        if solid::segment(from, to) < 1.0 {
            return Met::Wall;
        }
        if decks::line(from, to) < 1.0 {
            return Met::Deck;
        }
        let (a, b) = (cube_of(from.coord_min(to)), cube_of(from.coord_max(to)));
        if how_many(a, b) > FAR {
            return Met::TooFar;
        }
        let by_lamp = |at: &Vector3| {
            let d = to - from;
            let t = ((*at - from).dot(d) / d.length_squared().max(1e-12)).clamp(0.0, 1.0);
            (from + d * t).distance_squared_to(*at) <= self.lit * self.lit
        };
        if self.panes.any(a, b, |p| p.crossed(from, to)) {
            return Met::Pane;
        }
        if self.lanterns.any(a, b, by_lamp) || self.lamps.any(a, b, by_lamp) {
            return Met::Lamp;
        }
        if dips::line(from, to, ground) <= 1.0 {
            return Met::Ground;
        }
        Met::Nothing
    }
}

/// The velocity of a round of `side`'s after a tick, and 1 if there is nothing
/// at all in the way of it that tick, or less if there may be: a `Met`.
pub fn fly(from: Vector3, vel: Vector3, drag: f64, dt: f64, flown: f64, side: i64, ground: u32) -> Vector4 {
    let held = AIR.read();
    let Some(air) = held.as_ref().ok().and_then(|h| h.as_ref()) else { return Vector4::ZERO };
    let v = step(from, vel, drag, dt, flown, air.spin);
    let to = from + v * dt as f32;
    let met = if from.is_finite() && to.is_finite() { air.met(from, to, side, ground) } else { Met::Something };
    Vector4::new(v.x, v.y, v.z, met as i8 as f32)
}
