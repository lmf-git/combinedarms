//! Steelwork: bars pinned to one another at their ends. It stands for as long as what is
//! left of it can hold itself up, and cut through somewhere, or struck, it bends, buckles,
//! tears, and comes down as a frame does and not as a heap of sticks.
//!
//! A tower crane came down as a hundred straight bars, each cut out of it where it was and
//! let fall on its own. What makes a crane falling look like one is that it holds
//! together: the mast folds where it was hit, and what is over that goes round it in one
//! piece, forty metres of jib with it, till the end of that meets the street and folds in
//! its turn.
//!
//! Every joint is a weight at a point and every bar a length to be kept. Each step is very
//! short (`H`), and in it every bar is put right once ("Small Steps in Physics
//! Simulation": Macklin and others, 2019), as far as it gives under what it carries
//! ("XPBD": Macklin, Müller and Chentanez, 2016). With steps this short that is as stiff
//! as steel is, and nothing has to be gone over twenty times. What makes it steel is that
//! a bar pushes or pulls only so hard. Past that it gives, and stays as it has given:
//! drawn out a little way and then torn; or buckled, after which a third of the push will
//! go on folding it, as with any strut, so that where one leg has gone the others follow.
//!
//! The bars are put right in the same order every time. Gone through there and back by
//! turns, as I had it first, each comes out a little differently from the last, and a
//! crane that stood still trembled for ever.
//!
//! Like `limp` it takes its own steps, as many as the game's clock has gone on by, and
//! knows nothing of the game or the engine: that is `steelwork`. Nothing in it is left to
//! chance, so that it comes down the same way on every machine that starts it the same.

use crate::limp::{v, Block, Ground, GRID, V};

/// How long a step is, in seconds of the game's time.
pub const H: f64 = 1.0 / 1440.0;
const G: f64 = 9.81;
/// What the air takes of how fast it goes, a second; and of what hangs on a rope, which
/// would swing for a minute.
const AIR: f64 = 0.03;
const AIR_ON_A_ROPE: f64 = 0.5;
/// And what is lost whatever its speed, metres a second a second, once nothing has torn or
/// struck anything for as long as the first of those, and all of it by the second: half a
/// jib hanging by its last bars, which grate as they turn, is not a pendulum. (Not from the
/// first: a mast with two of its legs cut goes over so slowly to begin with that that held
/// it up.)
const GRATES: f64 = 0.6;
const GRATES_FROM: (f64, f64) = (2.5, 6.0);
/// How soon a torn end stops swinging about the joint it is still riveted to, a second.
const RIVETED: f64 = 6.0;
/// How much of how fast a bar is getting longer or shorter is lost, a step.
const RINGS: f64 = 0.06;
/// How soon a bay that is being twisted out of shape stops, in seconds: as it was built, and
/// once it has been bent, which takes most of it up. Neither, once more than this much of
/// what holds it together has gone.
const STIFF: f64 = 0.30;
const FOLDED: f64 = 0.10;
const APART: f64 = 0.35;
/// How much of what it takes to buckle a bar it takes to go on with that, and to draw one
/// that has buckled out again.
const ONCE_BENT: f64 = 0.30;
const DRAWN_OUT: f64 = 0.40;
/// How far a bar can be drawn out before it tears, and how short it can be folded.
const TEARS: f64 = 1.07;
const FOLDS: f64 = 0.42;
/// How rough it is on what it lies on; how thick it is about its joints; and how fast it is
/// brought out of something it has got into, metres a second.
const GRIP: f64 = 0.55;
const THICK: f64 = 0.10;
const OUT: f64 = 1.2;
/// Nothing of it goes faster than this.
pub const FASTEST: f64 = 65.0;
/// It has come to rest when no joint has gone faster than this for as long as that.
const STILL: f64 = 0.06;
const STILL_FOR: f64 = 0.5;
/// Or when none has got further than this from where it was, for so long: what it lies on may
/// push a joint out by a millimetre that a bar pulls back in, and that goes on for ever.
const STAYS: f64 = 0.025;
const STAYS_FOR: f64 = 1.5;
/// The ground is asked for at squares this many times `GRID` across.
const COARSE: i32 = 4;
/// The side of the squares what stands about is filed by.
const SQUARE: f64 = 3.0;
/// How hard it has to come down on something for that to be told, metres a second; and how
/// long before the same place on it tells of another, and how far from there. (Drawn against
/// what it lies on by a bar that is too short for it, it is put back a few millimetres every
/// step, and that is no blow, though it is as fast as one.)
const TOLD: f64 = 4.0;
const TOLD_AGAIN: f64 = 0.4;
const TOLD_FROM: f64 = 0.3;
const NOWHERE: V = V { x: 1e9, y: 1e9, z: 1e9 };

#[derive(Clone, Copy, Debug)]
pub struct Joint {
    pub x: V,
    pub v: V,
    was: V,
    /// One over what it weighs, with its share of what it holds: nought, and it is set in
    /// concrete, or in a wall.
    pub w: f64,
    /// Where it was put.
    pub made: V,
    /// What the air takes of how fast it goes, a second.
    air: f64,
    /// When it last told of a blow, in steps, and where.
    told: u64,
    told_at: V,
    /// It is of the mast (`Stem`), or next to it, and does not meet it.
    of_stem: bool,
}

#[derive(Clone, Copy, Debug)]
pub struct Bar {
    pub a: usize,
    pub b: usize,
    /// How long it was made, and how long it is for good now.
    pub whole: f64,
    pub len: f64,
    /// What it takes to draw it out, and to buckle it: newtons.
    pub pull: f64,
    pub push: f64,
    /// How far it gives before that, in metres, for a newton times a step's square.
    pub soft: f64,
    /// It only pulls.
    pub rope: bool,
    /// How much of it has been shot away.
    pub worn: f64,
    pub gone: bool,
    /// Which of the things drawn it is (none, for what only props up a torn end), and which
    /// of them it was cut from.
    pub look: Option<usize>,
    pub like: usize,
}

impl Bar {
    pub fn new(a: usize, b: usize, whole: f64, look: Option<usize>) -> Bar {
        Bar {
            a,
            b,
            whole,
            len: whole,
            pull: 1e5,
            push: 5e4,
            soft: 0.0,
            rope: false,
            worn: 0.0,
            gone: false,
            look,
            like: look.unwrap_or(0),
        }
    }
    /// Made of steel `area` across, square metres.
    pub fn of(mut self, area: f64, pull: f64, push: f64) -> Bar {
        self.soft = self.whole / (area * 2.1e11 * H * H);
        self.pull = pull;
        self.push = push;
        self
    }
    /// How much shorter it is than it was made.
    pub fn bent(&self) -> f64 {
        1.0 - self.len / self.whole
    }
}

/// Something standing about: a box, upright, turned about its middle.
#[derive(Clone, Copy, Debug)]
pub struct Slab {
    pub id: u32,
    pub at: V,
    pub half: V,
    /// The cosine of how it is turned, and the sine.
    pub turn: (f64, f64),
}

impl Slab {
    #[inline]
    fn to(&self, p: V) -> V {
        let (dx, dz) = (p.x - self.at.x, p.z - self.at.z);
        v(dx * self.turn.0 + dz * self.turn.1, p.y - self.at.y, dz * self.turn.0 - dx * self.turn.1)
    }
    #[inline]
    fn out(&self, n: V) -> V {
        v(n.x * self.turn.0 - n.z * self.turn.1, n.y, n.x * self.turn.1 + n.z * self.turn.0)
    }
}

/// It has come down on something: where, how fast, which way that sent it back, and on
/// which box (`GROUND` for none).
#[derive(Clone, Copy, Debug)]
pub struct Blow {
    pub at: V,
    pub fast: f64,
    pub out: V,
    pub on: u32,
}
pub const GROUND: u32 = u32::MAX;

/// A place on it that can meet something: a joint, or the middle of a bar between two.
#[derive(Clone, Copy)]
struct Spot {
    a: usize,
    b: usize,
    /// The ground under it as this tick began: how high, where, and how it slopes; and the
    /// corners that was worked out from, kept for as long as it is over the same square.
    h: f64,
    x: f64,
    z: f64,
    sx: f64,
    sz: f64,
    over: (i32, i32),
    c: [f64; 4],
    /// Which boxes it may meet this tick, out of `near`, and which bays of the mast.
    from: u32,
    to: u32,
    bay: (u32, u32),
    struck: bool,
}

/// What stands about, by the square it is in.
#[derive(Default)]
struct Filed {
    slabs: Vec<Slab>,
    lo: (i32, i32),
    n: (i32, i32),
    from: Vec<u32>,
    ids: Vec<u32>,
}

impl Filed {
    fn new(slabs: Vec<Slab>) -> Filed {
        let span = |s: &Slab| {
            let rx = (s.half.x * s.turn.0).abs() + (s.half.z * s.turn.1).abs() + 0.7;
            let rz = (s.half.x * s.turn.1).abs() + (s.half.z * s.turn.0).abs() + 0.7;
            let q = |a: f64| (a / SQUARE).floor() as i32;
            (q(s.at.x - rx), q(s.at.z - rz), q(s.at.x + rx), q(s.at.z + rz))
        };
        let mut b = (i32::MAX, i32::MAX, i32::MIN, i32::MIN);
        for s in &slabs {
            let q = span(s);
            b = (b.0.min(q.0), b.1.min(q.1), b.2.max(q.2), b.3.max(q.3));
        }
        if slabs.is_empty() || (b.2 - b.0) as i64 * (b.3 - b.1) as i64 > 1_000_000 {
            return Filed::default();
        }
        let n = (b.2 - b.0 + 1, b.3 - b.1 + 1);
        // every square each of them is in, one after another
        let mut in_it: Vec<(u32, u32)> = Vec::with_capacity(slabs.len() * 3);
        for (i, s) in slabs.iter().enumerate() {
            let q = span(s);
            for x in q.0..=q.2 {
                for z in q.1..=q.3 {
                    in_it.push((((x - b.0) * n.1 + z - b.1) as u32, i as u32));
                }
            }
        }
        let mut from = vec![0u32; (n.0 * n.1 + 1) as usize];
        for (k, _) in &in_it {
            from[*k as usize + 1] += 1;
        }
        for k in 1..from.len() {
            from[k] += from[k - 1];
        }
        let mut next = from.clone();
        let mut ids = vec![0u32; in_it.len()];
        for (k, i) in in_it {
            ids[next[k as usize] as usize] = i;
            next[k as usize] += 1;
        }
        Filed { slabs, lo: (b.0, b.1), n, from, ids }
    }
    fn at(&self, p: V) -> &[u32] {
        let (x, z) = ((p.x / SQUARE).floor() as i32 - self.lo.0, (p.z / SQUARE).floor() as i32 - self.lo.1);
        if x < 0 || z < 0 || x >= self.n.0 || z >= self.n.1 {
            return &[];
        }
        let k = (x * self.n.1 + z) as usize;
        &self.ids[self.from[k] as usize..self.from[k + 1] as usize]
    }
}

/// A mast: the four legs' joints at each level of it, from the foot up, and how far out of
/// its middle anything else of it is held.
#[derive(Default)]
pub struct Stem {
    pub levels: Vec<[usize; 4]>,
    pub r: f64,
    mid: Vec<V>,
}

impl Stem {
    pub fn new(levels: Vec<[usize; 4]>, r: f64) -> Stem {
        Stem { mid: vec![V::ZERO; levels.len()], levels, r }
    }
}

/// What is stiff together: its joints; the bars between them; and whether it still is.
struct Bay {
    joints: Vec<usize>,
    bars: Vec<usize>,
    holds: bool,
}

#[derive(Default)]
pub struct Truss {
    pub joints: Vec<Joint>,
    pub bars: Vec<Bar>,
    bays: Vec<Bay>,
    stem: Stem,
    spots: Vec<Spot>,
    /// The spots that may meet something this tick.
    busy: Vec<u32>,
    filed: Filed,
    near: Vec<u32>,
    /// What is coming down on it.
    pub blocks: Vec<Block>,
    pub blows: Vec<Blow>,
    pub awake: bool,
    /// Time of the game's that has gone by and is not a whole step yet.
    left: f64,
    still: f64,
    /// Where each joint was when one of them had last got anywhere, and how long that is ago.
    mark: Vec<V>,
    stay: f64,
    /// How long nothing has torn or struck anything.
    quiet: f64,
    steps: u64,
    /// The next of the things drawn that is spare, for a torn end; and how many there are.
    spare: usize,
    looks: usize,
    /// The torn ends, and what joint each is on.
    ends: Vec<(usize, usize)>,
}

fn along(a: V, b: V, t: f64) -> V {
    a + (b - a) * t
}

/// The place on the line from `a` to `b` that is nearest to `p`, and how far along it is.
#[inline]
fn nearest(a: V, b: V, p: V) -> (V, f64) {
    let d = b - a;
    let t = ((p - a).dot(d) / d.len2().max(1e-12)).clamp(0.0, 1.0);
    (a + d * t, t)
}

/// A number of its own for `k`, 0 to 1, the same everywhere.
pub fn own(k: usize) -> f64 {
    let x = (k as u64 + 1).wrapping_mul(0x9E37_79B9_7F4A_7C15);
    ((x ^ (x >> 29)).wrapping_mul(0xBF58_476D_1CE4_E5B9) >> 40) as f64 / (1u64 << 24) as f64
}

impl Truss {
    /// Joints, where they are and what they weigh (nothing: set in concrete); `spare` more
    /// things can be drawn than there are bars, for the ends of torn ones.
    pub fn new(joints: &[(V, f64)], bars: Vec<Bar>, bays: Vec<Vec<usize>>, stem: Stem, looks: usize, spare: usize) -> Truss {
        let joints: Vec<Joint> = joints
            .iter()
            .map(|(x, kg)| Joint {
                x: *x,
                v: V::ZERO,
                was: *x,
                w: if *kg > 0.0 { 1.0 / kg } else { 0.0 },
                made: *x,
                air: AIR,
                told: 0,
                told_at: NOWHERE,
                of_stem: false,
            })
            .collect();
        let bays = bays
            .into_iter()
            .map(|joints| Bay {
                bars: (0..bars.len()).filter(|i| joints.contains(&bars[*i].a) && joints.contains(&bars[*i].b)).collect(),
                joints,
                holds: true,
            })
            .collect();
        let mut t = Truss { joints, bars, bays, stem, spare: looks, looks: looks + spare, ..Truss::default() };
        // what is made fast to nothing but ropes, and is the lower end of them
        for k in 0..t.joints.len() {
            let mut on = 0;
            let mut hangs = true;
            for b in t.bars.iter().filter(|b| b.a == k || b.b == k) {
                on += 1;
                hangs &= b.rope && t.joints[b.a + b.b - k].made.y > t.joints[k].made.y;
            }
            if on > 0 && hangs {
                t.joints[k].air = AIR_ON_A_ROPE;
            }
        }
        // the mast, and what is made fast to it, as far as two bars go
        for l in &t.stem.levels {
            for k in l {
                t.joints[*k].of_stem = true;
            }
        }
        for _ in 0..2 {
            let far: Vec<usize> = t
                .bars
                .iter()
                .filter(|b| !b.rope && t.joints[b.a].of_stem != t.joints[b.b].of_stem)
                .map(|b| if t.joints[b.a].of_stem { b.b } else { b.a })
                .collect();
            for k in far {
                t.joints[k].of_stem = true;
            }
        }
        t.find_spots();
        t
    }

    /// Something has been torn: the places on it that meet things, and the bays that are
    /// still in one piece, found again.
    fn find_spots(&mut self) {
        let spot = |a, b| Spot {
            a,
            b,
            h: -1e9,
            x: 0.0,
            z: 0.0,
            sx: 0.0,
            sz: 0.0,
            over: (i32::MIN, 0),
            c: [0.0; 4],
            from: 0,
            to: 0,
            bay: (0, 0),
            struck: false,
        };
        self.spots.clear();
        self.spots.extend((0..self.joints.len()).map(|k| spot(k, k)));
        self.spots.extend(self.bars.iter().filter(|b| !b.gone && !b.rope && b.look.is_some() && b.len > 1.2).map(|b| spot(b.a, b.b)));
        self.busy.clear();
        for b in &mut self.bays {
            let gone = b.bars.iter().filter(|i| self.bars[**i].gone).count();
            b.holds = (gone as f64) < b.bars.len() as f64 * APART;
        }
    }

    // ------------------------------------------------------------------- standing

    /// What each bar of it carries as it stands: newtons, drawn out, or pressed. Every joint
    /// is let down a little further each time till all of them are held up ("conjugate
    /// gradients"); and over again without whatever rope would have to push.
    pub fn carries(&self) -> Vec<f64> {
        let n = self.joints.len();
        let dirs: Vec<(V, f64)> = self
            .bars
            .iter()
            .map(|b| ((self.joints[b.b].x - self.joints[b.a].x).unit(V::ZERO), 1.0 / (b.soft.max(1e-6) * H * H)))
            .collect();
        let free = |j: usize| self.joints[j].w > 0.0;
        let across = |a: &[V], b: &[V]| a.iter().zip(b).map(|(a, b)| a.dot(*b)).sum::<f64>();
        let mut slack: Vec<bool> = self.bars.iter().map(|b| b.gone).collect();
        let mut got = vec![0.0; self.bars.len()];
        for _ in 0..4 {
            // how stiffly each joint is held, all else standing still
            let mut m = vec![[V::ZERO; 3]; n];
            for (i, b) in self.bars.iter().enumerate().filter(|(i, _)| !slack[*i]) {
                let (d, k) = dirs[i];
                for j in [b.a, b.b] {
                    m[j][0] += d * (d.x * k);
                    m[j][1] += d * (d.y * k);
                    m[j][2] += d * (d.z * k);
                }
            }
            for m in &mut m {
                let least = (m[0].x + m[1].y + m[2].z + 1.0) * 1e-9;
                m[0].x += least;
                m[1].y += least;
                m[2].z += least;
                let (c0, c1, c2) = (m[1].cross(m[2]), m[2].cross(m[0]), m[0].cross(m[1]));
                let k = 1.0 / m[0].dot(c0);
                *m = [c0 * k, c1 * k, c2 * k];
            }
            let eased = |r: &[V]| -> Vec<V> {
                (0..n).map(|j| if free(j) { m[j][0] * r[j].x + m[j][1] * r[j].y + m[j][2] * r[j].z } else { V::ZERO }).collect()
            };
            let mut u = vec![V::ZERO; n];
            let mut r: Vec<V> = (0..n).map(|j| if free(j) { v(0.0, -G / self.joints[j].w, 0.0) } else { V::ZERO }).collect();
            let start = across(&r, &r).sqrt().max(1e-9);
            let mut z = eased(&r);
            let mut p = z.clone();
            let mut rz = across(&r, &z);
            for _ in 0..3000 {
                let mut ap = vec![V::ZERO; n];
                for (i, b) in self.bars.iter().enumerate().filter(|(i, _)| !slack[*i]) {
                    let (d, k) = dirs[i];
                    let f = d * (k * (p[b.b] - p[b.a]).dot(d));
                    ap[b.b] += f;
                    ap[b.a] -= f;
                }
                for (j, ap) in ap.iter_mut().enumerate() {
                    if !free(j) {
                        *ap = V::ZERO;
                    }
                }
                let k = rz / across(&p, &ap).max(1e-30);
                for j in 0..n {
                    u[j] += p[j] * k;
                    r[j] -= ap[j] * k;
                }
                if across(&r, &r).sqrt() < start * 1e-7 {
                    break;
                }
                z = eased(&r);
                let next = across(&r, &z);
                let on = next / rz;
                rz = next;
                for j in 0..n {
                    p[j] = z[j] + p[j] * on;
                }
            }
            let mut again = false;
            for (i, b) in self.bars.iter().enumerate() {
                let (d, k) = dirs[i];
                got[i] = if slack[i] { 0.0 } else { k * (u[b.b] - u[b.a]).dot(d) };
                if b.rope && got[i] < 0.0 {
                    slack[i] = true;
                    again = true;
                }
            }
            if !again {
                break;
            }
        }
        got
    }

    /// Every bar made as much shorter or longer than it is drawn as what it carries will
    /// draw it out or press it together: so that nothing stirs until something is done to
    /// it. (Let go of as it was drawn it dropped on itself, a finger's breadth, and that is
    /// twice what it weighs.)
    pub fn hang(&mut self) {
        let carries = self.carries();
        // as one step will go through them, each from where the ones before it have left it
        let mut x: Vec<V> = self.joints.iter().map(|j| if j.w > 0.0 { j.x - v(0.0, G * H * H, 0.0) } else { j.x }).collect();
        for (i, b) in self.bars.iter_mut().enumerate() {
            let (wa, wb) = (self.joints[b.a].w, self.joints[b.b].w);
            if wa + wb <= 0.0 || b.gone {
                continue;
            }
            let d = x[b.b] - x[b.a];
            let l = d.len().max(1e-9);
            let push = carries[i] * H * H;
            if b.rope && push <= 0.0 {
                b.len = l + 0.002;
                continue;
            }
            b.len = l - push * (wa + wb + b.soft);
            x[b.a] += d * (push / l * wa);
            x[b.b] -= d * (push / l * wb);
        }
    }

    pub fn wake(&mut self) {
        self.awake = true;
        self.still = 0.0;
        self.mark.clear();
        self.quiet = 0.0;
        self.forget_ground();
    }

    /// The ground is not what it was when it was last asked for.
    pub fn forget_ground(&mut self) {
        for s in &mut self.spots {
            s.over = (i32::MIN, 0);
        }
    }

    /// Everything of it between two corners.
    pub fn bounds(&self) -> (V, V) {
        let mut lo = v(1e18, 1e18, 1e18);
        let mut hi = v(-1e18, -1e18, -1e18);
        for j in &self.joints {
            lo = v(lo.x.min(j.x.x), lo.y.min(j.x.y), lo.z.min(j.x.z));
            hi = v(hi.x.max(j.x.x), hi.y.max(j.x.y), hi.z.max(j.x.z));
        }
        (lo, hi)
    }

    pub fn fastest(&self) -> f64 {
        self.joints.iter().map(|j| j.v.len2()).fold(0.0, f64::max).sqrt()
    }

    /// The boxes about it.
    pub fn stand_by(&mut self, slabs: Vec<Slab>) {
        self.filed = Filed::new(slabs);
    }

    // ------------------------------------------------------------- what is done to it

    /// Something has gone off at `at`: what is within `r` is worn by it, the nearer the more,
    /// cut right through nearer than `cuts`, and thrown away from it at up to `throw`. How
    /// many bars are gone; or nothing, there being nothing of it within reach.
    pub fn burst(&mut self, at: V, r: f64, cuts: f64, throw: f64) -> Option<usize> {
        let mut torn = Vec::new();
        let mut met = false;
        for (i, b) in self.bars.iter_mut().enumerate().filter(|(_, b)| !b.gone) {
            let (on, t) = nearest(self.joints[b.a].x, self.joints[b.b].x, at);
            let far = (on - at).len();
            if far >= r {
                continue;
            }
            met = true;
            // (what is thick stands more of it)
            let hold = (b.pull / 8.0e5).clamp(0.8, 2.5);
            b.worn += if far < cuts / hold.sqrt() { 1.0 } else { 0.55 * (1.0 - far / r) / hold };
            if b.worn >= 1.0 {
                torn.push((i, t.clamp(0.05, 0.95)));
            }
        }
        if !met {
            return None;
        }
        for j in self.joints.iter_mut().filter(|j| j.w > 0.0) {
            let d = j.x - at;
            let far = d.len();
            if far < r * 1.6 {
                j.v += d.unit(v(0.0, 1.0, 0.0)) * (throw * (1.0 - far / (r * 1.6)) * (j.w * 120.0).min(1.0));
            }
        }
        let n = torn.len();
        for (i, t) in torn {
            self.tear(i, t);
        }
        if n > 0 {
            self.find_spots();
        }
        self.wake();
        Some(n)
    }

    /// Set in nothing any more, what is lower than `below`: its foot has gone from under it.
    pub fn let_go(&mut self, below: f64, kg: f64) {
        for j in self.joints.iter_mut().filter(|j| j.w == 0.0 && j.x.y < below) {
            j.w = 1.0 / kg;
        }
        self.wake();
    }

    /// All of it higher than `y` set going by `by`, the more the higher.
    pub fn shove(&mut self, y: f64, top: f64, by: V) {
        for j in self.joints.iter_mut().filter(|j| j.w > 0.0 && j.x.y > y) {
            j.v += by * ((j.x.y - y) / (top - y).max(1.0)).min(1.0);
        }
        self.wake();
    }

    fn another(&mut self) -> Option<usize> {
        if self.spare >= self.looks {
            return None;
        }
        self.spare += 1;
        Some(self.spare - 1)
    }

    /// Bar `i` is in two, `t` of the way along it. Each half stays where it was made fast, and
    /// sticks out as it did till something bends it. A rope hangs from its upper end.
    fn tear(&mut self, i: usize, t: f64) {
        let bar = self.bars[i];
        self.bars[i].gone = true;
        if bar.look.is_none() {
            return;
        }
        let (a, b) = (self.joints[bar.a], self.joints[bar.b]);
        let long = (b.x - a.x).len();
        if long < 0.5 {
            return;
        }
        let mut look = bar.look;
        for (at, t) in [(bar.a, t * 0.92), (bar.b, 1.0 - (1.0 - t) * 0.92)] {
            let l = long * if at == bar.a { t } else { 1.0 - t };
            if l < 0.25 || bar.rope && self.joints[at].x.y < (a.x.y + b.x.y) * 0.5 {
                continue;
            }
            let Some(look) = look.take().or_else(|| self.another()) else { continue };
            // two or three others that are made fast where it is, to hold it as it was
            let mut by: Vec<usize> = if bar.rope {
                Vec::new()
            } else {
                self.bars.iter().filter(|o| !o.gone && o.look.is_some() && (o.a == at || o.b == at)).map(|o| o.a + o.b - at).collect()
            };
            by.sort_unstable();
            by.dedup();
            let c = self.joints.len();
            let x = along(a.x, b.x, t);
            self.joints.push(Joint {
                x,
                v: along(a.v, b.v, t),
                was: along(a.was, b.was, t),
                w: 1.0 / 14.0,
                made: x,
                air: if bar.rope { AIR_ON_A_ROPE } else { AIR },
                told: 0,
                told_at: NOWHERE,
                of_stem: self.joints[at].of_stem,
            });
            if !bar.rope {
                self.ends.push((c, at));
            }
            self.bars.push(Bar {
                a: at,
                b: c,
                whole: l,
                len: l,
                soft: bar.soft * l / bar.whole,
                look: Some(look),
                worn: bar.worn.min(0.5),
                gone: false,
                ..bar
            });
            for k in by.into_iter().take(3) {
                let l = (x - self.joints[k].x).len();
                self.bars.push(Bar { pull: 9.0e3, push: 6.0e3, soft: 0.2, ..Bar::new(k, c, l, None) });
            }
        }
    }

    // ------------------------------------------------------------------ as it goes

    fn find_stem(&mut self) {
        for (k, l) in self.stem.levels.iter().enumerate() {
            self.stem.mid[k] = l.iter().fold(V::ZERO, |s, j| s + self.joints[*j].x) * 0.25;
        }
    }

    /// What each place on it may meet in the next `dt`: the ground under it, the boxes, what
    /// is coming down on it, and its own mast.
    fn look_about(&mut self, dt: f64, ground: &mut impl Ground) {
        let side = GRID * COARSE as f64;
        self.near.clear();
        self.busy.clear();
        self.find_stem();
        let mid = &self.stem.mid;
        for (n, s) in self.spots.iter_mut().enumerate() {
            let (a, b) = (&self.joints[s.a], &self.joints[s.b]);
            if a.w + b.w <= 0.0 {
                continue;
            }
            let p = (a.x + b.x) * 0.5;
            let reach = THICK + 0.07 + (a.v + b.v).len() * 0.6 * dt;
            let over = ((p.x / side).floor() as i32, (p.z / side).floor() as i32);
            if over != s.over {
                s.over = over;
                s.c = [(0, 0), (1, 0), (0, 1), (1, 1)].map(|(e, f)| ground.corner((over.0 + e) * COARSE, (over.1 + f) * COARSE));
            }
            let (u, w) = (p.x / side - over.0 as f64, p.z / side - over.1 as f64);
            let c = &s.c;
            s.h = (c[0] * (1.0 - u) + c[1] * u) * (1.0 - w) + (c[2] * (1.0 - u) + c[3] * u) * w;
            s.sx = ((c[1] - c[0]) * (1.0 - w) + (c[3] - c[2]) * w) / side;
            s.sz = ((c[2] - c[0]) * (1.0 - u) + (c[3] - c[1]) * u) / side;
            (s.x, s.z) = (p.x, p.z);
            let mut busy = p.y - s.h < reach * (1.0 + s.sx.abs() + s.sz.abs());
            s.from = self.near.len() as u32;
            for id in self.filed.at(p) {
                let b = &self.filed.slabs[*id as usize];
                let q = b.to(p);
                let least = (b.half.x - q.x.abs()).min(b.half.y - q.y.abs()).min(b.half.z - q.z.abs()) + THICK;
                // (deeper in it than that, it was in there before this began: not to be thrown out)
                if least > -reach && least < 0.14 {
                    self.near.push(*id);
                }
            }
            s.to = self.near.len() as u32;
            busy |= s.to > s.from;
            s.struck = self.blocks.iter().any(|b| {
                let d = p - b.at;
                let more = reach + (b.v.len() + b.w.len() * d.len()) * dt * 1.2;
                d.dot(b.axes[0]).abs() < b.half.x + more && d.dot(b.axes[1]).abs() < b.half.y + more && d.dot(b.axes[2]).abs() < b.half.z + more
            });
            busy |= s.struck;
            s.bay = (0, 0);
            if !(a.of_stem || b.of_stem) {
                let r = self.stem.r + reach + 0.5;
                for k in 1..mid.len() {
                    if (p - nearest(mid[k - 1], mid[k], p).0).len2() < r * r {
                        s.bay = (if s.bay.1 == 0 { k as u32 } else { s.bay.0 }, k as u32 + 1);
                    }
                }
                busy |= s.bay.1 > 0;
            }
            if busy {
                self.busy.push(n as u32);
            }
        }
    }

    /// `dt` of the game's time goes by. Is it still moving?
    pub fn go_on(&mut self, dt: f64, ground: &mut impl Ground) -> bool {
        self.blows.clear();
        if !self.awake {
            return false;
        }
        self.left += dt;
        let n = (self.left / H).floor();
        if n < 1.0 {
            return true;
        }
        self.look_about(n * H, ground);
        self.quiet += n * H;
        let mut torn = false;
        for k in 0..n as usize {
            for b in &mut self.blocks {
                b.at += b.v * H;
            }
            torn |= self.step();
            if k % 4 == 3 {
                self.settle(4.0 * H);
            }
        }
        self.left -= n * H;
        if torn {
            self.find_spots();
        }
        if torn || !self.blows.is_empty() || !self.blocks.is_empty() {
            self.quiet = 0.0;
        }
        let gone = self.joints.len() != self.mark.len() || self.joints.iter().zip(&self.mark).any(|(j, m)| (j.x - *m).len2() > STAYS * STAYS);
        if gone {
            self.mark.clear();
            self.mark.extend(self.joints.iter().map(|j| j.x));
            self.stay = 0.0;
        } else {
            self.stay += n * H;
        }
        self.still = if self.blocks.is_empty() && self.fastest() < STILL { self.still + n * H } else { 0.0 };
        if self.still > STILL_FOR || self.stay > STAYS_FOR {
            self.awake = false;
            self.left = 0.0;
            for j in &mut self.joints {
                j.v = V::ZERO;
            }
        }
        self.awake
    }

    fn step(&mut self) -> bool {
        self.steps += 1;
        let grates = GRATES * ((self.quiet - GRATES_FROM.0) / (GRATES_FROM.1 - GRATES_FROM.0)).clamp(0.0, 1.0);
        for j in self.joints.iter_mut() {
            j.was = j.x;
            if j.w > 0.0 {
                let lost = if grates > 0.0 { j.air + grates / (j.v.len() + grates * H) } else { j.air };
                j.v = (j.v * (1.0 - lost * H)).held(FASTEST);
                j.v.y -= G * H;
                j.x += j.v * H;
            }
        }
        let mut torn = Vec::new();
        for i in 0..self.bars.len() {
            if self.pull_right(i) {
                torn.push(i);
            }
        }
        self.meet();
        for j in self.joints.iter_mut().filter(|j| j.w > 0.0) {
            j.v = (j.x - j.was) * (1.0 / H);
        }
        for b in self.bars.iter().filter(|b| !b.gone) {
            let (p, q) = (self.joints[b.a], self.joints[b.b]);
            let k = p.w + q.w;
            if k <= 0.0 {
                continue;
            }
            let d = q.x - p.x;
            let rel = (q.v - p.v).dot(d);
            if b.rope && rel < 0.0 {
                continue;
            }
            let push = d * (rel * RINGS / (k * d.len2().max(1e-9)));
            self.joints[b.a].v += push * p.w;
            self.joints[b.b].v -= push * q.w;
        }
        for &(end, on) in &self.ends {
            let v = self.joints[on].v;
            let j = &mut self.joints[end];
            j.v += (v - j.v) * (RIVETED * H);
        }
        let any = !torn.is_empty();
        for i in torn {
            self.tear(i, 0.25 + 0.5 * own(i));
        }
        any
    }

    /// Bar `i` put back to its length, as hard as it can. Whether it has torn.
    #[inline]
    fn pull_right(&mut self, i: usize) -> bool {
        let b = &mut self.bars[i];
        if b.gone {
            return false;
        }
        let (p, q) = (self.joints[b.a], self.joints[b.b]);
        let k = p.w + q.w;
        if k <= 0.0 {
            return false;
        }
        let d = q.x - p.x;
        let l = d.len();
        let off = l - b.len;
        if b.rope && off <= 0.0 {
            return false;
        }
        let bent = b.len < b.whole * 0.992;
        let most = H * H * (1.0 - 0.6 * b.worn.min(1.0))
            * if off > 0.0 {
                b.pull * if bent { DRAWN_OUT } else { 1.0 }
            } else if b.len < b.whole * FOLDS {
                b.pull * 2.0
            } else {
                b.push * if bent { ONCE_BENT } else { 1.0 }
            };
        let mut push = off / (k + b.soft);
        let mut torn = false;
        if push.abs() > most {
            push = most * push.signum();
            b.len = (b.len + off - push * (k + b.soft)).max(b.whole * FOLDS * 0.9);
            torn = b.len > b.whole * TEARS;
        }
        let push = d * (push / l.max(1e-9));
        self.joints[b.a].x += push * p.w;
        self.joints[b.b].x -= push * q.w;
        torn
    }

    #[inline]
    fn place(&self, s: &Spot) -> V {
        (self.joints[s.a].x + self.joints[s.b].x) * 0.5
    }

    /// Out of whatever it has come down on, or has come down on it.
    fn meet(&mut self) {
        if self.busy.is_empty() {
            return;
        }
        self.find_stem();
        for n in 0..self.busy.len() {
            let s = self.spots[self.busy[n] as usize];
            if s.struck {
                for b in 0..self.blocks.len() {
                    let b = self.blocks[b];
                    let p = self.place(&s);
                    let d = p - b.at;
                    if d.dot(b.axes[0]).abs() > b.half.x || d.dot(b.axes[1]).abs() > b.half.y || d.dot(b.axes[2]).abs() > b.half.z {
                        continue;
                    }
                    // along with it, the way it is going, or a little faster
                    let going = b.v + b.w.cross(d);
                    let was = (self.joints[s.a].was + self.joints[s.b].was) * 0.5;
                    let n = going.unit(v(0.0, -1.0, 0.0));
                    let short = going.len() + 2.5 - (p - was).dot(n) / H;
                    if short > 0.0 {
                        self.shift(&s, n * (short * H).min(0.03), V::ZERO);
                    }
                }
            }
            for k in s.bay.0 as usize..s.bay.1 as usize {
                let p = self.place(&s);
                let (on, t) = nearest(self.stem.mid[k - 1], self.stem.mid[k], p);
                let d = p - on;
                let far = d.len();
                if far >= self.stem.r {
                    continue;
                }
                // it and the mast give way to each other by what each of them weighs
                let w = (self.joints[s.a].w + self.joints[s.b].w) * 0.5;
                let legs = [(self.stem.levels[k - 1], 1.0 - t), (self.stem.levels[k], t)];
                let mast: f64 = legs.iter().map(|(l, t)| t * t * l.iter().map(|j| self.joints[*j].w).sum::<f64>() / 16.0).sum();
                let push = d.unit(v(0.0, 1.0, 0.0)) * ((self.stem.r - far).min(0.02) / (w + mast).max(1e-12));
                self.shift(&s, push * w, V::ZERO);
                for (l, t) in legs {
                    for j in l {
                        let w = self.joints[j].w;
                        self.joints[j].x -= push * (w * t * 0.25);
                    }
                }
            }
            for e in s.from..s.to {
                let b = self.filed.slabs[self.near[e as usize] as usize];
                let q = b.to(self.place(&s));
                let deep = v(b.half.x + THICK - q.x.abs(), b.half.y + THICK - q.y.abs(), b.half.z + THICK - q.z.abs());
                if deep.x <= 0.0 || deep.y <= 0.0 || deep.z <= 0.0 {
                    continue;
                }
                let (n, d) = if deep.y <= deep.x && deep.y <= deep.z {
                    (v(0.0, q.y.signum(), 0.0), deep.y)
                } else if deep.x <= deep.z {
                    (b.out(v(q.x.signum(), 0.0, 0.0)), deep.x)
                } else {
                    (b.out(v(0.0, 0.0, q.z.signum())), deep.z)
                };
                self.bear(&s, n, d, b.id);
            }
            let p = self.place(&s);
            let h = s.h + (p.x - s.x) * s.sx + (p.z - s.z) * s.sz + THICK;
            if p.y < h {
                let n = v(-s.sx, 1.0, -s.sz).unit(v(0.0, 1.0, 0.0));
                self.bear(&s, n, (h - p.y) * n.y, GROUND);
            }
        }
    }

    /// Spot `s` moved by `by`, and, by `back` of it, as if it had always been there.
    #[inline]
    fn shift(&mut self, s: &Spot, by: V, back: V) {
        if s.a == s.b {
            self.joints[s.a].x += by;
            self.joints[s.a].was += back;
            return;
        }
        let (wa, wb) = (self.joints[s.a].w, self.joints[s.b].w);
        let k = 2.0 / (wa + wb).max(1e-12);
        for (j, w) in [(s.a, wa), (s.b, wb)] {
            self.joints[j].x += by * (k * w);
            self.joints[j].was += back * (k * w);
        }
    }

    /// It bears on something, the way out of which is `n`, and is `deep` in it: brought out,
    /// stopped, and held by how rough that is.
    #[inline]
    fn bear(&mut self, s: &Spot, n: V, deep: f64, on: u32) {
        let at = self.place(s);
        let went = at - (self.joints[s.a].was + self.joints[s.b].was) * 0.5;
        let into = -went.dot(n);
        let fast = into / H;
        let j = &mut self.joints[s.a];
        if fast > TOLD && (self.steps - j.told) as f64 * H > TOLD_AGAIN && (j.x - j.told_at).len2() > TOLD_FROM * TOLD_FROM {
            (j.told, j.told_at) = (self.steps, j.x);
            self.blows.push(Blow { at, fast, out: n, on });
        }
        // no further out, for how fast it goes afterwards, than a walking pace
        let kept = deep.min(into.max(0.0) + OUT * H);
        let slid = went + n * into;
        let l = slid.len();
        let held = slid * ((GRIP * deep.min(0.05)).min(l) / l.max(1e-12));
        self.shift(s, n * deep - held, n * (deep - kept));
    }

    /// What a bay is doing other than going along and turning is taken out of it: what the
    /// joints of real steelwork, which are no pins, do.
    fn settle(&mut self, dt: f64) {
        let kg = |j: &Joint| if j.w > 0.0 { 1.0 / j.w } else { 4.0e3 };
        for bay in self.bays.iter().filter(|b| b.holds) {
            let mut m = 0.0;
            let (mut x, mut p) = (V::ZERO, V::ZERO);
            for &k in &bay.joints {
                let j = &self.joints[k];
                m += kg(j);
                x += j.x * kg(j);
                p += j.v * kg(j);
            }
            let (x, p) = (x * (1.0 / m), p * (1.0 / m));
            let mut l = V::ZERO;
            // how hard it is to turn, a row to each axis
            let mut i = [V::ZERO; 3];
            for &k in &bay.joints {
                let j = &self.joints[k];
                let (r, kg) = (j.x - x, kg(j));
                l += r.cross((j.v - p) * kg);
                let r2 = r.len2() * 1.001;
                i[0] += (v(r2, 0.0, 0.0) - r * r.x) * kg;
                i[1] += (v(0.0, r2, 0.0) - r * r.y) * kg;
                i[2] += (v(0.0, 0.0, r2) - r * r.z) * kg;
            }
            let (c0, c1, c2) = (i[1].cross(i[2]), i[2].cross(i[0]), i[0].cross(i[1]));
            let det = i[0].dot(c0);
            if det.abs() < 1e-9 {
                continue;
            }
            let w = (c0 * l.x + c1 * l.y + c2 * l.z) * (1.0 / det);
            // (is it still the shape it was made? by two of its corners)
            let (e, f) = (&self.joints[bay.joints[0]], &self.joints[bay.joints[bay.joints.len() - 1]]);
            let bent = ((e.x - f.x).len() - (e.made - f.made).len()).abs() > 0.1;
            let k = 1.0 - (-dt / if bent { FOLDED } else { STIFF }).exp();
            for &e in &bay.joints {
                let j = &mut self.joints[e];
                if j.w > 0.0 {
                    let want = p + w.cross(j.x - x);
                    j.v += (want - j.v) * k;
                }
            }
        }
    }

    // ------------------------------------------------------------- where it has got to

    /// Where joint `k` is drawn: as far on from the last step as time has gone on since.
    pub fn shown(&self, k: usize) -> V {
        let j = &self.joints[k];
        j.x + j.v * self.left
    }

    /// The boxes it lies on or against, as it is.
    pub fn rests_on(&self) -> Vec<u32> {
        let mut on: Vec<u32> = Vec::new();
        for s in &self.spots {
            let p = self.place(s);
            for id in self.filed.at(p) {
                let b = &self.filed.slabs[*id as usize];
                let q = b.to(p);
                if q.x.abs() < b.half.x + THICK * 2.0 && q.y.abs() < b.half.y + THICK * 2.0 && q.z.abs() < b.half.z + THICK * 2.0 {
                    on.push(b.id);
                }
            }
        }
        on.sort_unstable();
        on.dedup();
        on
    }

    /// Where bay `k` has got to: the middle of it, how far it is on the whole from where it
    /// was put, and its joints.
    pub fn bay(&self, k: usize) -> (V, f64, &[usize]) {
        let on = &self.bays[k].joints;
        let n = 1.0 / on.len() as f64;
        (on.iter().fold(V::ZERO, |s, j| s + self.joints[*j].x) * n, on.iter().map(|j| self.moved(*j)).sum::<f64>() * n, on)
    }

    pub fn bays(&self) -> usize {
        self.bays.len()
    }

    /// How far joint `k` is from where it was put.
    pub fn moved(&self, k: usize) -> f64 {
        (self.joints[k].x - self.joints[k].made).len()
    }

    /// How hard whatever of it is on the move within `r` of the line between `a` and `b`
    /// meets something going at `going` there: nought for nothing.
    pub fn met(&self, a: V, b: V, r: f64, going: V) -> f64 {
        let mut fast = 0.0f64;
        for s in &self.spots {
            let p = self.place(s);
            let v = (self.joints[s.a].v + self.joints[s.b].v) * 0.5;
            if v.len2() > 9.0 && (p - nearest(a, b, p).0).len2() < r * r {
                fast = fast.max((v - going).len());
            }
        }
        fast
    }
}
