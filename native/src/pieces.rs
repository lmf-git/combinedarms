//! A street fight's route grids (`CqbMatch`): which cells a man can stand in, which
//! piece of open ground each is in, and the picture of it for the map in the
//! corner of the screen.
//!
//! All of it is wanted again each time a wall comes down. A patch of cells round
//! one has several hundred boxes standing in it, a bay of wall each, and every
//! cell under each of them asked how high the ground is there; the pieces and the
//! picture look at all seventeen thousand cells there are. In script the first was
//! eight milliseconds a patch and the rest ten at the end of every marking.

use crate::{decks, dips, solid};
use crate::world::Ground;
use godot::prelude::{Vector2, Vector3};
use std::collections::HashSet;

/// Which connected piece of open ground each cell of an `n` by `n` grid is in,
/// numbered as they are come to, and -1 for solid. `open` is 1 for a cell that
/// is open. Cells join by their sides.
pub fn pieces(open: &[u8], n: usize) -> Vec<i32> {
    let all = n * n;
    let mut piece = vec![-1; all];
    if open.len() < all {
        return piece;
    }
    let mut label = 0;
    let mut to_do: Vec<usize> = Vec::new();
    for start in 0..all {
        if open[start] == 0 || piece[start] >= 0 {
            continue;
        }
        piece[start] = label;
        to_do.push(start);
        while let Some(c) = to_do.pop() {
            let i = c % n;
            let beside = [
                (i + 1 < n).then(|| c + 1),
                (i > 0).then(|| c - 1),
                (c + n < all).then(|| c + n),
                (c >= n).then(|| c - n),
            ];
            for q in beside.into_iter().flatten() {
                if open[q] != 0 && piece[q] < 0 {
                    piece[q] = label;
                    to_do.push(q);
                }
            }
        }
        label += 1;
    }
    piece
}

/// The grid as a picture, four bytes a cell: `solid` or `street`.
pub fn picture(open: &[u8], solid: [u8; 4], street: [u8; 4]) -> Vec<u8> {
    open.iter().flat_map(|o| if *o == 0 { solid } else { street }).collect()
}

/// What a cell of the men's grid is: shut, open, or open with something shut
/// beside it. Hugging a wall is how a man gets hung up on its corner, so the open
/// middle of an alley is made cheaper to walk than its edges.
const SHUT: u8 = 0;
const OPEN: u8 = 1;
const TIGHT: u8 = 2;

/// Half as wide as a man is to his routes (`CqbMatch.BODY_PAD`), how far over his
/// boots he is stopped by something, and how much of a kerb does not.
const PAD: f64 = 0.36;
const TALL: f64 = 1.85;
const KERB: f64 = 0.02;
/// From above a step up to the top of his head: what a bridge's deck has to clear.
const UNDER_DECK: (f64, f64) = (0.7, 1.75);

/// Where a grid lies: its low corner, how wide a cell is, and how many there are
/// each way.
pub struct Grid {
    pub corner: Vector2,
    pub cell: f64,
    pub n: i32,
}

impl Grid {
    fn middle(&self, i: i32, j: i32) -> (f64, f64) {
        (self.corner.x as f64 + (i as f64 + 0.5) * self.cell, self.corner.y as f64 + (j as f64 + 0.5) * self.cell)
    }

    fn cell_of(&self, v: f64, corner: f32) -> i32 {
        ((v - corner as f64) / self.cell).floor() as i32
    }
}

/// Does the line `arm` either way from `p` along `d` touch a box `half` its size
/// about nothing?
fn crosses(p: [f64; 2], d: [f64; 2], half: [f64; 2], arm: f64) -> bool {
    let (mut t0, mut t1) = (-arm, arm);
    for k in 0..2 {
        if d[k].abs() < 1e-6 {
            if p[k].abs() > half[k] {
                return false;
            }
            continue;
        }
        let (a, b) = ((-half[k] - p[k]) / d[k], (half[k] - p[k]) / d[k]);
        t0 = t0.max(a.min(b));
        t1 = t1.min(a.max(b));
        if t0 > t1 {
            return false;
        }
    }
    true
}

/// The men's grid over cells `lo` to `hi` as it is now, from the footprints of what
/// stands there: the cells that are not what `was` says, each with what it is.
/// `doors` are the boxes of doors, shut ones too, which he opens as he comes to them.
///
/// Each cell was asked about its middle only, so a garden wall or a fence -- forty
/// centimetres through, lying between two middles two metres apart -- was on
/// neither, and the route went straight through it: the men walked into it and
/// stood there. A cell is shut if any structure that would stop a man there, padded
/// by his width, crosses the cross through its middle: the two lines along which a
/// route leaves it.
pub fn men(g: &Grid, lo: [i32; 2], hi: [i32; 2], was: &[u8], doors: &[i32]) -> Vec<i32> {
    let n = g.n;
    let mut out = Vec::new();
    if n < 1 || was.len() != (n * n) as usize || (0..2).any(|k| lo[k] < 0 || hi[k] >= n || lo[k] > hi[k]) {
        return out;
    }
    let across = hi[0] - lo[0] + 1;
    let at = |i: i32, j: i32| ((j - lo[1]) * across + i - lo[0]) as usize;
    let mut shut = vec![false; at(hi[0], hi[1]) + 1];
    // how high the ground is in the middle of each, found once, if anything asks
    let mut high = vec![f64::NAN; shut.len()];
    let ground = Ground::now();
    let mut height = |k: usize, x: f64, z: f64| {
        if high[k].is_nan() {
            high[k] = ground.height(x as f32, z as f32) + dips::dip(x, z);
        }
        high[k]
    };
    // With the pad, a wall anywhere on the line between two cells' middles is under
    // one cross or the other.
    let arm = g.cell * 0.5 - PAD;
    let edge = |k: [i32; 2], by: f64| {
        Vector2::new(
            (g.corner.x as f64 + k[0] as f64 * g.cell + by) as f32,
            (g.corner.y as f64 + k[1] as f64 * g.cell + by) as f32,
        )
    };
    let (from, to) = (edge(lo, -PAD - g.cell), edge([hi[0] + 1, hi[1] + 1], PAD + g.cell));
    let doors: HashSet<i32> = doors.iter().copied().collect();
    solid::each_in(from, to, |id, [x, foot, z, hx, tall, hz, c, s]| {
        if doors.contains(&id) {
            return;
        }
        let half = [hx + PAD, hz + PAD];
        let reach = (hx * hx + hz * hz).sqrt() + PAD + arm;
        for j in g.cell_of(z - reach, g.corner.y).max(lo[1])..=g.cell_of(z + reach, g.corner.y).min(hi[1]) {
            for i in g.cell_of(x - reach, g.corner.x).max(lo[0])..=g.cell_of(x + reach, g.corner.x).min(hi[0]) {
                let k = at(i, j);
                if shut[k] {
                    continue;
                }
                let (cx, cz) = g.middle(i, j);
                // the cross in the box's own frame, where the world's x is (c, -s)
                // and its z is (s, c)
                let (dx, dz) = (cx - x, cz - z);
                let p = [dx * c + dz * s, -dx * s + dz * c];
                if !crosses(p, [c, -s], half, arm) && !crosses(p, [s, c], half, arm) {
                    continue;
                }
                // What stops a man standing here, as `Obstacles.blocks` has it: not a
                // floor he walks under, not a kerb under his boots.
                let up = height(k, cx, cz) - foot;
                shut[k] = up >= -TALL && up < tall - KERB;
            }
        }
    });
    // Under a bridge's deck where it is too low to walk under and too high to step
    // onto -- where it comes down to the bank at its ends. The deck is not one of
    // the boxes, so men were routed into the girder there.
    if decks::near(from, to) {
        for j in lo[1]..=hi[1] {
            for i in lo[0]..=hi[0] {
                let k = at(i, j);
                if !shut[k] {
                    let (x, z) = g.middle(i, j);
                    let p = Vector3::new(x as f32, height(k, x, z) as f32, z as f32);
                    shut[k] = decks::overlaps(p, PAD + arm, UNDER_DECK.0, UNDER_DECK.1);
                }
            }
        }
    }
    let solid = |i: i32, j: i32| {
        if (lo[0]..=hi[0]).contains(&i) && (lo[1]..=hi[1]).contains(&j) {
            shut[at(i, j)]
        } else {
            (0..n).contains(&i) && (0..n).contains(&j) && was[(j * n + i) as usize] == SHUT
        }
    };
    for j in (lo[1] - 1).max(0)..=(hi[1] + 1).min(n - 1) {
        for i in (lo[0] - 1).max(0)..=(hi[0] + 1).min(n - 1) {
            let now = if solid(i, j) {
                SHUT
            } else if solid(i - 1, j) || solid(i + 1, j) || solid(i, j - 1) || solid(i, j + 1) {
                TIGHT
            } else {
                OPEN
            };
            if was[(j * n + i) as usize] != now {
                out.extend([j * n + i, now as i32]);
            }
        }
    }
    out
}

/// How far over the ground a man's chest is behind something, on one knee, and the
/// barrel of a man who is standing to shoot.
const KNEELING: f32 = 1.1;
const SHOOTING: f32 = 1.5;
/// How far either side of the middle of a cell he may come to rest.
const ABOUT: f32 = 0.6;

/// What a place is wanted for.
pub struct Wanted<'a> {
    /// Where he is.
    pub from: Vector3,
    /// Who it is about: the eye he wants to be out of the way of, or what he wants
    /// to hit.
    pub mark: Vector3,
    /// Out of the way of it, down behind something; or with a clear way to it.
    pub hidden: bool,
    /// The others who can see him, that he is to be out of the way of as well.
    pub others: &'a [Vector3],
    /// No nearer the mark than this, and no further from it.
    pub apart: (f32, f32),
    /// The piece of open ground it has to be in, or any if below nought.
    pub piece: i32,
}

/// Places that will do, as cells: a ring round `home` at a time, from the first of
/// `rings` to the last, those with the least way to go first in each, and no more than
/// `most` of them. `piece` is which piece of open ground each cell is in.
///
/// What is not a box -- smoke, a bridge's deck -- is for the caller to say.
pub fn places(g: &Grid, piece: &[i32], home: [i32; 2], rings: (i32, i32), w: &Wanted, most: usize) -> Vec<i32> {
    let mut out = Vec::new();
    if g.n < 1 || piece.len() != (g.n * g.n) as usize {
        return out;
    }
    let ground = Ground::now();
    let field = solid::look();
    let will_do = |p: Vector3| {
        if !w.hidden {
            return field.clear(p + Vector3::new(0.0, SHOOTING, 0.0), w.mark);
        }
        let about = [(0.0, 0.0), (ABOUT, 0.0), (-ABOUT, 0.0), (0.0, ABOUT), (0.0, -ABOUT)];
        std::iter::once(&w.mark).chain(w.others).all(|eye| {
            about.iter().all(|(x, z)| field.stopped(p + Vector3::new(*x, KNEELING, *z), *eye))
        }) && w.others.iter().all(|eye| eye.distance_to(p) >= 5.0)
    };
    let mut ring: Vec<(f32, i32, Vector3)> = Vec::new();
    for r in rings.0.max(0)..=rings.1 {
        ring.clear();
        for dj in -r..=r {
            // (the whole of its first and last rows, and the ends of the rest)
            let step = if dj.abs() == r || r == 0 { 1 } else { 2 * r };
            for di in (-r..=r).step_by(step as usize) {
                let (i, j) = (home[0] + di, home[1] + dj);
                if !(0..g.n).contains(&i) || !(0..g.n).contains(&j) {
                    continue;
                }
                let cell = j * g.n + i;
                let here = piece[cell as usize];
                if here < 0 || (w.piece >= 0 && here != w.piece) {
                    continue;
                }
                let (x, z) = g.middle(i, j);
                let y = ground.height(x as f32, z as f32) + dips::dip(x, z);
                let p = Vector3::new(x as f32, y as f32, z as f32);
                let apart = p.distance_to(w.mark);
                if apart >= w.apart.0 && apart <= w.apart.1 {
                    ring.push((p.distance_to(w.from) + apart * 0.05, cell, p));
                }
            }
        }
        ring.sort_unstable_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
        for (_, cell, p) in &ring {
            if will_do(*p) {
                out.push(*cell);
                if out.len() >= most {
                    return out;
                }
            }
        }
    }
    out
}
