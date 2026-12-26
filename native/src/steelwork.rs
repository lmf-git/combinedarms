//! Steelwork in the game: `truss` has the bars, and this is what there is round them and
//! what they look like.
//!
//! `SteelFrame` makes one of these for whatever is built of bars (a tower crane), tells it
//! what goes off beside it, what is coming down on it and how long each tick was. The
//! ground, dug as it is, and every box of `Obstacles` it has from here, as the dead have
//! (`fallen`), so nothing has to be set up for it to fall on.
//!
//! All of it is drawn as boxes, in two batches, each written whole from here for as long
//! as it moves: what can be seen a long way off, and what is too thin to be. A bar is one
//! box, or two at an angle once it has buckled; and what is bolted to the bars (a deck, a
//! rail, a cab, a rung) goes with the three joints it was made fast to.

use crate::fallen::{from, this_tick, to, Lie};
use crate::limp::{v, Block, V};
use crate::solid;
use crate::truss::{own, Bar, Slab, Stem, Truss, FASTEST, GROUND};
use godot::classes::RenderingServer;
use godot::prelude::*;

/// What a sort of bar is told in: how much steel there is across it, in square metres; what
/// it takes to draw it out, and to buckle it, in newtons; how thick it is drawn (nought: not
/// at all, it is only there); whether it is a rope, and whether it is too thin to be drawn
/// from a long way off; and its colour.
const SORT: usize = 9;
/// What a thing drawn takes in a batch: three rows of four, and a colour.
const ROW: usize = 16;
/// The boxes about it are looked up again no oftener than this many ticks: beside a tower
/// coming down some of them change in every one.
const AGAIN: u32 = 10;
/// How long what comes down on it is watched before its speed is taken from where it was, in
/// seconds of the game's: places are single numbers, and with the clock slowed it moves by
/// less than one of them in a tick.
const WATCHED: f64 = 0.008;
/// The most blows told of in a tick, and how far apart they are to be two.
const BLOWS: usize = 8;
const APART: f64 = 1.6;

struct Sort {
    wide: f64,
    rope: bool,
    fine: bool,
    hue: [f32; 3],
}

/// Something bolted to it: the joints it goes with, how far apart the first two of them
/// were, and where on them it is, a box with its sides along `axes`.
struct Fitting {
    on: [usize; 3],
    made: f64,
    at: V,
    axes: [V; 3],
    hue: [f32; 3],
    fine: bool,
}

/// Something coming down on it, as it was when its speed was last taken, and is.
struct Coming {
    id: i64,
    tick: u64,
    since: f64,
    then: (V, [V; 3]),
    now: Block,
    going: V,
}

/// The frame of three joints: along the first two, up toward the third, and across.
fn frame_of(a: V, b: V, c: V) -> [V; 3] {
    let x = (b - a).unit(v(1.0, 0.0, 0.0));
    let z = x.cross(c - a).unit(x.cross(v(0.0, 1.0, 0.0)).unit(v(0.0, 0.0, 1.0)));
    [x, z.cross(x), z]
}

/// One thing drawn: its middle, its three sides as they lie, and its colour.
#[inline]
fn write(row: &mut [f32], at: V, x: V, y: V, z: V, hue: [f32; 3]) {
    row[..ROW].copy_from_slice(&[
        x.x as f32, y.x as f32, z.x as f32, at.x as f32, x.y as f32, y.y as f32, z.y as f32, at.y as f32, x.z as f32,
        y.z as f32, z.z as f32, at.z as f32, hue[0], hue[1], hue[2], 1.0,
    ]);
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct Steelwork {
    base: Base<RefCounted>,
    t: Truss,
    lie: Option<Lie>,
    /// Where what draws it stands: everything is drawn from there.
    origin: V,
    sorts: Vec<Sort>,
    /// Which sort each bar is, as it was built.
    of: Vec<usize>,
    /// Where each thing drawn is written: which batch, and how far into it.
    at_row: Vec<(usize, usize)>,
    fittings: Vec<Fitting>,
    rows: [PackedFloat32Array; 2],
    /// Where its joints were a tick ago, and are now; and which tick now is.
    then: Vec<V>,
    now: Vec<V>,
    tick: u64,
    /// The boxes that are its own.
    own: Vec<u32>,
    /// What was gathered of `Obstacles` is all there is within this, as of that many
    /// changes, and that many ticks ago.
    round: Option<(V, V, u32)>,
    since: u32,
    over: Vec<Coming>,
    /// What it came to rest on, as that stood then.
    rests: Vec<(u32, [f64; solid::STRIDE])>,
    blows: Vec<(V, f64, V, u32)>,
}

impl Steelwork {
    fn begin(&mut self) {
        let tick = this_tick();
        if tick != self.tick {
            self.tick = tick;
            self.then.clone_from(&self.now);
        }
    }

    fn mark(&mut self) {
        let o = self.origin;
        self.now.clear();
        self.now.extend((0..self.t.joints.len()).map(|k| self.t.shown(k) - o));
        // (what has been torn off since then was where it is)
        for k in self.then.len()..self.now.len() {
            self.then.push(self.now[k]);
        }
    }

    /// The boxes about it, looked up again if it has got to the edge of where they were
    /// looked up for, or if any of them has changed.
    fn look_round(&mut self) {
        let (lo, hi) = self.t.bounds();
        let fast = self.t.fastest();
        let near = 0.6 + fast * 0.02;
        let changes = solid::changes();
        self.since += 1;
        if let Some((a, z, n)) = self.round {
            let inside = lo.x - near > a.x && lo.y - near > a.y && lo.z - near > a.z && hi.x + near < z.x && hi.y + near < z.y
                && hi.z + near < z.z;
            if inside && (n == changes || self.since < AGAIN) {
                return;
            }
        }
        let m = 2.0 + fast * 0.12;
        let (a, z) = (v(lo.x - m, lo.y - m, lo.z - m), v(hi.x + m, hi.y + m, hi.z + m));
        self.round = Some((a, z, changes));
        self.since = 0;
        let mut out: Vec<Slab> = Vec::new();
        solid::each_in(Vector2::new(a.x as f32, a.z as f32), Vector2::new(z.x as f32, z.z as f32), |id, e| {
            let reach = e[3].hypot(e[5]);
            if e[1] > z.y || e[1] + e[4] < a.y || e[0] - reach > z.x || e[0] + reach < a.x || e[2] - reach > z.z
                || e[2] + reach < a.z || self.own.binary_search(&(id as u32)).is_ok()
            {
                return;
            }
            out.push(Slab {
                id: id as u32,
                at: v(e[0], e[1] + e[4] * 0.5, e[2]),
                half: v(e[3], e[4] * 0.5, e[5]),
                turn: (e[6], e[7]),
            });
        });
        self.t.stand_by(out);
    }

    /// What of `over` is about to meet it.
    fn come_down(&mut self, dt: f64) {
        let tick = this_tick();
        self.over.retain(|c| tick.saturating_sub(c.tick) < 3);
        self.t.blocks.clear();
        for c in &self.over {
            if self.meets(&c.now) {
                // as it was as this tick began: it goes along with the steps of it
                let mut b = c.now;
                b.at -= b.v * dt;
                self.t.blocks.push(b);
            }
        }
    }

    fn meets(&self, b: &Block) -> bool {
        let more = 1.5 + b.v.len() * 0.05;
        self.t.joints.iter().any(|j| b.near(j.x, more))
    }

    /// Of what it has come down on this tick, the hardest blows, no two in one place.
    fn tell(&mut self) {
        self.blows.clear();
        self.t.blows.sort_by(|a, b| b.fast.total_cmp(&a.fast));
        for b in &self.t.blows {
            if self.blows.len() < BLOWS && self.blows.iter().all(|o| (o.0 - b.at).len() > APART) {
                self.blows.push((b.at, b.fast, b.out, b.on));
            }
        }
    }

    fn row(&self, look: usize) -> (usize, usize) {
        self.at_row[look]
    }
}

#[godot_api]
impl Steelwork {
    /// Built: where what draws it stands; its joints, in the world, and what each weighs
    /// (nothing: set in concrete); its bars, each two joints and which sort it is; the
    /// sorts (`SORT` numbers each); the joints of each bay of it, which stay together; the
    /// four corners of a mast at each level of it, if it has one, and how far out of its
    /// middle the rest of it is held; and how many torn ends can be drawn.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn put_together(&mut self, origin: Vector3, joints: PackedVector3Array, kg: PackedFloat32Array, bars: PackedInt32Array,
            sorts: PackedFloat32Array, bays: Array<PackedInt32Array>, stem: PackedInt32Array, thick: f64, spare: i64) -> bool {
        let n = joints.len();
        let fits = |k: &[i32]| k.iter().all(|k| (*k as usize) < n);
        let ours: Vec<(&[i32], usize)> = bars.as_slice().chunks_exact(3).map(|b| (&b[..2], b[2] as usize)).collect();
        if n == 0 || kg.len() != n || !fits(stem.as_slice()) || ours.iter().any(|(b, k)| !fits(b) || (k + 1) * SORT > sorts.len()) {
            return false;
        }
        let at: Vec<(V, f64)> = joints.as_slice().iter().zip(kg.as_slice()).map(|(x, kg)| (from(*x), *kg as f64)).collect();
        self.sorts = sorts
            .as_slice()
            .chunks_exact(SORT)
            .map(|s| Sort { wide: s[3] as f64, rope: s[4] > 0.5, fine: s[5] > 0.5, hue: [s[6], s[7], s[8]] })
            .collect();
        let made = ours.iter().enumerate().map(|(i, (b, k))| {
            let s = &sorts.as_slice()[k * SORT..];
            let (a, b) = (b[0] as usize, b[1] as usize);
            let look = (s[3] > 0.0).then_some(i);
            let mut bar = Bar::new(a, b, (at[a].0 - at[b].0).len(), look).of(s[0] as f64, s[1] as f64, s[2] as f64);
            bar.rope = self.sorts[*k].rope;
            bar
        });
        let made: Vec<Bar> = made.collect();
        self.of = ours.iter().map(|(_, k)| *k).collect();
        let bays = bays.iter_shared().map(|b| b.as_slice().iter().map(|k| (*k as usize).min(n - 1)).collect()).collect();
        let stem = Stem::new(stem.as_slice().chunks_exact(4).map(|c| [c[0], c[1], c[2], c[3]].map(|k| k as usize)).collect(), thick);
        let spare = spare.max(0) as usize;
        // a bar has room for the two halves of it; a torn end is only ever one
        let mut n = [0usize; 2];
        self.at_row = (0..made.len() + spare)
            .map(|k| {
                let (batch, takes) = if k < made.len() { (self.sorts[self.of[k]].fine as usize, 2) } else { (1, 1) };
                let at = n[batch];
                n[batch] += takes * ROW;
                (batch, at)
            })
            .collect();
        for (r, n) in self.rows.iter_mut().zip(n) {
            r.clear();
            r.resize(n);
        }
        self.origin = from(origin);
        self.t = Truss::new(&at, made, bays, stem, self.of.len(), spare);
        self.t.hang();
        self.fittings.clear();
        self.then.clear();
        self.tick = this_tick();
        self.mark();
        true
    }

    /// What is bolted to it as it stands: three joints for each to go with, its middle in
    /// the world and its size, its colour, and whether it is too small to be drawn from a
    /// long way off. Their sides are along `way`, which is the way it was built.
    #[func]
    fn fit(&mut self, way: Basis, on: PackedInt32Array, at: PackedVector3Array, hues: PackedColorArray, fine: PackedByteArray) {
        let side = [way.col_a(), way.col_b(), way.col_c()].map(from);
        for (k, (on, at)) in on.as_slice().chunks_exact(3).zip(at.as_slice().chunks_exact(2)).enumerate() {
            let on = [on[0] as usize, on[1] as usize, on[2] as usize];
            let (Some(hue), Some(fine)) = (hues.get(k), fine.get(k)) else { return };
            if on.iter().any(|j| *j >= self.t.joints.len()) {
                continue;
            }
            let [a, b, c] = on.map(|j| self.t.joints[j].x);
            let f = frame_of(a, b, c);
            let to = |d: V| v(d.dot(f[0]), d.dot(f[1]), d.dot(f[2]));
            let size = from(at[1]);
            self.fittings.push(Fitting {
                on,
                made: (b - a).len(),
                at: to(from(at[0]) - a),
                axes: [to(side[0] * size.x), to(side[1] * size.y), to(side[2] * size.z)],
                hue: [hue.r, hue.g, hue.b],
                fine: fine != 0,
            });
            let r = &mut self.rows[(fine != 0) as usize];
            let n = r.len() + ROW;
            r.resize(n);
        }
    }

    /// How many things there are in each of the two batches.
    #[func]
    fn drawn(&self) -> PackedInt32Array {
        PackedInt32Array::from([(self.rows[0].len() / ROW) as i32, (self.rows[1].len() / ROW) as i32])
    }

    /// The boxes that are its own, which it does not lie on.
    #[func]
    fn but_for(&mut self, ids: PackedInt32Array) {
        self.own = ids.as_slice().iter().map(|k| *k as u32).collect();
        self.own.sort_unstable();
        self.round = None;
    }

    // ----------------------------------------------------------- done to it

    /// Something has gone off at `at` (`Truss::burst`): how many bars of it that cut, or -1
    /// for nothing of it being within `r`.
    #[func]
    fn burst(&mut self, at: Vector3, r: f64, cuts: f64, throw: f64) -> i64 {
        self.begin();
        let n = self.t.burst(from(at), r, cuts, throw);
        self.mark();
        n.map_or(-1, |n| n as i64)
    }

    /// What of it is set in concrete lower than `below` is so no more.
    #[func]
    fn let_go(&mut self, below: f64, kg: f64) {
        self.t.let_go(below, kg.max(1.0));
        self.wake();
    }

    /// All of it over `y` is set going, the higher the more, and at `top` as fast as `by`.
    #[func]
    fn shove(&mut self, y: f64, top: f64, by: Vector3) {
        self.t.shove(y, top, from(by));
    }

    /// Something else has changed that it stands or lies on: it is looked at again.
    #[func]
    fn wake(&mut self) {
        self.lie = None;
        self.round = None;
        self.t.wake();
    }

    /// Something is falling by it: number `id` of what is, at `place` now, and as much of it
    /// as is left a box about `mid` of that and `half` as big; `dt` after it was last told
    /// of. Whether that is about to meet it.
    #[func]
    fn coming(&mut self, id: i64, place: Transform3D, mid: Vector3, half: Vector3, dt: f64) -> bool {
        let on = from(place.origin);
        let axes = [place.basis.col_a(), place.basis.col_b(), place.basis.col_c()].map(|a| from(a).unit(v(1.0, 0.0, 0.0)));
        let off = axes[0] * mid.x as f64 + axes[1] * mid.y as f64 + axes[2] * mid.z as f64;
        let tick = this_tick();
        let k = self.over.iter().position(|c| c.id == id).unwrap_or_else(|| {
            let now = Block { id: id as u32, at: on + off, axes, half: from(half), v: V::ZERO, w: V::ZERO, gives: false };
            self.over.push(Coming { id, tick, since: 0.0, then: (on, axes), now, going: V::ZERO });
            self.over.len() - 1
        });
        let c = &mut self.over[k];
        c.tick = tick;
        c.since += dt;
        if c.since >= WATCHED {
            // (how fast the whole of it goes: what is left of it is another box when its
            // lowest storey has burst, and has not moved for that)
            let per = 1.0 / c.since;
            c.going = ((on - c.then.0) * per).held(FASTEST);
            c.now.w = (0..3).fold(V::ZERO, |s, k| s + c.then.1[k].cross(axes[k])) * (0.5 * per);
            c.then = (on, axes);
            c.since = 0.0;
        }
        (c.now.at, c.now.axes, c.now.half) = (on + off, axes, from(half));
        c.now.v = (c.going + c.now.w.cross(off)).held(FASTEST);
        let b = c.now;
        let met = self.meets(&b);
        if met && !self.t.awake {
            self.wake();
        }
        met
    }

    // ----------------------------------------------------------- as it goes

    /// `dt` of the game's time goes by. Is it still moving?
    #[func]
    fn step(&mut self, dt: f64) -> bool {
        self.begin();
        self.blows.clear();
        if !self.t.awake {
            return false;
        }
        self.come_down(dt);
        self.look_round();
        if self.lie.as_ref().is_none_or(|l| l.is_old()) {
            self.lie = Some(Lie::new(self.origin.y + 3.0));
            self.t.forget_ground();
        }
        let on = match &mut self.lie {
            Some(lie) => self.t.go_on(dt, lie),
            None => false,
        };
        self.tell();
        self.mark();
        if !on {
            self.rests = self.t.rests_on().into_iter().filter_map(|id| Some((id, solid::stands_as(id)?))).collect();
        }
        on
    }

    /// Is all of what it came to rest on still there, and where it was?
    #[func]
    fn is_held(&self) -> bool {
        self.rests.iter().all(|(id, e)| solid::stands_as(*id).is_some_and(|now| now == *e))
    }

    #[func]
    fn is_awake(&self) -> bool {
        self.t.awake
    }

    #[func]
    fn fastest(&self) -> f64 {
        self.t.fastest()
    }

    /// Everything of it between two corners.
    #[func]
    fn bounds(&self) -> Aabb {
        let (lo, hi) = self.t.bounds();
        Aabb { position: to(lo), size: to(hi - lo) }
    }

    /// What it came down on this tick, the hardest first: [where and which way that sent it
    /// back, two for each; how fast; and which box, -1 for the ground].
    #[func]
    fn blows(&self) -> VarArray {
        let at: PackedVector3Array = self.blows.iter().flat_map(|b| [to(b.0), to(b.2)]).collect();
        let fast: PackedFloat32Array = self.blows.iter().map(|b| b.1 as f32).collect();
        let on: PackedInt32Array = self.blows.iter().map(|b| if b.3 == GROUND { -1 } else { b.3 as i32 }).collect();
        varray![&at, &fast, &on]
    }

    /// How hard whatever of it is on the move within `r` of the line from `a` to `b` meets
    /// something going at `going` there: nought for nothing.
    #[func]
    fn met(&self, a: Vector3, b: Vector3, r: f64, going: Vector3) -> f64 {
        self.t.met(from(a), from(b), r, from(going))
    }

    /// How far each of its bays has gone from where it was built.
    #[func]
    fn moved(&self) -> PackedFloat32Array {
        (0..self.t.bays()).map(|k| self.t.bay(k).1 as f32).collect()
    }

    /// The bays of it that have gone further than `least`, each as a box to put in the way
    /// of whoever walks there: which it is, the middle of its foot, half its length, how
    /// high it is, half its breadth, and which way it lies.
    #[func]
    fn lying(&self, least: f64) -> PackedFloat32Array {
        let mut out = PackedFloat32Array::new();
        for k in 0..self.t.bays() {
            let (mid, moved, on) = self.t.bay(k);
            if moved < least || on.len() < 4 {
                continue;
            }
            let half = on.len() / 2;
            let end = |j: &[usize]| j.iter().fold(V::ZERO, |s, k| s + self.t.joints[*k].x) * (1.0 / j.len() as f64);
            let mut d = end(&on[half..]) - end(&on[..half]);
            d.y = 0.0;
            // (one standing on its end has no way it lies: by its side then)
            if d.len() < 0.8 {
                d = self.t.joints[on[1]].x - self.t.joints[on[0]].x;
                d.y = 0.0;
            }
            let x = d.unit(v(1.0, 0.0, 0.0));
            let z = v(-x.z, 0.0, x.x);
            let (mut lo, mut hi) = (v(1e9, 1e9, 1e9), v(-1e9, -1e9, -1e9));
            for j in on {
                let r = self.t.joints[*j].x - mid;
                let q = v(r.dot(x), r.y, r.dot(z));
                lo = v(lo.x.min(q.x), lo.y.min(q.y), lo.z.min(q.z));
                hi = v(hi.x.max(q.x), hi.y.max(q.y), hi.z.max(q.z));
            }
            let c = (lo + hi) * 0.5;
            let at = to(mid + x * c.x + z * c.z + v(0.0, lo.y - 0.05, 0.0));
            let half = (hi - lo) * 0.5;
            out.extend([k as f32, at.x, at.y, at.z, half.x.max(0.1) as f32, (half.y * 2.0 + 0.1) as f32, half.z.max(0.1) as f32,
                (-x.z).atan2(x.x) as f32]);
        }
        out
    }

    /// All of it written into its two batches, `share` of a tick having gone by since the
    /// last one.
    #[func]
    fn draw(&mut self, far: Rid, fine: Rid, share: f64) {
        let share = if this_tick() == self.tick { share.clamp(0.0, 1.0) } else { 1.0 };
        let at: Vec<V> = self.then.iter().zip(&self.now).map(|(a, b)| *a + (*b - *a) * share).collect();
        let mut rows = std::mem::take(&mut self.rows);
        {
            let [r0, r1] = &mut rows;
            let into = [r0.as_mut_slice(), r1.as_mut_slice()];
            into[0].fill(0.0);
            into[1].fill(0.0);
            for b in self.t.bars.iter().filter(|b| !b.gone) {
                let Some(look) = b.look else { continue };
                let (batch, k) = self.row(look);
                let s = &self.sorts[self.of[b.like]];
                let (p, q) = (at[b.a], at[b.b]);
                let x = (q - p).unit(v(1.0, 0.0, 0.0));
                let z = x.cross(if x.y.abs() < 0.9 { v(0.0, 1.0, 0.0) } else { v(1.0, 0.0, 0.0) }).unit(v(0.0, 0.0, 1.0));
                let y = z.cross(x);
                // no two of them quite the same colour
                let shade = 0.90 + 0.14 * own(b.like) as f32;
                let hue = s.hue.map(|c| c * shade);
                let bent = b.bent();
                if s.rope || bent < 5e-4 || look >= self.of.len() {
                    write(&mut into[batch][k..], (p + q) * 0.5, q - p, y * s.wide, z * s.wide, hue);
                    continue;
                }
                // buckled in the middle, to one of its sides, and each half as long as it was
                let out = b.whole * 0.5 * (1.0 - (1.0 - bent) * (1.0 - bent)).sqrt();
                let side = [y, z, -y, -z][look.wrapping_mul(7) % 11 % 4];
                let m = (p + q) * 0.5 + side * out;
                for (n, (p, q)) in [(p, m), (m, q)].into_iter().enumerate() {
                    let x = (q - p).unit(x);
                    let z = x.cross(y + z * 0.3).unit(z);
                    write(&mut into[batch][k + n * ROW..], (p + q) * 0.5, q - p, z.cross(x) * s.wide, z * s.wide, hue);
                }
            }
            let mut n = self.at_row.iter().enumerate().fold([0usize; 2], |mut n, (k, (batch, _))| {
                n[*batch] += if k < self.of.len() { 2 * ROW } else { ROW };
                n
            });
            for f in &self.fittings {
                let batch = f.fine as usize;
                let [a, b, c] = f.on.map(|j| at[j]);
                let g = frame_of(a, b, c);
                // drawn out or pressed together with what it is on
                let s = ((b - a).len() / f.made.max(1e-6)).clamp(0.35, 1.04);
                let turn = |d: V| g[0] * (d.x * s) + g[1] * d.y + g[2] * d.z;
                write(&mut into[batch][n[batch]..], a + turn(f.at), turn(f.axes[0]), turn(f.axes[1]), turn(f.axes[2]), f.hue);
                n[batch] += ROW;
            }
        }
        let mut server = RenderingServer::singleton();
        for (rid, rows) in [far, fine].into_iter().zip(&rows) {
            if rid.is_valid() && !rows.is_empty() {
                server.multimesh_set_buffer(rid, rows);
            }
        }
        self.rows = rows;
    }
}
