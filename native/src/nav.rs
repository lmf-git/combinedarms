//! Routes across the whole map, for men, vehicles and aircraft.
//!
//! The street fight had its own grids, two hundred and sixty metres on a side
//! round its crossroads; outside them a tank drove straight at its goal and
//! looked a few metres ahead, a man walked straight at his, and an aeroplane
//! flew at a point a set height over the ground *there*, whatever stood in
//! between.
//!
//! Ground routes are found on a cost grid of `FINE` metre cells -- slope,
//! water, the roads, the bridge decks and every box in the obstacle field --
//! built a tile at a time, only where a route goes, and kept. A long route is
//! found first on a coarse grid (`COARSE` metre cells, a cheap summary of the
//! same things), and then on the fine grid inside a corridor round the coarse
//! one, which is what keeps a twenty kilometre search to a few hundred
//! thousand cells. Air routes go round the threat circles they are given on a
//! coarse grid of their own and are then given a height profile that climbs
//! before a ridge rather than at it.
//!
//! Everything runs on the worker pool: a request is queued and its answer is
//! collected a frame or two later. Nothing here ever blocks a frame.

use crate::index::FxHasher;
use crate::pool;
use crate::solid;
use crate::sphere;
use crate::world::Ground;
use godot::prelude::Vector2;
use rayon::prelude::*;
use std::collections::{BinaryHeap, HashMap};
use std::hash::BuildHasherDefault;
use std::sync::{Arc, Mutex, RwLock};
use std::cmp::Ordering;

type Fx<K, V> = HashMap<K, V, BuildHasherDefault<FxHasher>>;

pub const FINE: f32 = 4.0;
/// Fine cells to a tile's side.
const TILE: i32 = 128;
pub const COARSE: f32 = 64.0;
/// Fine cells to a coarse cell's side.
const SUB: i32 = (COARSE / FINE) as i32;
/// Coarse cells to a coarse tile's side.
const CTILE: i32 = 64;

/// Who is going: a man on foot or something on wheels or tracks.
#[allow(dead_code)]
pub const FOOT: usize = 0;
pub const WHEELS: usize = 1;

/// Cost of a cell to cross, in tenths of plain open ground; 0 cannot be.
const OPEN: u8 = 10;
const BLOCKED: u8 = 0;

// ------------------------------------------------------------ what it knows

/// What stands in one strip of a tile, out of the obstacle field: x, ybase, z,
/// hx, height, hz, cos, -sin, eight floats a box.
///
/// The planner had a copy of the whole field, three megabytes, taken and filed
/// again for every change anywhere in it; and a town being fought over changes
/// every second.
struct Boxes {
    ent: Vec<f32>,
    /// box numbers by 32 m cell
    hash: Fx<(i32, i32), Vec<u32>>,
}

const BOX_CELL: f32 = 32.0;

/// How far outside a cell a box can stand and still be in the way in it.
const BESIDE: f32 = 2.0;

impl Boxes {
    fn within(x0: f32, z0: f32, x1: f32, z1: f32) -> Boxes {
        let ent = solid::in_the_way(Vector2::new(x0 - BESIDE, z0 - BESIDE), Vector2::new(x1 + BESIDE, z1 + BESIDE));
        let mut hash: Fx<(i32, i32), Vec<u32>> = Fx::default();
        for i in 0..ent.len() / 8 {
            let b = i * 8;
            let r = (ent[b + 3] * ent[b + 3] + ent[b + 5] * ent[b + 5]).sqrt() + BESIDE;
            let (x, z) = (ent[b], ent[b + 2]);
            for j in ((z - r) / BOX_CELL).floor() as i32..=((z + r) / BOX_CELL).floor() as i32 {
                for k in ((x - r) / BOX_CELL).floor() as i32..=((x + r) / BOX_CELL).floor() as i32 {
                    hash.entry((k, j)).or_default().push(i as u32);
                }
            }
        }
        Boxes { ent, hash }
    }

    /// The tallest standing box over (x, z), grown by `pad` all round, as its
    /// height above its own base; 0 where there is none.
    fn tallest(&self, x: f32, z: f32, pad: f32) -> f32 {
        let key = ((x / BOX_CELL).floor() as i32, (z / BOX_CELL).floor() as i32);
        let Some(ids) = self.hash.get(&key) else { return 0.0 };
        let mut best = 0.0f32;
        for &id in ids {
            let b = id as usize * 8;
            let e = &self.ent;
            let (dx, dz) = (x - e[b], z - e[b + 2]);
            let (c, s) = (e[b + 6], e[b + 7]);
            let lx = dx * c + dz * s;
            let lz = -dx * s + dz * c;
            if lx.abs() <= e[b + 3] + pad && lz.abs() <= e[b + 5] + pad {
                best = best.max(e[b + 4]);
            }
        }
        best
    }
}

/// A road bridge's deck as a polyline, with the segments that have come down.
#[derive(Clone)]
struct Deck {
    pts: Vec<[f32; 2]>,
    /// the deck's top at each point, in the world's heights (`Ground::world_y`)
    ys: Vec<f32>,
    cut: Vec<bool>,
    /// x0, z0, x1, z1 round it, the deck's width out
    bbox: [f32; 4],
}

const DECK_HALF: f32 = 7.5;

/// Shared, not copied: a reader takes its own handle and lets the lock go
/// before it does anything with it. No lock here, nor the field's (`solid`), is
/// ever held across work on the pool. A tile build held a read lock through its
/// parallel loops, and an update of the field waiting for the write lock made
/// every later reader wait behind it -- among them the very workers the tile
/// build was waiting on. The pool stopped, and the main thread with it, as soon
/// as anything asked it for a route or a sight line: a nuclear burst, which
/// changes more of the field at once than anything else, froze the game seconds
/// after it went off.
static DECKS: RwLock<Option<Arc<Vec<Deck>>>> = RwLock::new(None);

fn decks_now() -> Arc<Vec<Deck>> {
    DECKS.read().unwrap().clone().unwrap_or_default()
}

/// What there is to go round, over and under in a strip of a tile.
struct Known {
    boxes: Boxes,
    decks: Arc<Vec<Deck>>,
}

/// The tiles built so far, fine and coarse, keyed by tile; and a count that
/// any change bumps, so a tile built from old knowledge is not kept.
struct Tiles {
    fine: Fx<(i32, i32), Arc<Tile>>,
    coarse: Fx<(i32, i32), Arc<Tile>>,
    gen: u64,
}

static TILES: Mutex<Option<Tiles>> = Mutex::new(None);

/// A square of cells, a cost per cell for each of FOOT and WHEELS.
struct Tile {
    cost: [Vec<u8>; 2],
    /// `C_GROUND` to `C_HIGH`, per cell, for each of FOOT and WHEELS
    class: [Vec<u8>; 2],
}

/// The most fine tiles kept: a tile is two cost bytes a cell, 32 KB.
const KEEP_FINE: usize = 3000;

fn with_tiles<R>(f: impl FnOnce(&mut Tiles) -> R) -> R {
    let mut g = TILES.lock().unwrap();
    let t = g.get_or_insert_with(|| Tiles { fine: Fx::default(), coarse: Fx::default(), gen: 0 });
    f(t)
}

/// Forget every tile: the chart moved, or the world was built again.
pub fn reset() {
    with_tiles(|t| {
        t.fine.clear();
        t.coarse.clear();
        t.gen += 1;
    });
}

/// The obstacle field has changed: in `rects` (x0, z0, x1, z1 each), or, with
/// `all`, anywhere.
pub fn changed(rects: &[f32], all: bool) {
    if all {
        reset();
    } else {
        forget(rects);
    }
}

/// The bridge decks: one polyline each, and a flag per segment that is down.
pub fn set_decks(lines: Vec<Vec<[f32; 2]>>, tops: Vec<Vec<f32>>, cuts: Vec<Vec<bool>>) {
    let decks: Vec<Deck> = lines.into_iter().zip(tops).zip(cuts).map(|((pts, ys), cut)| {
        let mut bbox = [f32::INFINITY, f32::INFINITY, f32::NEG_INFINITY, f32::NEG_INFINITY];
        for p in &pts {
            bbox = [bbox[0].min(p[0] - DECK_HALF), bbox[1].min(p[1] - DECK_HALF),
                bbox[2].max(p[0] + DECK_HALF), bbox[3].max(p[1] + DECK_HALF)];
        }
        Deck { pts, ys, cut, bbox }
    }).collect();
    let mut rects = Vec::new();
    for d in &decks {
        for p in &d.pts {
            rects.extend_from_slice(&[p[0] - 40.0, p[1] - 40.0, p[0] + 40.0, p[1] + 40.0]);
        }
    }
    *DECKS.write().unwrap() = Some(Arc::new(decks));
    forget(&rects);
}

/// Drop the tiles under these rectangles, fine and coarse.
fn forget(rects: &[f32]) {
    if rects.is_empty() {
        return;
    }
    with_tiles(|t| {
        t.gen += 1;
        for r in rects.chunks_exact(4) {
            let span = FINE * TILE as f32;
            for j in (r[1] / span).floor() as i32..=(r[3] / span).floor() as i32 {
                for i in (r[0] / span).floor() as i32..=(r[2] / span).floor() as i32 {
                    t.fine.remove(&(i, j));
                }
            }
            let cspan = COARSE * CTILE as f32;
            for j in (r[1] / cspan).floor() as i32..=(r[3] / cspan).floor() as i32 {
                for i in (r[0] / cspan).floor() as i32..=(r[2] / cspan).floor() as i32 {
                    t.coarse.remove(&(i, j));
                }
            }
        }
    });
}

// ------------------------------------------------------------- what it costs

/// Grade limits: steeper than this is a wall to it.
const FOOT_GRADE: f32 = 1.0;
const WHEEL_GRADE: f32 = 0.62;
/// A box taller than this stops a man (he vaults what is lower, slowly).
const VAULT: f32 = 1.1;
/// ...and taller than this stops a vehicle.
const KERB: f32 = 0.7;
/// How near a road's middle counts as on it.
const ROAD_HALF: f32 = 6.0;

/// What is overhead (or underfoot) at a point: no deck, a span that has come
/// down, or a standing deck with its top here.
#[derive(Clone, Copy, PartialEq)]
enum DeckAt {
    None,
    Down,
    Up(f32),
}

fn deck_near(decks: &[Deck], x: f32, z: f32) -> DeckAt {
    deck_within(decks, x, z, DECK_HALF)
}

/// `deck_near` out to `half` either side of the deck's line.
fn deck_within(decks: &[Deck], x: f32, z: f32, half: f32) -> DeckAt {
    // a span down anywhere near wins over a standing one beside it: at the
    // joint the cells are both, and the way across the gap began there
    let mut down = false;
    let mut up = false;
    let mut top = f32::NEG_INFINITY;
    for d in decks {
        let m = (half - DECK_HALF).max(0.0);
        if x < d.bbox[0] - m || z < d.bbox[1] - m || x > d.bbox[2] + m || z > d.bbox[3] + m {
            continue;
        }
        for s in 0..d.pts.len().saturating_sub(1) {
            let (a, b) = (d.pts[s], d.pts[s + 1]);
            let (abx, abz) = (b[0] - a[0], b[1] - a[1]);
            let l2 = (abx * abx + abz * abz).max(1e-3);
            let t = (((x - a[0]) * abx + (z - a[1]) * abz) / l2).clamp(0.0, 1.0);
            let (px, pz) = (a[0] + abx * t - x, a[1] + abz * t - z);
            if px * px + pz * pz < half * half {
                if d.cut.get(s).copied().unwrap_or(false) {
                    down = true;
                } else {
                    up = true;
                    if let (Some(ya), Some(yb)) = (d.ys.get(s), d.ys.get(s + 1)) {
                        top = top.max(ya + (yb - ya) * t);
                    }
                }
            }
        }
    }
    if down {
        DeckAt::Down
    } else if up {
        DeckAt::Up(top)
    } else {
        DeckAt::None
    }
}

/// The top of the standing deck (x, z) is beside, within `half` of its line, if
/// it is beside the length of it and not off one of its ends.
fn deck_beside(decks: &[Deck], x: f32, z: f32, half: f32) -> Option<f32> {
    for d in decks {
        let m = (half - DECK_HALF).max(0.0);
        if x < d.bbox[0] - m || z < d.bbox[1] - m || x > d.bbox[2] + m || z > d.bbox[3] + m {
            continue;
        }
        let last = d.pts.len().saturating_sub(2);
        for s in 0..d.pts.len().saturating_sub(1) {
            if d.cut.get(s).copied().unwrap_or(false) {
                continue;
            }
            let (a, b) = (d.pts[s], d.pts[s + 1]);
            let (abx, abz) = (b[0] - a[0], b[1] - a[1]);
            let l2 = (abx * abx + abz * abz).max(1e-3);
            let t = ((x - a[0]) * abx + (z - a[1]) * abz) / l2;
            if (s == 0 && t < 0.0) || (s == last && t > 1.0) {
                continue;
            }
            let t = t.clamp(0.0, 1.0);
            let (px, pz) = (a[0] + abx * t - x, a[1] + abz * t - z);
            if px * px + pz * pz < half * half {
                if let (Some(ya), Some(yb)) = (d.ys.get(s), d.ys.get(s + 1)) {
                    let top = ya + (yb - ya) * t;
                    if top.is_finite() {
                        return Some(top);
                    }
                }
            }
        }
    }
    None
}

// ------------------------------------------------------- over and under a deck
//
// A fine cell a deck crosses is two places: the deck, and the ground under
// it. The search keeps them apart as two layers, and goes from one to the
// other only where the deck comes down to the ground at its ends. Taken as
// the deck alone, a man on the valley floor under a bridge was routed along
// it, and walked up the bank into the girder where the deck meets the ground.

/// No deck over this cell.
const C_GROUND: u8 = 0;
/// The deck's end: within a step of the ground, and the way on and off it.
const C_END: u8 = 1;
/// Too low over the ground to go under, too high to step onto: the deck only.
const C_LOW: u8 = 2;
/// High enough to go under: the deck on top, the ground beneath, both.
const C_HIGH: u8 = 3;
/// A deck no higher than this over the ground is stepped onto.
const DECK_STEP: f32 = 1.0;
/// A deck lower than this over the ground cannot be gone under: the girder
/// (1.9 m) and a man, or a vehicle.
const DECK_CLEAR: [f32; 2] = [1.9 + 2.0, 1.9 + 3.8];
/// The cost of a cell of deck: a road.
const DECK_COST: [u8; 2] = [8, 4];
/// How far either side of its line the deck is drawn (`RoadNet.BRIDGE_HALF`),
/// and a man's or a vehicle's half width past that: beside the deck, where it
/// is too low to stand under, the ground is shut too. The deck as somewhere
/// to walk is narrower (`DECK_HALF`), so as not to route along its very edge.
const DECK_EDGE: [f32; 2] = [8.5 + 0.5, 8.5 + 2.0];
/// A deck this far under the ground beside it has its parapet under it too.
const DECK_SUNK: f32 = -1.0;

/// The costs of one cell `size` across with its corner at (x0, z0), sampled at
/// `n` by `n` points: [foot, wheels].
/// ...and what kind of place it is for each, as `C_GROUND` to `C_HIGH`. Where
/// the deck is over the cell, the cost is the deck's unless it is high enough
/// to go under, when it is the ground's (the deck's is `DECK_COST`).
fn cell_cost(g: &Ground, kn: &Known, x0: f32, z0: f32, size: f32, n: usize, chart: &sphere::Chart,
        heights: &[f32], stride: usize, hi: usize, hj: usize) -> ([u8; 2], [u8; 2]) {
    let cx = x0 + size * 0.5;
    let cz = z0 + size * 0.5;
    match deck_near(&kn.decks, cx, cz) {
        // a gap where one came down
        DeckAt::Down => ([BLOCKED, BLOCKED], [C_GROUND, C_GROUND]),
        DeckAt::None => {
            let mut cost = ground_cost(g, kn, x0, z0, size, n, chart, heights, stride, hi, hj);
            // just off the deck's walking width, but under its edge
            if n == 1 {
                for who in 0..2 {
                    if let DeckAt::Up(top) = deck_within(&kn.decks, cx, cz, DECK_EDGE[who]) {
                        let gy = heights[hj * stride + hi].max(heights[hj * stride + hi + 1])
                            .max(heights[(hj + 1) * stride + hi])
                            .max(heights[(hj + 1) * stride + hi + 1]);
                        let over = top - gy;
                        if top.is_finite() && over > DECK_STEP && over < DECK_CLEAR[who] {
                            cost[who] = BLOCKED;
                        }
                    }
                    // and where the deck is no more than a step up, its
                    // parapet stands between the two: on and off it by its
                    // ends. (A whole cell wide, or a route slips between.)
                    if cost[who] != BLOCKED
                        && deck_beside(&kn.decks, cx, cz, DECK_EDGE[who].max(DECK_HALF + size))
                            .is_some_and(|top| {
                                let gy = heights[hj * stride + hi];
                                top - gy > DECK_SUNK && top - gy < DECK_CLEAR[who]
                            })
                    {
                        cost[who] = BLOCKED;
                    }
                }
            }
            (cost, [C_GROUND, C_GROUND])
        }
        // a coarse cell is a summary: the deck is a road through it
        DeckAt::Up(_) if n != 1 => (DECK_COST, [C_GROUND, C_GROUND]),
        DeckAt::Up(top) => {
            let h00 = heights[hj * stride + hi];
            let h10 = heights[hj * stride + hi + 1];
            let h01 = heights[(hj + 1) * stride + hi];
            let h11 = heights[(hj + 1) * stride + hi + 1];
            // a cell on the bank at a deck's end can have two metres of
            // ground in it: the way on only if the deck is a step off the
            // lowest of it, the way under only if there is room over the
            // highest
            let gap = top - h00.min(h10).min(h01).min(h11);
            let room = top - h00.max(h10).max(h01).max(h11);
            let under = ground_cost(g, kn, x0, z0, size, n, chart, heights, stride, hi, hj);
            let mut cost = DECK_COST;
            let mut class = [C_END; 2];
            for who in 0..2 {
                class[who] = if !top.is_finite() || gap <= DECK_STEP {
                    C_END
                } else if room < DECK_CLEAR[who] {
                    C_LOW
                } else {
                    cost[who] = under[who];
                    C_HIGH
                };
            }
            (cost, class)
        }
    }
}

/// A cell's costs as the ground has them, decks aside.
#[allow(clippy::too_many_arguments)]
fn ground_cost(g: &Ground, kn: &Known, x0: f32, z0: f32, size: f32, n: usize, chart: &sphere::Chart,
        heights: &[f32], stride: usize, hi: usize, hj: usize) -> [u8; 2] {
    let cx = x0 + size * 0.5;
    let cz = z0 + size * 0.5;
    // slope from the corner heights
    let h00 = heights[hj * stride + hi];
    let h10 = heights[hj * stride + hi + 1];
    let h01 = heights[(hj + 1) * stride + hi];
    let h11 = heights[(hj + 1) * stride + hi + 1];
    let lo = h00.min(h10).min(h01).min(h11);
    let hi_h = h00.max(h10).max(h01).max(h11);
    let grade = (hi_h - lo) / size;
    // water: the middle and most of the corners under it
    let sea = sphere::sea_at(chart, cx, cz);
    let wet = [h00, h10, h01, h11].iter().filter(|h| **h < sea + 0.3).count();
    if wet >= 3 {
        return [BLOCKED, BLOCKED];
    }
    let road = crate::index::segments()
        .map(|s| s.distance(cx, cz, ROAD_HALF * 4.0) < ROAD_HALF + size * 0.35)
        .unwrap_or(false);
    let mut foot: f32 = if grade > FOOT_GRADE { 0.0 } else { 10.0 + grade * 30.0 };
    let mut wheel: f32 = if grade > WHEEL_GRADE { 0.0 } else { 10.0 + grade * 70.0 };
    if road {
        if foot > 0.0 { foot = foot.min(8.0); }
        if wheel > 0.0 { wheel = wheel.min(4.0 + grade * 10.0); }
    }
    // what stands on it
    let mut built = 0usize;
    let mut low = 0usize;
    let mut tall_wheel = 0usize;
    let step = size / n as f32;
    for j in 0..n {
        for i in 0..n {
            let px = x0 + (i as f32 + 0.5) * step;
            let pz = z0 + (j as f32 + 0.5) * step;
            let t_foot = kn.boxes.tallest(px, pz, 0.35);
            if t_foot > VAULT {
                built += 1;
            } else if t_foot > 0.3 {
                low += 1;
            }
            if kn.boxes.tallest(px, pz, 1.6) > KERB {
                tall_wheel += 1;
            }
        }
    }
    let samples = (n * n) as f32;
    let _ = g;
    if n == 1 {
        if built > 0 { foot = 0.0; } else if low > 0 { foot *= 3.0; }
        if tall_wheel > 0 { wheel = 0.0; }
    } else {
        // a coarse cell: built over, it is dear, not shut -- a street runs
        // through most blocks, and the fine search finds it
        let fb = built as f32 / samples;
        let fw = tall_wheel as f32 / samples;
        if foot > 0.0 { foot *= 1.0 + fb * 3.0 + low as f32 / samples; }
        if wheel > 0.0 { wheel *= 1.0 + fw * 4.0; }
        if fb > 0.97 { foot = 0.0; }
        if fw > 0.97 { wheel = 0.0; }
    }
    let q = |v: f32| -> u8 { if v <= 0.0 { BLOCKED } else { v.round().clamp(1.0, 255.0) as u8 } };
    [q(foot), q(wheel)]
}

/// Build the tile (ti, tj) of cells `size` across, `side` to a side, each
/// sampled `n` by `n` for boxes.
fn build_tile(ti: i32, tj: i32, size: f32, side: i32, n: usize) -> Tile {
    let g = Ground::land();
    let chart = sphere::chart();
    let decks = decks_now();
    let s = side as usize;
    let x0 = ti as f32 * side as f32 * size;
    let z0 = tj as f32 * side as f32 * size;
    let stride = s + 1;
    // the corner heights, shared between neighbouring cells
    let mut heights = vec![0f32; stride * stride];
    heights.par_chunks_mut(stride).enumerate().for_each(|(j, row)| {
        for (i, h) in row.iter_mut().enumerate() {
            *h = g.world_y(x0 + i as f32 * size, z0 + j as f32 * size);
        }
    });
    // so many rows together, with what stands in them
    let deep = ((BOX_CELL / size) as usize).max(1);
    let rows: Vec<Vec<([u8; 2], [u8; 2])>> = (0..s.div_ceil(deep)).into_par_iter().map(|k| {
        let these = k * deep..((k + 1) * deep).min(s);
        let z = |j: usize| z0 + j as f32 * size;
        let boxes = Boxes::within(x0, z(these.start), x0 + s as f32 * size, z(these.end));
        let kn = Known { boxes, decks: decks.clone() };
        these.flat_map(|j| (0..s).map(move |i| (i, j))).map(|(i, j)| {
            cell_cost(&g, &kn, x0 + i as f32 * size, z(j), size, n, &chart, &heights, stride, i, j)
        }).collect()
    }).collect();
    let mut foot = Vec::with_capacity(s * s);
    let mut wheel = Vec::with_capacity(s * s);
    let mut cf = Vec::with_capacity(s * s);
    let mut cw = Vec::with_capacity(s * s);
    for r in rows {
        for (c, k) in r {
            foot.push(c[0]);
            wheel.push(c[1]);
            cf.push(k[0]);
            cw.push(k[1]);
        }
    }
    Tile { cost: [foot, wheel], class: [cf, cw] }
}

/// The fine tiles these keys need, built across the pool where missing.
fn fine_tiles(keys: &[(i32, i32)]) -> Fx<(i32, i32), Arc<Tile>> {
    let (mut have, gen) = with_tiles(|t| {
        let mut have: Fx<(i32, i32), Arc<Tile>> = Fx::default();
        for k in keys {
            if let Some(a) = t.fine.get(k) {
                have.insert(*k, a.clone());
            }
        }
        (have, t.gen)
    });
    let missing: Vec<(i32, i32)> = keys.iter().filter(|k| !have.contains_key(k)).copied().collect();
    let built: Vec<((i32, i32), Arc<Tile>)> = missing
        .par_iter()
        .map(|&(i, j)| ((i, j), Arc::new(build_tile(i, j, FINE, TILE, 1))))
        .collect();
    with_tiles(|t| {
        if t.gen == gen {
            if t.fine.len() + built.len() > KEEP_FINE {
                t.fine.clear();
            }
            for (k, a) in &built {
                t.fine.insert(*k, a.clone());
            }
        }
    });
    for (k, a) in built {
        have.insert(k, a);
    }
    have
}

fn coarse_tiles(keys: &[(i32, i32)]) -> Fx<(i32, i32), Arc<Tile>> {
    let (mut have, gen) = with_tiles(|t| {
        let mut have: Fx<(i32, i32), Arc<Tile>> = Fx::default();
        for k in keys {
            if let Some(a) = t.coarse.get(k) {
                have.insert(*k, a.clone());
            }
        }
        (have, t.gen)
    });
    let missing: Vec<(i32, i32)> = keys.iter().filter(|k| !have.contains_key(k)).copied().collect();
    let built: Vec<((i32, i32), Arc<Tile>)> = missing
        .par_iter()
        .map(|&(i, j)| ((i, j), Arc::new(build_tile(i, j, COARSE, CTILE, 4))))
        .collect();
    with_tiles(|t| {
        if t.gen == gen {
            for (k, a) in &built {
                t.coarse.insert(*k, a.clone());
            }
        }
    });
    for (k, a) in built {
        have.insert(k, a);
    }
    have
}

// --------------------------------------------------------------------- search

#[derive(Copy, Clone, PartialEq)]
struct Open {
    f: f32,
    node: u32,
}
impl Eq for Open {}
impl Ord for Open {
    fn cmp(&self, o: &Self) -> Ordering {
        o.f.partial_cmp(&self.f).unwrap_or(Ordering::Equal)
    }
}
impl PartialOrd for Open {
    fn partial_cmp(&self, o: &Self) -> Option<Ordering> {
        Some(self.cmp(o))
    }
}

const DIRS: [(i32, i32, f32); 8] = [
    (1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0),
    (1, 1, std::f32::consts::SQRT_2), (1, -1, std::f32::consts::SQRT_2),
    (-1, 1, std::f32::consts::SQRT_2), (-1, -1, std::f32::consts::SQRT_2),
];

/// A* over cells in a set of allowed blocks: `allowed` maps a block (cells
/// `block` to a side) to its slot; `cost` answers a cell's cost. From `a` to
/// `b` (cell coordinates); the cells of the way, or the way to wherever it got
/// nearest `b` if it could not get there.
fn astar(a: (i32, i32), b: (i32, i32), block: i32, allowed: &Fx<(i32, i32), u32>,
        cost: &dyn Fn(i32, i32) -> u8, min_cost: f32, weight: f32, max_nodes: usize)
        -> (Vec<(i32, i32)>, bool) {
    let per = (block * block) as usize;
    let slots = allowed.len();
    let mut g = vec![f32::INFINITY; slots * per];
    let mut parent = vec![u32::MAX; slots * per];
    let idx = |c: (i32, i32)| -> Option<u32> {
        let bk = (c.0.div_euclid(block), c.1.div_euclid(block));
        let s = *allowed.get(&bk)?;
        let lx = c.0.rem_euclid(block);
        let lz = c.1.rem_euclid(block);
        Some(s * per as u32 + (lz * block + lx) as u32)
    };
    let mut cell_of: Vec<(i32, i32)> = vec![(0, 0); slots * per];
    for (bk, s) in allowed {
        for lz in 0..block {
            for lx in 0..block {
                cell_of[*s as usize * per + (lz * block + lx) as usize] =
                    (bk.0 * block + lx, bk.1 * block + lz);
            }
        }
    }
    let h = |c: (i32, i32)| -> f32 {
        let dx = (c.0 - b.0).abs() as f32;
        let dz = (c.1 - b.1).abs() as f32;
        (dx.max(dz) + (std::f32::consts::SQRT_2 - 1.0) * dx.min(dz)) * min_cost * weight
    };
    let (Some(ia), Some(_)) = (idx(a), idx(b)) else { return (Vec::new(), false) };
    let mut open = BinaryHeap::new();
    g[ia as usize] = 0.0;
    open.push(Open { f: h(a), node: ia });
    let mut best = ia;
    let mut best_h = h(a);
    let mut seen = 0usize;
    let mut reached = false;
    while let Some(Open { f, node }) = open.pop() {
        let c = cell_of[node as usize];
        let gc = g[node as usize];
        if f - h(c) > gc + 1e-3 {
            continue; // stale
        }
        if c == b {
            best = node;
            reached = true;
            break;
        }
        let hc = h(c);
        if hc < best_h {
            best_h = hc;
            best = node;
        }
        seen += 1;
        if seen > max_nodes {
            break;
        }
        let here = cost(c.0, c.1).max(1) as f32;
        for &(dx, dz, len) in &DIRS {
            let nc = (c.0 + dx, c.1 + dz);
            let Some(ni) = idx(nc) else { continue };
            let cn = cost(nc.0, nc.1);
            if cn == BLOCKED {
                continue;
            }
            // no cutting a blocked corner
            if dx != 0 && dz != 0 && (cost(c.0 + dx, c.1) == BLOCKED || cost(c.0, c.1 + dz) == BLOCKED) {
                continue;
            }
            let step = len * 0.5 * (here + cn as f32);
            let ng = gc + step;
            if ng < g[ni as usize] {
                g[ni as usize] = ng;
                parent[ni as usize] = node;
                open.push(Open { f: ng + h(nc), node: ni });
            }
        }
    }
    let mut out = Vec::new();
    let mut n = best;
    while n != u32::MAX {
        out.push(cell_of[n as usize]);
        if n == ia {
            break;
        }
        n = parent[n as usize];
    }
    out.reverse();
    (out, reached)
}

/// The same search over two layers: 0 the ground, 1 a bridge deck. `cost`
/// answers a cell's cost on a layer (BLOCKED where that layer is not there),
/// and `swap` whether the layers meet in a cell -- the end of a deck, where
/// it comes down to the ground. It starts on whichever of `a_on` is true, and
/// is there on reaching `b` on any layer of `b_on`.
#[allow(clippy::too_many_arguments)]
fn astar_layered(a: (i32, i32), a_on: [bool; 2], b: (i32, i32), b_on: [bool; 2], block: i32,
        allowed: &Fx<(i32, i32), u32>, cost: &dyn Fn(i32, i32, usize) -> u8,
        swap: &dyn Fn(i32, i32) -> bool, min_cost: f32, weight: f32, max_nodes: usize)
        -> (Vec<((i32, i32), usize)>, bool) {
    let per = (block * block) as usize;
    let slots = allowed.len();
    let mut g = vec![f32::INFINITY; slots * per * 2];
    let mut parent = vec![u32::MAX; slots * per * 2];
    let idx = |c: (i32, i32)| -> Option<u32> {
        let bk = (c.0.div_euclid(block), c.1.div_euclid(block));
        let s = *allowed.get(&bk)?;
        let lx = c.0.rem_euclid(block);
        let lz = c.1.rem_euclid(block);
        Some(s * per as u32 + (lz * block + lx) as u32)
    };
    let mut cell_of: Vec<(i32, i32)> = vec![(0, 0); slots * per];
    for (bk, s) in allowed {
        for lz in 0..block {
            for lx in 0..block {
                cell_of[*s as usize * per + (lz * block + lx) as usize] =
                    (bk.0 * block + lx, bk.1 * block + lz);
            }
        }
    }
    let h = |c: (i32, i32)| -> f32 {
        let dx = (c.0 - b.0).abs() as f32;
        let dz = (c.1 - b.1).abs() as f32;
        (dx.max(dz) + (std::f32::consts::SQRT_2 - 1.0) * dx.min(dz)) * min_cost * weight
    };
    let (Some(ia), Some(_)) = (idx(a), idx(b)) else { return (Vec::new(), false) };
    let mut open = BinaryHeap::new();
    let mut starts = Vec::new();
    for l in 0..2 {
        if a_on[l] {
            let n = ia * 2 + l as u32;
            g[n as usize] = 0.0;
            open.push(Open { f: h(a), node: n });
            starts.push(n);
        }
    }
    if starts.is_empty() {
        return (Vec::new(), false);
    }
    let mut best = starts[0];
    let mut best_h = h(a);
    let mut seen = 0usize;
    let mut reached = false;
    while let Some(Open { f, node }) = open.pop() {
        let l = (node & 1) as usize;
        let c = cell_of[(node >> 1) as usize];
        let gc = g[node as usize];
        if f - h(c) > gc + 1e-3 {
            continue; // stale
        }
        if c == b && b_on[l] {
            best = node;
            reached = true;
            break;
        }
        let hc = h(c);
        if hc < best_h {
            best_h = hc;
            best = node;
        }
        seen += 1;
        if seen > max_nodes {
            break;
        }
        // up onto the deck, or down off it, where it meets the ground
        if swap(c.0, c.1) && cost(c.0, c.1, 1 - l) != BLOCKED {
            let other = node ^ 1;
            let ng = gc + 0.01;
            if ng < g[other as usize] {
                g[other as usize] = ng;
                parent[other as usize] = node;
                open.push(Open { f: ng + hc, node: other });
            }
        }
        let here = cost(c.0, c.1, l).max(1) as f32;
        for &(dx, dz, len) in &DIRS {
            let nc = (c.0 + dx, c.1 + dz);
            let Some(ni) = idx(nc) else { continue };
            let cn = cost(nc.0, nc.1, l);
            if cn == BLOCKED {
                continue;
            }
            if dx != 0 && dz != 0
                && (cost(c.0 + dx, c.1, l) == BLOCKED || cost(c.0, c.1 + dz, l) == BLOCKED) {
                continue;
            }
            let nn = ni * 2 + l as u32;
            let ng = gc + len * 0.5 * (here + cn as f32);
            if ng < g[nn as usize] {
                g[nn as usize] = ng;
                parent[nn as usize] = node;
                open.push(Open { f: ng + h(nc), node: nn });
            }
        }
    }
    let mut out = Vec::new();
    let mut n = best;
    while n != u32::MAX {
        out.push((cell_of[(n >> 1) as usize], (n & 1) as usize));
        if starts.contains(&n) {
            break;
        }
        n = parent[n as usize];
    }
    out.reverse();
    (out, reached)
}

/// `smooth` for a route over two layers: a straight run stays on one layer,
/// and every change of layer is kept as a point of its own.
fn smooth_layered(cells: &[((i32, i32), usize)], cost: &dyn Fn(i32, i32, usize) -> u8)
        -> Vec<((i32, i32), usize)> {
    if cells.len() < 3 {
        return cells.to_vec();
    }
    let mut out = vec![cells[0]];
    let mut i = 0;
    while i < cells.len() - 1 {
        let (ci, l) = cells[i];
        let mut far = i + 1;
        let mut worst = cost(ci.0, ci.1, l);
        let lim = (i + 80).min(cells.len() - 1);
        for j in i + 1..=lim {
            if cells[j].1 != l {
                break;
            }
            let cj = cells[j].0;
            worst = worst.max(cost(cj.0, cj.1, l));
            let w = worst;
            if line_cells(ci, cj, |x, z| {
                let c = cost(x, z, l);
                c != BLOCKED && c <= w
            }) {
                far = j;
            }
        }
        out.push(cells[far]);
        i = far;
    }
    out
}

/// Every cell a straight line from `a` to `b` crosses (cell coordinates).
fn line_cells(a: (i32, i32), b: (i32, i32), mut f: impl FnMut(i32, i32) -> bool) -> bool {
    let (mut x, mut z) = a;
    let dx = (b.0 - a.0).abs();
    let dz = (b.1 - a.1).abs();
    let sx = if b.0 > a.0 { 1 } else { -1 };
    let sz = if b.1 > a.1 { 1 } else { -1 };
    let mut err = dx - dz;
    loop {
        if !f(x, z) {
            return false;
        }
        if x == b.0 && z == b.1 {
            return true;
        }
        let e2 = 2 * err;
        // both neighbours of a diagonal step, so a line cannot squeeze
        // between two blocked cells that meet at a corner
        if e2 > -dz && e2 < dx {
            if !f(x + sx, z) || !f(x, z + sz) {
                return false;
            }
        }
        if e2 > -dz {
            err -= dz;
            x += sx;
        }
        if e2 < dx {
            err += dx;
            z += sz;
        }
    }
}

/// Pull the string: from each kept point, on to the furthest later point it
/// can see without crossing anything dearer than the way it would skip.
fn smooth(cells: &[(i32, i32)], cost: &dyn Fn(i32, i32) -> u8) -> Vec<(i32, i32)> {
    if cells.len() < 3 {
        return cells.to_vec();
    }
    let mut out = vec![cells[0]];
    let mut i = 0;
    while i < cells.len() - 1 {
        let mut far = i + 1;
        let mut worst = cost(cells[i].0, cells[i].1);
        let lim = (i + 80).min(cells.len() - 1);
        for j in i + 1..=lim {
            worst = worst.max(cost(cells[j].0, cells[j].1));
            let w = worst;
            if line_cells(cells[i], cells[j], |x, z| {
                let c = cost(x, z);
                c != BLOCKED && c <= w
            }) {
                far = j;
            }
        }
        out.push(cells[far]);
        i = far;
    }
    out
}

/// A ground route from (ax, az) to (bx, bz) for `who`. Points in x, z; and
/// whether it reaches the goal (false: as near as it could get).
///
/// `ay` and `by` are the heights of the two ends, which say -- where a bridge
/// crosses -- whether each is on the deck or on the ground under it. The
/// points come back with their heights: the deck's top on a deck.
pub fn ground_route(who: usize, ax: f32, ay: f32, az: f32, bx: f32, by: f32, bz: f32)
        -> (Vec<[f32; 3]>, bool) {
    let who = who.min(1);
    // --- coarse: the corridor
    let ca = ((ax / COARSE).floor() as i32, (az / COARSE).floor() as i32);
    let cb = ((bx / COARSE).floor() as i32, (bz / COARSE).floor() as i32);
    let margin = 6 + ((ca.0 - cb.0).abs().max((ca.1 - cb.1).abs()) / 3).min(40);
    let lo = (ca.0.min(cb.0) - margin, ca.1.min(cb.1) - margin);
    let hi = (ca.0.max(cb.0) + margin, ca.1.max(cb.1) + margin);
    let mut ckeys = Vec::new();
    for j in lo.1.div_euclid(CTILE)..=hi.1.div_euclid(CTILE) {
        for i in lo.0.div_euclid(CTILE)..=hi.0.div_euclid(CTILE) {
            ckeys.push((i, j));
        }
    }
    let ctiles = coarse_tiles(&ckeys);
    let ccost = |x: i32, z: i32| -> u8 {
        if x < lo.0 || z < lo.1 || x > hi.0 || z > hi.1 {
            return BLOCKED;
        }
        let k = (x.div_euclid(CTILE), z.div_euclid(CTILE));
        match ctiles.get(&k) {
            Some(t) => t.cost[who][(z.rem_euclid(CTILE) * CTILE + x.rem_euclid(CTILE)) as usize],
            None => BLOCKED,
        }
    };
    // the coarse search's blocks are 8 coarse cells across
    let mut callowed: Fx<(i32, i32), u32> = Fx::default();
    for j in lo.1.div_euclid(8)..=hi.1.div_euclid(8) {
        for i in lo.0.div_euclid(8)..=hi.0.div_euclid(8) {
            let n = callowed.len() as u32;
            callowed.insert((i, j), n);
        }
    }
    let road_min: f32 = if who == WHEELS { 4.0 } else { 8.0 };
    // the start and the end are let in whatever their cell is
    let ccost2 = |x: i32, z: i32| -> u8 {
        if (x, z) == ca || (x, z) == cb { ccost(x, z).max(10) } else { ccost(x, z) }
    };
    let (coarse, _) = astar(ca, cb, 8, &callowed, &ccost2, road_min, 1.0, 400_000);
    // --- fine: inside the corridor round it, grown until it is found
    let fa = ((ax / FINE).floor() as i32, (az / FINE).floor() as i32);
    let fb = ((bx / FINE).floor() as i32, (bz / FINE).floor() as i32);
    let mut result: (Vec<((i32, i32), usize)>, bool) = (Vec::new(), false);
    let decks = decks_now();
    let g = Ground::now();
    // which layers an end of the route is on: by its height, under a deck
    let layers = |x: f32, y: f32, z: f32| -> [bool; 2] {
        match deck_near(&decks, x, z) {
            DeckAt::Up(top) if top.is_finite() => {
                if top - g.world_y(x, z) <= DECK_STEP {
                    [true, true]
                } else if y >= top - 1.0 {
                    [false, true]
                } else {
                    [true, false]
                }
            }
            _ => [true, false],
        }
    };
    let a_on = layers(ax, ay, az);
    let b_on = layers(bx, by, bz);
    let mut fcost_keep: Option<Fx<(i32, i32), Arc<Tile>>> = None;
    for grow in [2i32, 5] {
        let mut allowed: Fx<(i32, i32), u32> = Fx::default();
        let add = |c: (i32, i32), allowed: &mut Fx<(i32, i32), u32>| {
            for dj in -grow..=grow {
                for di in -grow..=grow {
                    let k = (c.0 + di, c.1 + dj);
                    if !allowed.contains_key(&k) {
                        let n = allowed.len() as u32;
                        allowed.insert(k, n);
                    }
                }
            }
        };
        if coarse.is_empty() {
            add(ca, &mut allowed);
            add(cb, &mut allowed);
        }
        for c in &coarse {
            add(*c, &mut allowed);
        }
        // the start and goal blocks are always in
        add((fa.0.div_euclid(SUB), fa.1.div_euclid(SUB)), &mut allowed);
        add((fb.0.div_euclid(SUB), fb.1.div_euclid(SUB)), &mut allowed);
        let mut tkeys: Vec<(i32, i32)> = allowed
            .keys()
            .map(|k| ((k.0 * SUB).div_euclid(TILE), (k.1 * SUB).div_euclid(TILE)))
            .collect();
        tkeys.sort();
        tkeys.dedup();
        let tiles = fine_tiles(&tkeys);
        let cell = |x: i32, z: i32| -> Option<(u8, u8)> {
            let k = (x.div_euclid(TILE), z.div_euclid(TILE));
            tiles.get(&k).map(|t| {
                let i = (z.rem_euclid(TILE) * TILE + x.rem_euclid(TILE)) as usize;
                (t.cost[who][i], t.class[who][i])
            })
        };
        let fcost = |x: i32, z: i32, l: usize| -> u8 {
            let Some((c, k)) = cell(x, z) else { return BLOCKED };
            let c = match (k, l) {
                (C_GROUND, 0) | (C_END, _) | (C_LOW, 1) | (C_HIGH, 0) => c,
                (C_HIGH, 1) => DECK_COST[who],
                _ => BLOCKED,
            };
            // wherever he is standing, and where he is going, he can be
            if c == BLOCKED && (((x, z) == fa && a_on[l]) || ((x, z) == fb && b_on[l])) {
                OPEN
            } else {
                c
            }
        };
        let swap = |x: i32, z: i32| -> bool { matches!(cell(x, z), Some((_, C_END))) };
        let r = astar_layered(fa, a_on, fb, b_on, SUB, &allowed, &fcost, &swap, road_min, 1.15,
            2_500_000);
        let done = r.1;
        result = (smooth_layered(&r.0, &fcost), r.1);
        fcost_keep = Some(tiles);
        if done {
            break;
        }
    }
    let _ = fcost_keep;
    let mut pts: Vec<[f32; 3]> = Vec::with_capacity(result.0.len());
    let mut last: Option<(i32, i32)> = None;
    for (c, l) in &result.0 {
        let x = (c.0 as f32 + 0.5) * FINE;
        let z = (c.1 as f32 + 0.5) * FINE;
        let ground = g.world_y(x, z);
        let y = match (l, deck_near(&decks, x, z)) {
            (1, DeckAt::Up(top)) if top.is_finite() => top.max(ground),
            _ => ground,
        };
        // a change of layer is the same cell twice: the higher of the two
        if last == Some(*c) {
            if let Some(p) = pts.last_mut() {
                p[1] = p[1].max(y);
            }
            continue;
        }
        last = Some(*c);
        pts.push([x, y, z]);
    }
    (pts, result.1)
}

/// An air route: round the threat circles (x, z, radius each) on a coarse
/// grid, then a height for each point that keeps `agl` over the ground ahead
/// of it and climbs no steeper than `climb` (rise over run) to do it.
pub fn air_route(ax: f32, az: f32, bx: f32, bz: f32, agl: f32, climb: f32,
        threats: &[f32]) -> Vec<[f32; 3]> {
    let g = Ground::land();
    const AC: f32 = 400.0;
    let ca = ((ax / AC).floor() as i32, (az / AC).floor() as i32);
    let cb = ((bx / AC).floor() as i32, (bz / AC).floor() as i32);
    let m = 12;
    let lo = (ca.0.min(cb.0) - m, ca.1.min(cb.1) - m);
    let hi = (ca.0.max(cb.0) + m, ca.1.max(cb.1) + m);
    let w = (hi.0 - lo.0 + 1) as usize;
    let hgt = (hi.1 - lo.1 + 1) as usize;
    // ground under each cell, and the cost of flying over it: dear in a
    // threat's reach (and dearer the deeper in), a little dearer over high
    // ground, which puts the route down the valleys where it can
    let cells: Vec<(f32, u8)> = (0..w * hgt).into_par_iter().map(|k| {
        let x = (lo.0 + (k % w) as i32) as f32 * AC + AC * 0.5;
        let z = (lo.1 + (k / w) as i32) as f32 * AC + AC * 0.5;
        let gy = g.world_y(x, z).max(g.sea(x, z));
        let mut c = 10.0f32;
        for t in threats.chunks_exact(3) {
            let d = ((x - t[0]).powi(2) + (z - t[1]).powi(2)).sqrt();
            if d < t[2] {
                c += 120.0 * (1.0 - d / t[2]) + 40.0;
            }
        }
        (gy, c.min(255.0) as u8)
    }).collect();
    let gmin = cells.iter().map(|c| c.0).fold(f32::INFINITY, f32::min);
    let cost_of: Vec<u8> = cells.iter().map(|c| {
        let lift = ((c.0 - gmin) / 300.0).clamp(0.0, 6.0);
        (c.1 as f32 + lift).min(255.0) as u8
    }).collect();
    let cost = |x: i32, z: i32| -> u8 {
        if x < lo.0 || z < lo.1 || x > hi.0 || z > hi.1 {
            return BLOCKED;
        }
        cost_of[((z - lo.1) as usize) * w + (x - lo.0) as usize]
    };
    let mut allowed: Fx<(i32, i32), u32> = Fx::default();
    for j in lo.1.div_euclid(8)..=hi.1.div_euclid(8) {
        for i in lo.0.div_euclid(8)..=hi.0.div_euclid(8) {
            let n = allowed.len() as u32;
            allowed.insert((i, j), n);
        }
    }
    let (path, _) = astar(ca, cb, 8, &allowed, &cost, 10.0, 1.0, 600_000);
    let path = smooth(&path, &cost);
    let mut flat: Vec<[f32; 2]> = vec![[ax, az]];
    for c in path.iter().skip(1) {
        flat.push([(c.0 as f32 + 0.5) * AC, (c.1 as f32 + 0.5) * AC]);
    }
    if flat.len() > 1 {
        flat.pop();
    }
    flat.push([bx, bz]);
    // resample every 250 m and lay the height profile along it
    let step = 250.0f32;
    let mut pts: Vec<[f32; 2]> = Vec::new();
    for s in 0..flat.len() - 1 {
        let (p, q) = (flat[s], flat[s + 1]);
        let len = ((q[0] - p[0]).powi(2) + (q[1] - p[1]).powi(2)).sqrt();
        let n = (len / step).ceil().max(1.0) as usize;
        for k in 0..n {
            let t = k as f32 / n as f32;
            pts.push([p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t]);
        }
    }
    pts.push(flat[flat.len() - 1]);
    // the highest ground within 300 m either side of the track at each point
    let floor: Vec<f32> = pts.par_iter().enumerate().map(|(k, p)| {
        let nb = if k + 1 < pts.len() { pts[k + 1] } else { *p };
        let (dx, dz) = (nb[0] - p[0], nb[1] - p[1]);
        let l = (dx * dx + dz * dz).sqrt().max(1e-3);
        let (sx, sz) = (-dz / l, dx / l);
        let mut top = f32::NEG_INFINITY;
        for off in [-300.0f32, -150.0, 0.0, 150.0, 300.0] {
            for a in [0.0f32, 0.5] {
                let x = p[0] + sx * off + dx * a;
                let z = p[1] + sz * off + dz * a;
                top = top.max(g.world_y(x, z).max(g.sea(x, z)));
            }
        }
        top + agl
    }).collect();
    let mut alt = floor.clone();
    // climb no steeper than `climb`: back from each ridge, so the climb
    // starts before it; and down no steeper either, after it
    for k in (0..alt.len().saturating_sub(1)).rev() {
        alt[k] = alt[k].max(alt[k + 1] - climb * step);
    }
    for k in 1..alt.len() {
        alt[k] = alt[k].max(alt[k - 1] - climb * step);
    }
    pts.iter().zip(alt).map(|(p, y)| [p[0], y, p[1]]).collect()
}

// ------------------------------------------------------------- the job queue

pub struct Done {
    pub id: i64,
    pub pts: Vec<[f32; 3]>,
    pub reached: bool,
    pub ms: f32,
}

static DONE: Mutex<Vec<Done>> = Mutex::new(Vec::new());

/// Find a ground route on the pool; collected later with `take`.
pub fn request_ground(id: i64, who: usize, ax: f32, ay: f32, az: f32, bx: f32, by: f32, bz: f32) {
    pool::routes().spawn(move || {
        let t0 = std::time::Instant::now();
        let (pts, reached) = ground_route(who, ax, ay, az, bx, by, bz);
        DONE.lock().unwrap().push(Done { id, pts, reached,
            ms: t0.elapsed().as_secs_f32() * 1000.0 });
    });
}

pub fn request_air(id: i64, ax: f32, az: f32, bx: f32, bz: f32, agl: f32, climb: f32,
        threats: Vec<f32>) {
    pool::routes().spawn(move || {
        let t0 = std::time::Instant::now();
        let pts = air_route(ax, az, bx, bz, agl, climb, &threats);
        DONE.lock().unwrap().push(Done { id, pts, reached: true,
            ms: t0.elapsed().as_secs_f32() * 1000.0 });
    });
}

pub fn take() -> Vec<Done> {
    std::mem::take(&mut *DONE.lock().unwrap())
}
