//! What stands on the ground, as boxes: what a round, a line of sight, a man or
//! a wing meets of it.
//!
//! `Obstacles` keeps the boxes -- which there are, and what each is -- and says
//! here which of them have changed before it asks anything (`take`). The index
//! over them and every question asked of it are here. It was all in script, and
//! with sixteen a side in a street the line a round is flown along was two
//! fifths of everything the game's own code did: four hundred and eighty of
//! them a frame, thirty microseconds each.
//!
//! The arithmetic is the script's, in the script's own widths: a box is kept in
//! singles and worked out in doubles, and a `Vector3` is singles. What stops a
//! round has to be the same on every machine, and the same as it was.

use crate::index::{key, Map};
use godot::prelude::{Color, Vector2, Vector3};
use std::cell::{Cell as Slot, RefCell};
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::{RwLock, RwLockReadGuard};

/// x, foot, z, half across, height, half along, cos and *minus* sin of its yaw.
pub const STRIDE: usize = 8;
/// The side of a square the boxes are filed by, metres.
const CELL: f64 = 24.0;
/// And of a band of height.
const BAND: f64 = 2.0;
/// More boxes than this in a square and it is read a band at a time.
const DENSE: usize = 48;
/// More bands than this and a box is filed once, as tall.
const BAND_MAX: i32 = 40;
/// The longest line that is walked.
const MAX_SEGMENT: f64 = 6000.0;
/// How far down a floor is looked for, in bands.
const FLOOR_BANDS: i32 = 30;

const LIVE: u8 = 0;
const GONE: u8 = 1;
const SOFT: u8 = 2;
const RAIL: u8 = 3;

/// What is filed in one square: all of it, and again by height. What stands
/// through more bands than are worth filing it in is in `tall`.
#[derive(Default)]
struct Square {
    all: Vec<u32>,
    low: i32,
    bands: Vec<Vec<u32>>,
    tall: Vec<u32>,
}

impl Square {
    #[inline]
    fn band(&self, b: i32) -> &[u32] {
        let k = b - self.low;
        if k < 0 {
            return &[];
        }
        self.bands.get(k as usize).map_or(&[], |v| v.as_slice())
    }

    fn file(&mut self, b: i32, id: u32) {
        if self.bands.is_empty() {
            self.low = b;
        }
        if b < self.low {
            let more = (self.low - b) as usize;
            self.bands.splice(0..0, std::iter::repeat_with(Vec::new).take(more));
            self.low = b;
        }
        let k = (b - self.low) as usize;
        if k >= self.bands.len() {
            self.bands.resize_with(k + 1, Vec::new);
        }
        self.bands[k].push(id);
    }
}

fn strike(from: &mut Vec<u32>, id: u32) {
    if let Some(k) = from.iter().position(|&x| x == id) {
        from.remove(k);
    }
}

#[inline]
fn cell_of(v: f64) -> i32 {
    (v / CELL).floor() as i32
}

#[inline]
fn band_of(y: f64) -> i32 {
    ((y / BAND).floor() as i32).clamp(-4000, 4000)
}

/// The squares a box is filed under, i0 to i1 by j0 to j1.
#[derive(Clone, Copy)]
struct Span {
    i0: i32,
    i1: i32,
    j0: i32,
    j1: i32,
}

const NOWHERE: Span = Span { i0: 1, i1: 0, j0: 1, j1: 0 };

/// The bands it is filed under, in every one of those squares.
#[derive(Clone, Copy, PartialEq)]
enum Bands {
    None,
    Tall,
    From(i32, i32),
}

struct Solid {
    ent: Vec<f32>,
    dead: Vec<u8>,
    /// a frame round glass: nothing to a round
    open: Vec<bool>,
    /// part of a building that has been opened up, or of what is in it: a map
    /// draws the building's outline, and not this
    indoor: Vec<bool>,
    /// a shut door: whoever comes to it opens it, and a route goes through
    door: Vec<bool>,
    /// a hedge, a car's panels, a stall: a round goes through it (`Obstacles.is_light`)
    light: Vec<bool>,
    squares: Map<i64, Square>,
    span: Vec<Span>,
    bands: Vec<Bands>,
}

static FIELD: RwLock<Option<Solid>> = RwLock::new(None);
/// How many times any of it has changed.
static CHANGES: AtomicU32 = AtomicU32::new(0);

thread_local! {
    /// What the last line met, and how far along it comes out again.
    static MET: Slot<(i64, f64)> = const { Slot::new((-1, 1.0)) };
    /// Which have been given already by the `ids_in` going on: its number.
    static SEEN: RefCell<(u32, Vec<u32>)> = const { RefCell::new((0, Vec::new())) };
}

impl Solid {
    fn new() -> Solid {
        Solid {
            ent: Vec::new(),
            dead: Vec::new(),
            open: Vec::new(),
            indoor: Vec::new(),
            door: Vec::new(),
            light: Vec::new(),
            squares: Map::default(),
            span: Vec::new(),
            bands: Vec::new(),
        }
    }

    fn room_for(&mut self, n: usize) {
        if self.dead.len() < n {
            self.ent.resize(n * STRIDE, 0.0);
            self.dead.resize(n, GONE);
            self.open.resize(n, false);
            self.indoor.resize(n, false);
            self.door.resize(n, false);
            self.light.resize(n, false);
            self.span.resize(n, NOWHERE);
            self.bands.resize(n, Bands::None);
        }
    }

    /// Box `id` is this now: filed where it is, and nowhere it no longer is.
    /// One that has not left the squares and the bands it is filed under is
    /// left filed as it was.
    fn put(&mut self, id: usize, row: &[f32], dead: u8) {
        self.room_for(id + 1);
        self.ent[id * STRIDE..(id + 1) * STRIDE].copy_from_slice(row);
        self.dead[id] = dead;
        // (gone, or gone out of the world: it is filed again if it comes back)
        if dead == GONE || !row.iter().all(|v| v.is_finite()) {
            self.unfile(id);
            return;
        }
        let (x, foot, z) = (row[0] as f64, row[1] as f64, row[2] as f64);
        let (hx, h, hz) = (row[3] as f64, row[4] as f64, row[5] as f64);
        // every square its bounding circle touches
        let reach = (hx * hx + hz * hz).sqrt();
        let at = Span {
            i0: cell_of(x - reach),
            i1: cell_of(x + reach),
            j0: cell_of(z - reach),
            j1: cell_of(z + reach),
        };
        let was = self.span[id];
        if at.i0 < was.i0 || at.i1 > was.i1 || at.j0 < was.j0 || at.j1 > was.j1 {
            self.unfile(id);
            // (nothing anybody builds is fifty kilometres across)
            if reach > 5e4 {
                return;
            }
            self.span[id] = at;
            for j in at.j0..=at.j1 {
                for i in at.i0..=at.i1 {
                    self.squares.entry(key(i, j)).or_default().all.push(id as u32);
                }
            }
        }
        let (lo, hi) = (band_of(foot), band_of(foot + h));
        let (from, to) = match self.bands[id] {
            Bands::Tall => return,
            Bands::From(a, b) if lo >= a && hi <= b => return,
            // it has moved up or down by a bit: the bands it stood through too
            Bands::From(a, b) if lo <= b + 1 && hi >= a - 1 => {
                self.unband(id);
                (lo.min(a), hi.max(b))
            }
            _ => {
                self.unband(id);
                (lo, hi)
            }
        };
        let s = self.span[id];
        let tall = hi - lo > BAND_MAX;
        self.bands[id] = if tall { Bands::Tall } else { Bands::From(from, to) };
        for j in s.j0..=s.j1 {
            for i in s.i0..=s.i1 {
                let sq = self.squares.entry(key(i, j)).or_default();
                if tall {
                    sq.tall.push(id as u32);
                    continue;
                }
                for b in from..=to {
                    sq.file(b, id as u32);
                }
            }
        }
    }

    /// Out of the bands it is filed under, and still in its squares.
    fn unband(&mut self, id: usize) {
        let s = self.span[id];
        for j in s.j0..=s.j1 {
            for i in s.i0..=s.i1 {
                let Some(sq) = self.squares.get_mut(&key(i, j)) else { continue };
                match self.bands[id] {
                    Bands::None => {}
                    Bands::Tall => strike(&mut sq.tall, id as u32),
                    Bands::From(a, b) => {
                        for k in a..=b {
                            let at = k - sq.low;
                            if at >= 0 && (at as usize) < sq.bands.len() {
                                strike(&mut sq.bands[at as usize], id as u32);
                            }
                        }
                    }
                }
            }
        }
        self.bands[id] = Bands::None;
    }

    /// Out of everything it is filed under.
    fn unfile(&mut self, id: usize) {
        self.unband(id);
        let s = self.span[id];
        for j in s.j0..=s.j1 {
            for i in s.i0..=s.i1 {
                let k = key(i, j);
                if let Some(sq) = self.squares.get_mut(&k) {
                    strike(&mut sq.all, id as u32);
                    if sq.all.is_empty() {
                        self.squares.remove(&k);
                    }
                }
            }
        }
        self.span[id] = NOWHERE;
    }

    /// How far along a line the first box is, as a fraction of it: 1 if the way
    /// is clear. With which it is, and how far along the line comes out of it.
    fn segment(&self, from: Vector3, to_in: Vector3) -> (f64, i64, f64) {
        const CLEAR: (f64, i64, f64) = (1.0, -1, 1.0);
        if self.dead.is_empty() {
            return CLEAR;
        }
        let full = from.distance_to(to_in) as f64;
        // something that has left the world: a line to it has no length to walk
        if !full.is_finite() || !from.is_finite() || !to_in.is_finite() {
            return CLEAR;
        }
        let mut to = to_in;
        let mut part = 1.0f64;
        if full > MAX_SEGMENT {
            part = MAX_SEGMENT / full;
            to = from.lerp(to_in, part as f32);
        }
        let d = to - from;
        let (dx, dy, dz) = (d.x as f64, d.y as f64, d.z as f64);
        let (fx, fy, fz) = (from.x as f64, from.y as f64, from.z as f64);
        let mut best = 1.0f64;
        let mut hit: i64 = -1;
        let mut exit = 1.0f64;
        // The squares the line passes through, in order along it. Every box is
        // filed under each its bounding circle touches, so wherever a box meets
        // the line the square holding that point is one of these; and in order,
        // so once the nearest wall found is nearer than the next square begins
        // the walk is over.
        let (mut ci, mut cj) = (cell_of(fx), cell_of(fz));
        let (ce, cje) = (cell_of(to.x as f64), cell_of(to.z as f64));
        let si = if dx > 0.0 { 1 } else { -1 };
        let sj = if dz > 0.0 { 1 } else { -1 };
        // how far along the next boundary each way is
        let (mut tmx, mut tdx) = (f64::INFINITY, f64::INFINITY);
        if dx.abs() > 1e-9 {
            tmx = ((ci as f64 + if si > 0 { 1.0 } else { 0.0 }) * CELL - fx) / dx;
            tdx = CELL / dx.abs();
        }
        let (mut tmz, mut tdz) = (f64::INFINITY, f64::INFINITY);
        if dz.abs() > 1e-9 {
            tmz = ((cj as f64 + if sj > 0 { 1.0 } else { 0.0 }) * CELL - fz) / dz;
            tdz = CELL / dz.abs();
        }
        let mut t_in = 0.0f64;
        // (more than the line can cross, against a walk that rounding keeps
        // from ever reaching its last square)
        for _ in 0..1100 {
            if t_in > best {
                break;
            }
            if let Some(sq) = self.squares.get(&key(ci, cj)) {
                // the heights the line is at in here
                let t_out = tmx.min(tmz).min(best);
                let ya = fy + dy * t_in;
                let yb = fy + dy * t_out;
                let mut meet = |ids: &[u32]| {
                    for &id in ids {
                        let id = id as usize;
                        if self.dead[id] == GONE {
                            continue;
                        }
                        let e: &[f32; STRIDE] =
                            self.ent[id * STRIDE..][..STRIDE].try_into().unwrap();
                        let (c, s) = (e[6] as f64, e[7] as f64);
                        let ox = fx - e[0] as f64;
                        let oz = fz - e[2] as f64;
                        // into the box's own frame
                        let px = ox * c + oz * s;
                        let pz = -ox * s + oz * c;
                        let py = fy - e[1] as f64;
                        let vx = dx * c + dz * s;
                        let vz = -dx * s + dz * c;
                        let (mut t0, mut t1, mut x1) = (0.0f64, best, f64::INFINITY);
                        let mut slab = |p: f64, v: f64, lo: f64, hi: f64| -> bool {
                            if v.abs() < 1e-7 {
                                return p >= lo && p <= hi;
                            }
                            let a = (lo - p) / v;
                            let b = (hi - p) / v;
                            t0 = t0.max(a.min(b));
                            t1 = t1.min(a.max(b));
                            x1 = x1.min(a.max(b));
                            t0 <= t1
                        };
                        let (hx, h, hz) = (e[3] as f64, e[4] as f64, e[5] as f64);
                        if !slab(px, vx, -hx, hx) || !slab(pz, vz, -hz, hz) || !slab(py, dy, 0.0, h) {
                            continue;
                        }
                        // (a glasshouse is no wall)
                        if self.open[id] {
                            continue;
                        }
                        best = t0;
                        hit = id as i64;
                        exit = x1;
                    }
                };
                if sq.all.len() <= DENSE {
                    meet(&sq.all);
                } else {
                    // only what stands at them
                    meet(&sq.tall);
                    for b in band_of(ya.min(yb))..=band_of(ya.max(yb)) {
                        meet(sq.band(b));
                    }
                }
            }
            if ci == ce && cj == cje {
                break;
            }
            if tmx < tmz {
                t_in = tmx;
                tmx += tdx;
                ci += si;
            } else {
                t_in = tmz;
                tmz += tdz;
                cj += sj;
            }
            if t_in > 1.0 {
                break;
            }
        }
        // a fraction of the line asked about, not of the part looked at
        if best < 1.0 {
            (best * part, hit, exit * part)
        } else {
            CLEAR
        }
    }

    /// Is (x, z), in the world, in the box at `e` grown by `r` across?
    #[inline]
    fn over(e: &[f32], x: f64, z: f64, r: f64) -> bool {
        let dx = x - e[0] as f64;
        let dz = z - e[2] as f64;
        let (c, s) = (e[6] as f64, e[7] as f64);
        (dx * c + dz * s).abs() <= e[3] as f64 + r && (-dx * s + dz * c).abs() <= e[5] as f64 + r
    }

    /// The first box found within `r` of `p` across the ground that stands
    /// anywhere between `from` and `to` over it, or -1.
    fn stands(&self, p: Vector3, r: f64, from: f64, to: f64, rails: bool) -> i64 {
        let (x, y, z) = (p.x as f64, p.y as f64, p.z as f64);
        let (lo, hi) = (y + from, y + to);
        let (blo, bhi) = (band_of(lo), band_of(hi));
        let test = |ids: &[u32]| -> i64 {
            for &id in ids {
                let dead = self.dead[id as usize];
                if dead != LIVE && (dead != RAIL || !rails) {
                    continue;
                }
                let e = &self.ent[id as usize * STRIDE..][..STRIDE];
                let foot = e[1] as f64;
                if foot > hi || foot + (e[4] as f64) < lo {
                    continue;
                }
                if Solid::over(e, x, z, r) {
                    return id as i64;
                }
            }
            -1
        };
        for j in cell_of(z - r)..=cell_of(z + r) {
            for i in cell_of(x - r)..=cell_of(x + r) {
                let Some(sq) = self.squares.get(&key(i, j)) else { continue };
                // asked about so much height at once that the same wall would
                // be met in one band after another, it is read whole
                if sq.all.len() <= DENSE || bhi - blo >= 8 {
                    let id = test(&sq.all);
                    if id >= 0 {
                        return id;
                    }
                    continue;
                }
                let id = test(&sq.tall);
                if id >= 0 {
                    return id;
                }
                for b in blo..=bhi {
                    let id = test(sq.band(b));
                    if id >= 0 {
                        return id;
                    }
                }
            }
        }
        -1
    }

    /// The highest top here that is not above `y` by more than a step, if it
    /// is higher than `best`.
    fn floor(&self, x: f64, z: f64, y: f64, mut best: f64) -> f64 {
        let Some(sq) = self.squares.get(&key(cell_of(x), cell_of(z))) else { return best };
        let look = |ids: &[u32], best: &mut f64| {
            for &id in ids {
                let dead = self.dead[id as usize];
                if dead != LIVE && dead != RAIL {
                    continue;
                }
                let e = &self.ent[id as usize * STRIDE..][..STRIDE];
                let top = e[1] as f64 + e[4] as f64;
                if top > y + 0.55 || top <= *best {
                    continue;
                }
                if Solid::over(e, x, z, 0.0) {
                    *best = top;
                }
            }
        };
        if sq.all.len() <= DENSE {
            look(&sq.all, &mut best);
            return best;
        }
        // down through the bands from his feet: a box is filed under the band
        // its top is in, so nothing lower can beat what is as high as a band
        look(&sq.tall, &mut best);
        let top = band_of(y + 0.55);
        for step in 0..FLOOR_BANDS {
            let b = top - step;
            if best >= (b + 1) as f64 * BAND {
                break;
            }
            look(sq.band(b), &mut best);
        }
        best
    }

    /// The highest top here of what starts below `below`.
    fn clear_over(&self, x: f64, z: f64, below: f64) -> f64 {
        let mut best = -1e9f64;
        let Some(sq) = self.squares.get(&key(cell_of(x), cell_of(z))) else { return best };
        for &id in &sq.all {
            let dead = self.dead[id as usize];
            if dead != LIVE && dead != RAIL {
                continue;
            }
            let e = &self.ent[id as usize * STRIDE..][..STRIDE];
            if e[1] as f64 >= below {
                continue;
            }
            let top = e[1] as f64 + e[4] as f64;
            if top > best && Solid::over(e, x, z, 0.0) {
                best = top;
            }
        }
        best
    }

    /// How high what stands here goes.
    fn top(&self, x: f64, z: f64) -> f64 {
        let mut best = -1e9f64;
        let Some(sq) = self.squares.get(&key(cell_of(x), cell_of(z))) else { return best };
        for &id in &sq.all {
            if self.dead[id as usize] != LIVE {
                continue;
            }
            let e = &self.ent[id as usize * STRIDE..][..STRIDE];
            if Solid::over(e, x, z, 0.0) {
                best = best.max(e[1] as f64 + e[4] as f64);
            }
        }
        best
    }

    /// Every box standing that is filed in a rectangle of ground, once each.
    /// One with more squares in it than there are with anything in them is
    /// looked for box by box instead.
    fn ids_in(&self, lo: Vector2, hi: Vector2, soft: bool) -> Vec<i32> {
        let mut out = Vec::new();
        let there = |id: usize| {
            let dead = self.dead[id];
            dead != GONE && (soft || dead != SOFT)
        };
        let (lx, lz) = (lo.x as f64, lo.y as f64);
        let (hx, hz) = (hi.x as f64, hi.y as f64);
        let (i0, i1, j0, j1) = (cell_of(lx), cell_of(hx), cell_of(lz), cell_of(hz));
        let squares = (i1 as i64 - i0 as i64 + 1).saturating_mul(j1 as i64 - j0 as i64 + 1);
        if squares > self.squares.len() as i64 {
            for id in 0..self.dead.len() {
                if !there(id) {
                    continue;
                }
                let e = &self.ent[id * STRIDE..][..STRIDE];
                let (x, z) = (e[0] as f64, e[2] as f64);
                let (a, b) = (e[3] as f64, e[5] as f64);
                let reach = (a * a + b * b).sqrt();
                if x + reach < lx || x - reach > hx || z + reach < lz || z - reach > hz {
                    continue;
                }
                out.push(id as i32);
            }
            return out;
        }
        SEEN.with_borrow_mut(|(turn, seen)| {
            if seen.len() < self.dead.len() {
                seen.resize(self.dead.len(), 0);
            }
            *turn = turn.wrapping_add(1);
            if *turn == 0 {
                seen.fill(0);
                *turn = 1;
            }
            for j in j0..=j1 {
                for i in i0..=i1 {
                    let Some(sq) = self.squares.get(&key(i, j)) else { continue };
                    for &id in &sq.all {
                        if seen[id as usize] == *turn {
                            continue;
                        }
                        seen[id as usize] = *turn;
                        if there(id as usize) {
                            out.push(id as i32);
                        }
                    }
                }
            }
        });
        out
    }
}

// ------------------------------------------------------------ from the game

fn field() -> RwLockReadGuard<'static, Option<Solid>> {
    FIELD.read().unwrap_or_else(|e| e.into_inner())
}

/// Nothing stands anywhere.
pub fn clear() {
    *FIELD.write().unwrap_or_else(|e| e.into_inner()) = None;
    CHANGES.fetch_add(1, Ordering::Relaxed);
}

/// A number that is another one when anything standing has changed: for whoever keeps
/// what he has looked up.
pub fn changes() -> u32 {
    CHANGES.load(Ordering::Relaxed)
}

/// The boxes `ids`, as they are in `ent` and `dead` now. If that is most of what
/// there is -- a world just laid, a chart moved -- all of it is filed afresh,
/// which is quicker than finding each where it was.
pub fn take(ent: &[f32], dead: &[u8], ids: &[i32]) {
    let n = dead.len().min(ent.len() / STRIDE);
    if !ids.is_empty() {
        CHANGES.fetch_add(1, Ordering::Relaxed);
    }
    let mut g = FIELD.write().unwrap_or_else(|e| e.into_inner());
    let f = g.get_or_insert_with(Solid::new);
    if ids.len() * 2 > f.dead.len().max(128) {
        let mut marks =
            [&mut f.open, &mut f.indoor, &mut f.door, &mut f.light].map(std::mem::take);
        marks.iter_mut().for_each(|m| m.resize(n, false));
        *f = Solid::new();
        f.room_for(n);
        [f.open, f.indoor, f.door, f.light] = marks;
        for id in 0..n {
            f.put(id, &ent[id * STRIDE..(id + 1) * STRIDE], dead[id]);
        }
        return;
    }
    for &id in ids {
        let id = id as usize;
        if id < n {
            f.put(id, &ent[id * STRIDE..(id + 1) * STRIDE], dead[id]);
        }
    }
}

fn mark(id: i64, which: fn(&mut Solid) -> &mut Vec<bool>) {
    let mut g = FIELD.write().unwrap_or_else(|e| e.into_inner());
    let f = g.get_or_insert_with(Solid::new);
    if id >= 0 {
        f.room_for(id as usize + 1);
        which(f)[id as usize] = true;
    }
}

/// Box `id` is a frame round glass: solid to what moves, nothing to a round.
pub fn open(id: i64) {
    mark(id, |f| &mut f.open);
}

/// Box `id` is a door, shut.
pub fn door(id: i64) {
    mark(id, |f| &mut f.door);
}

/// Box `id` hides who is behind it, and stops nothing.
pub fn light(id: i64) {
    mark(id, |f| &mut f.light);
}

/// The boxes `ids` are part of a building that has been opened up, or no more.
pub fn indoor(ids: &[i32], on: bool) {
    let mut g = FIELD.write().unwrap_or_else(|e| e.into_inner());
    let f = g.get_or_insert_with(Solid::new);
    for id in ids.iter().filter(|id| **id >= 0) {
        f.room_for(*id as usize + 1);
        f.indoor[*id as usize] = on;
    }
}

pub fn segment(from: Vector3, to: Vector3) -> f64 {
    let (t, id, exit) = field().as_ref().map_or((1.0, -1, 1.0), |f| f.segment(from, to));
    MET.set((id, exit));
    t
}

/// What the last line asked about on this thread met, and how far along the
/// line it comes out of it.
pub fn met() -> (i64, f64) {
    MET.get()
}

pub fn stands(p: Vector3, r: f64, from: f64, to: f64, rails: bool) -> i64 {
    if !p.is_finite() {
        return -1;
    }
    field().as_ref().map_or(-1, |f| f.stands(p, r, from, to, rails))
}

pub fn floor(x: f64, z: f64, y: f64, best: f64) -> f64 {
    field().as_ref().map_or(best, |f| f.floor(x, z, y, best))
}

pub fn clear_over(x: f64, z: f64, below: f64) -> f64 {
    field().as_ref().map_or(-1e9, |f| f.clear_over(x, z, below))
}

pub fn top(x: f64, z: f64) -> f64 {
    field().as_ref().map_or(-1e9, |f| f.top(x, z))
}

/// One thing on a map: x, z, half across, half along, yaw and height.
const ROW: usize = 6;
/// How far past the outline of a building counts as inside it.
const EAVES: f32 = 0.6;
/// What stands higher than this is a building, to a map.
const LOW: f32 = 4.0;

/// What a map draws of a rectangle of ground, as triangles in metres from `at`:
/// `rows`, and then every box standing there that is not part of a building,
/// is not narrower than `thin` either side of its middle and is not inside any
/// of the rows in the first `hides` numbers of them -- `limit` of them at most,
/// all told. What is high is one colour, and what is low the other.
pub fn map(lo: Vector2, hi: Vector2, at: Vector2, limit: usize, thin: f64, rows: &[f32], hides: usize,
        colours: [Color; 2]) -> (Vec<Vector2>, Vec<Color>) {
    let mut corners = Vec::new();
    let mut paint = Vec::new();
    let mut draw = |x: f32, z: f32, half: (f32, f32), (cos, sin): (f32, f32), high: f32| {
        if paint.len() >= limit * 6 {
            return;
        }
        let mid = Vector2::new(x, z) - at;
        let across = Vector2::new(cos, -sin) * half.0;
        let along = Vector2::new(sin, cos) * half.1;
        let [a, b, c, d] =
            [mid - across - along, mid + across - along, mid + across + along, mid - across + along];
        corners.extend([a, b, c, a, c, d]);
        paint.extend([colours[(high <= LOW) as usize]; 6]);
    };
    for r in rows.chunks_exact(ROW) {
        draw(r[0], r[1], (r[2], r[3]), (r[4].cos(), r[4].sin()), r[5]);
    }
    let over: Vec<[f32; 6]> = rows
        .chunks_exact(ROW)
        .take(hides / ROW)
        .map(|r| [r[0], r[1], r[2] + EAVES, r[3] + EAVES, r[4].cos(), r[4].sin()])
        .collect();
    let held = field();
    let Some(f) = held.as_ref() else { return (corners, paint) };
    for id in f.ids_in(lo, hi, false) {
        let e = &f.ent[id as usize * STRIDE..][..STRIDE];
        if f.indoor[id as usize] || (e[3].min(e[5]) as f64) < thin {
            continue;
        }
        let inside = over.iter().any(|o| {
            let (dx, dz) = (e[0] - o[0], e[2] - o[1]);
            (dx * o[4] - dz * o[5]).abs() < o[2] && (dx * o[5] + dz * o[4]).abs() < o[3]
        });
        if !inside {
            draw(e[0], e[2], (e[3], e[5]), (e[6], -e[7]), e[4]);
        }
    }
    (corners, paint)
}

pub fn ids_in(lo: Vector2, hi: Vector2, soft: bool) -> Vec<i32> {
    field().as_ref().map_or(Vec::new(), |f| f.ids_in(lo, hi, soft))
}

/// The boxes standing in a rectangle of ground, one after another, each as `ent`
/// has it.
pub fn each_in(lo: Vector2, hi: Vector2, mut look: impl FnMut(i32, [f64; STRIDE])) {
    let held = field();
    let Some(f) = held.as_ref() else { return };
    for id in f.ids_in(lo, hi, false) {
        let e = &f.ent[id as usize * STRIDE..][..STRIDE];
        look(id, std::array::from_fn(|k| e[k] as f64));
    }
}

/// Box `id`, as `ent` has it, if it is standing.
pub fn stands_as(id: u32) -> Option<[f64; STRIDE]> {
    let held = field();
    let f = held.as_ref()?;
    let k = id as usize;
    if !matches!(f.dead.get(k), Some(&LIVE)) {
        return None;
    }
    let e = f.ent.get(k * STRIDE..(k + 1) * STRIDE)?;
    Some(std::array::from_fn(|k| e[k] as f64))
}

/// The boxes standing in a rectangle of ground that are no narrower than `least`
/// either way from their middles.
pub fn wide_in(lo: Vector2, hi: Vector2, least: f32) -> Vec<i32> {
    let held = field();
    let Some(f) = held.as_ref() else { return Vec::new() };
    let mut out = f.ids_in(lo, hi, false);
    out.retain(|id| {
        let e = &f.ent[*id as usize * STRIDE..][..STRIDE];
        e[3].min(e[5]) >= least
    });
    out
}

/// The field, for somebody with a lot of lines to ask about one after another.
pub struct Look(RwLockReadGuard<'static, Option<Solid>>);

pub fn look() -> Look {
    Look(field())
}

impl Look {
    /// Is there nothing at all in the way?
    pub fn clear(&self, from: Vector3, to: Vector3) -> bool {
        self.0.as_ref().is_none_or(|f| f.segment(from, to).1 < 0)
    }

    /// Is the first thing in the way one that would stop a round?
    pub fn stopped(&self, from: Vector3, to: Vector3) -> bool {
        self.0.as_ref().is_some_and(|f| {
            let id = f.segment(from, to).1;
            id >= 0 && f.dead[id as usize] != SOFT && !f.light[id as usize]
        })
    }
}

/// What a route goes round in a rectangle of ground, one row of `ent` after
/// another: all that stands there but doors, and the parapets of bridges, which
/// the planner knows from their decks.
pub fn in_the_way(lo: Vector2, hi: Vector2) -> Vec<f32> {
    let held = field();
    let Some(f) = held.as_ref() else { return Vec::new() };
    let mut rows = Vec::new();
    for id in f.ids_in(lo, hi, false) {
        let id = id as usize;
        let e = &f.ent[id * STRIDE..][..STRIDE];
        let reach = e[3].hypot(e[5]);
        if f.dead[id] == LIVE && !f.door[id] && e[0] + reach >= lo.x && e[0] - reach <= hi.x
                && e[2] + reach >= lo.y && e[2] - reach <= hi.y {
            rows.extend_from_slice(e);
        }
    }
    rows
}

/// The boxes standing within `within` of `at` on the flat, the nearest first and no
/// more than `most` of them.
pub fn near(at: Vector3, within: f64, most: usize) -> Vec<i32> {
    let (x, z) = (at.x as f64, at.z as f64);
    let reach = within as f32;
    let mut all: Vec<(f64, i32)> = Vec::new();
    each_in(Vector2::new(at.x - reach, at.z - reach), Vector2::new(at.x + reach, at.z + reach), |id, e| {
        let d = (e[0] - x).hypot(e[2] - z);
        if d < within {
            all.push((d, id));
        }
    });
    let nearer = |a: &(f64, i32), b: &(f64, i32)| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1));
    if all.len() > most {
        all.select_nth_unstable_by(most, nearer);
        all.truncate(most);
    }
    all.sort_unstable_by(nearer);
    all.into_iter().map(|e| e.1).collect()
}

/// How many squares have anything in them, how many boxes are filed in them all
/// told, and the most in any one.
pub fn filed() -> (i64, i64, i64) {
    field().as_ref().map_or((0, 0, 0), |f| {
        let mut all = 0;
        let mut most = 0;
        for sq in f.squares.values() {
            all += sq.all.len() as i64;
            most = most.max(sq.all.len() as i64);
        }
        (f.squares.len() as i64, all, most)
    })
}
