//! Somebody who has fallen, in the game: `limp` has the body, and this is what there is
//! round it.
//!
//! `Ragdoll` makes one of these for everybody it puts on the ground, tells it how long a
//! tick was, and hangs what he looked like on where his limbs have got to. What he falls
//! on and against is all known here already -- the ground as it is, dug and with its
//! roads and bridges, and every box of `Obstacles` -- so nothing has to be set up for
//! him. (The engine's own solver had a slab of floor laid under each of the dead, and of
//! the town only whichever sixty-four boxes stood nearest to whoever was looking.) What
//! is not known here, he is told of now and then as he goes: stairs, the decks of ships,
//! what else is lying there, and the vehicles about, which are looked at where they are.

use crate::index::{key, Map};
use crate::limp::{self, man, man_apart, v, Block, Body, Girth, Q, V, GRID, LIMBS};
use crate::world::{self, Edition};
use crate::{decks, dips, solid};
use godot::classes::{Engine, MeshInstance3D, Node3D, RenderingServer, RigidBody3D, Skeleton3D};
use godot::prelude::*;

pub(crate) fn from(a: Vector3) -> V {
    v(a.x as f64, a.y as f64, a.z as f64)
}

pub(crate) fn to(a: V) -> Vector3 {
    Vector3::new(a.x as f32, a.y as f32, a.z as f32)
}

/// The turn in `b`, which may be bigger or smaller than life.
fn turn_of(b: Basis) -> Q {
    let q = b.orthonormalized().get_quaternion();
    Q { x: q.x as f64, y: q.y as f64, z: q.z as f64, w: q.w as f64 }.unit()
}

fn frame((x, q): (V, Q)) -> Transform3D {
    let q = Quaternion::new(q.x as f32, q.y as f32, q.z as f32, q.w as f32);
    Transform3D::new(Basis::from_quaternion(q.normalized()), to(x))
}

/// The ground about him, at the corners of `limp`'s squares: each looked up once.
pub(crate) struct Lie {
    ground: world::Ground,
    edition: Edition,
    /// How high he was when it was looked up: no bridge over his head is ground.
    from: f64,
    corners: Map<i64, f64>,
}

impl Lie {
    pub(crate) fn new(y: f64) -> Lie {
        Lie { ground: world::Ground::land(), edition: world::edition(), from: y, corners: Map::default() }
    }

    /// The world has been changed since.
    pub(crate) fn is_old(&self) -> bool {
        self.edition != world::edition()
    }
}

impl limp::Ground for Lie {
    fn corner(&mut self, i: i32, j: i32) -> f64 {
        if let Some(h) = self.corners.get(&key(i, j)) {
            return *h;
        }
        let (x, z) = (i as f64 * GRID, j as f64 * GRID);
        let mut h = self.ground.world_y(x as f32, z as f32) as f64 + dips::dip(x, z);
        // A bridge's deck, and as far out past the edge of it as the next corner: from
        // the last corner on the deck to the first one off it the ground would be a
        // slope, down through the deck to the river.
        let r = Vector2::new(GRID as f32, GRID as f32);
        let p = Vector2::new(x as f32, z as f32);
        if decks::near(p - r, p + r) {
            let mut deck = decks::floor(x, z, self.from);
            if deck < -1e8 {
                for (a, b) in [(-1.0, 0.0), (1.0, 0.0), (0.0, -1.0), (0.0, 1.0), (-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0),
                    (1.0, 1.0)]
                {
                    deck = deck.max(decks::floor(x + a * GRID, z + b * GRID, self.from));
                }
            }
            h = h.max(deck);
        }
        self.corners.insert(key(i, j), h);
        h
    }
}

/// Nothing under him but what he is told of: in the hold of an aircraft.
struct Nowhere;

impl limp::Ground for Nowhere {
    fn corner(&mut self, _: i32, _: i32) -> f64 {
        -1e9
    }
}

/// A part of a vehicle: the vehicle, what of it this is on, and where on that; half its
/// size, and which it is.
struct Hull {
    whole: Gd<RigidBody3D>,
    on: Gd<Node3D>,
    mid: Vector3,
    half: V,
    id: u32,
}

impl Hull {
    fn now(&self) -> Option<Block> {
        if !self.on.is_instance_valid() || !self.whole.is_instance_valid() {
            return None;
        }
        let x = self.on.get_global_transform();
        let q = turn_of(x.basis);
        let at = from(x * self.mid);
        let w = from(self.whole.get_angular_velocity());
        let going = from(self.whole.get_linear_velocity()) + w.cross(at - from(self.whole.get_global_position()));
        let axes = [q.turn(v(1.0, 0.0, 0.0)), q.turn(v(0.0, 1.0, 0.0)), q.turn(v(0.0, 0.0, 1.0))];
        Some(Block { id: self.id, at, axes, half: self.half, v: going, w, gives: true })
    }
}

/// What his limbs are drawn as: the nodes that things are hung on, the bones of his skin,
/// and the joints of what stands in for him from far off, each on one of his limbs.
#[derive(Default)]
struct Drawn {
    limbs: Vec<Option<Gd<Node3D>>>,
    skin: Option<Gd<Skeleton3D>>,
    bones: Vec<(usize, Transform3D)>,
    far: Option<(Gd<MeshInstance3D>, Rid)>,
    joints: Vec<(usize, Transform3D)>,
}

fn hung(on: &PackedInt32Array, off: &Array<Transform3D>) -> Vec<(usize, Transform3D)> {
    on.as_slice().iter().map(|k| (*k).clamp(0, LIMBS as i32 - 1) as usize).zip(off.iter_shared()).collect()
}

/// A space of its own in the field (`Obstacles.make_frame`): where that is in the world,
/// and where in the field it is kept.
type Place = (V, Q, V);

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct Fallen {
    base: Base<RefCounted>,
    him: Option<Body>,
    lie: Option<Lie>,
    /// There is no ground where he is.
    aloft: bool,
    drawn: Drawn,
    /// Where his limbs were a tick ago, and are now; and which tick now is.
    then: Vec<(V, Q)>,
    now: Vec<(V, Q)>,
    tick: u64,
    /// What was gathered of `Obstacles` is all there is within this, as of that many
    /// changes; and how many of his blocks are of that sort.
    round: Option<(V, V, u32)>,
    boxes: usize,
    places: Vec<Place>,
    fixed: Vec<Block>,
    hulls: Vec<Hull>,
}

/// Further than anybody goes in a tick: he was put there.
const PUT: f64 = 3.0;

pub(crate) fn this_tick() -> u64 {
    Engine::singleton().get_physics_frames()
}

impl Fallen {
    /// Something is done with him this tick: where he was at the end of the last is what
    /// he is drawn on his way from.
    fn begin(&mut self) {
        let tick = this_tick();
        if tick != self.tick {
            self.tick = tick;
            self.then.clone_from(&self.now);
        }
    }

    fn mark(&mut self) {
        if let Some(b) = &self.him {
            let k = b.between();
            self.now.clear();
            self.now.extend(b.limbs.iter().map(|l| l.shown(k)));
        }
        if self.then.len() != self.now.len() || (self.then[0].0 - self.now[0].0).len() > PUT {
            self.then.clone_from(&self.now);
        }
    }

    /// How far on his way between the two he is, `share` of a tick having gone by since:
    /// there, when nothing has been done with him in the last one.
    fn on_his_way(&self, share: f64) -> f64 {
        if this_tick() == self.tick { share } else { 1.0 }
    }

    /// Everything that stands about him, looked up again if he has left where it was
    /// looked up for, or if any of it has changed.
    fn look_round(&mut self) {
        let Some(b) = self.him.as_mut() else { return };
        if !self.aloft {
            let (mut lo, mut hi) = (v(1e18, 1e18, 1e18), v(-1e18, -1e18, -1e18));
            let mut fast = 0.0f64;
            for l in b.limbs.iter().filter(|l| l.there) {
                let r = l.reach;
                lo = v(lo.x.min(l.x.x - r), lo.y.min(l.x.y - r), lo.z.min(l.x.z - r));
                hi = v(hi.x.max(l.x.x + r), hi.y.max(l.x.y + r), hi.z.max(l.x.z + r));
                fast = fast.max(l.v.len());
            }
            let near = 0.1 + fast * 0.02;
            let changes = solid::changes();
            let known = self.round.is_some_and(|(a, z, n)| {
                n == changes && lo.x - near > a.x && lo.y - near > a.y && lo.z - near > a.z && hi.x + near < z.x
                    && hi.y + near < z.y && hi.z + near < z.z
            });
            if !known {
                let m = 0.6 + (fast * 0.2).min(4.0);
                let (a, z) = (v(lo.x - m, lo.y - m, lo.z - m), v(hi.x + m, hi.y + m, hi.z + m));
                self.round = Some((a, z, changes));
                b.blocks.clear();
                gather(&mut b.blocks, a, z, None);
                for p in &self.places {
                    gather(&mut b.blocks, a, z, Some(p));
                }
                self.boxes = b.blocks.len();
            }
        }
        b.blocks.truncate(self.boxes);
        b.blocks.extend_from_slice(&self.fixed);
        b.blocks.extend(self.hulls.iter().filter_map(Hull::now));
    }

    /// The ground under him, looked up afresh when the world has been changed, or he has
    /// come down past what may have been over his head.
    fn look_down(&mut self) {
        let Some(b) = &mut self.him else { return };
        let y = b.limbs[b.core()].x.y;
        if self.lie.as_ref().is_none_or(|l| y < l.from - 1.0 || l.is_old()) {
            self.lie = Some(Lie::new(y));
            b.forget_ground();
        }
    }
}

/// The boxes of the field between `a` and `z`: those of the world, or the ones kept in a
/// place of their own.
fn gather(out: &mut Vec<Block>, a: V, z: V, place: Option<&Place>) {
    let (mut lo, mut hi) = (a, z);
    if let Some((o, q, anchor)) = place {
        lo = v(f64::MAX, f64::MAX, f64::MAX);
        hi = -lo;
        for k in 0..8 {
            let p = v(if k & 1 == 0 { a.x } else { z.x }, if k & 2 == 0 { a.y } else { z.y },
                if k & 4 == 0 { a.z } else { z.z });
            let r = *anchor + q.back(p - *o);
            lo = v(lo.x.min(r.x), lo.y.min(r.y), lo.z.min(r.z));
            hi = v(hi.x.max(r.x), hi.y.max(r.y), hi.z.max(r.z));
        }
    }
    solid::each_in(Vector2::new(lo.x as f32, lo.z as f32), Vector2::new(hi.x as f32, hi.z as f32), |id, e| {
        let reach = e[3].hypot(e[5]);
        if e[1] > hi.y || e[1] + e[4] < lo.y || e[0] - reach > hi.x || e[0] + reach < lo.x || e[2] - reach > hi.z
            || e[2] + reach < lo.z
        {
            return;
        }
        let axes = [v(e[6], 0.0, e[7]), v(0.0, 1.0, 0.0), v(-e[7], 0.0, e[6])];
        let at = v(e[0], e[1] + e[4] * 0.5, e[2]);
        let half = v(e[3], e[4] * 0.5, e[5]);
        out.push(match place {
            Some((o, q, anchor)) => {
                Block::still(id as u32, *o + q.turn(at - *anchor), axes.map(|x| q.turn(x)), half)
            }
            None => Block::still(id as u32, at, axes, half),
        });
    });
}

#[godot_api]
impl Fallen {
    /// Somebody who fell as he stood: where each of his limbs' joints was and how it was
    /// turned (`Ragdoll.LIMBS`), which of them he no longer has, how big he is against
    /// full stature, how far he goes out to the front and to the back of his hips and of
    /// his chest and how big his head is, how fast he was going, and how much was left in
    /// him: none, and he drops.
    #[func]
    fn put_together(&mut self, at: Array<Transform3D>, gone: PackedByteArray, size: f64, girth: PackedFloat32Array,
            going: Vector3, tone: f64) -> bool {
        if at.len() != LIMBS || gone.len() != LIMBS || size < 0.1 {
            return false;
        }
        let g = girth.as_slice();
        let girth = if g.len() == 5 {
            Girth { hips: (g[0] as f64, g[1] as f64), chest: (g[2] as f64, g[3] as f64), head: g[4] as f64 }
        } else {
            Girth::default()
        };
        let at: Vec<(V, Q)> = at.iter_shared().map(|x| (from(x.origin), turn_of(x.basis))).collect();
        let gone: Vec<bool> = gone.as_slice().iter().map(|g| *g != 0).collect();
        if gone.iter().all(|g| *g) || !at.iter().all(|(x, q)| x.len2().is_finite() && (q.w + q.x + q.y + q.z).is_finite()) {
            return false;
        }
        let mut b = Body::new(&man(&girth), &at, size, &gone, &man_apart(), from(going));
        b.tone = tone;
        self.him = Some(b);
        self.lie = None;
        self.round = None;
        self.now.clear();
        self.tick = this_tick();
        self.mark();
        true
    }

    /// What pulls at him where he is, how high the water stands, and whether there is any
    /// ground there: asked now and then as he goes.
    #[func]
    fn is_where(&mut self, pull: Vector3, sea: f64, aloft: bool) {
        let Some(b) = &mut self.him else { return };
        b.pull = from(pull);
        b.sea = sea;
        if self.aloft != aloft {
            self.aloft = aloft;
            self.lie = None;
            self.round = None;
            self.boxes = 0;
            b.blocks.clear();
            b.forget_ground();
        }
    }

    /// What stands about him that `Obstacles` has no box for: how each lies, half its size
    /// and a number of its own.
    #[func]
    fn by_fixed(&mut self, on: Array<Transform3D>, half: PackedVector3Array, ids: PackedInt32Array) {
        self.fixed.clear();
        for ((x, half), id) in on.iter_shared().zip(half.as_slice()).zip(ids.as_slice()) {
            let q = turn_of(x.basis);
            let axes = [q.turn(v(1.0, 0.0, 0.0)), q.turn(v(0.0, 1.0, 0.0)), q.turn(v(0.0, 0.0, 1.0))];
            self.fixed.push(Block::still(*id as u32, from(x.origin), axes, from(*half)));
        }
    }

    /// The frames of `Obstacles` he is in or near (`Obstacles.make_frame`): where each of
    /// them is, and where in the field.
    #[func]
    fn by_frames(&mut self, on: Array<Transform3D>, anchors: PackedVector3Array) {
        if self.places.is_empty() && on.is_empty() {
            return;
        }
        self.places = on
            .iter_shared()
            .zip(anchors.as_slice())
            .map(|(x, a)| (from(x.origin), turn_of(x.basis), from(*a)))
            .collect();
        self.round = None;
    }

    /// The vehicles near him, part by part: the vehicle, what of it the part is on, its
    /// middle there and half its size, and a number of its own.
    #[func]
    fn by_vehicles(&mut self, whole: Array<Gd<RigidBody3D>>, on: Array<Gd<Node3D>>, parts: PackedVector3Array,
            ids: PackedInt32Array) {
        self.hulls = whole
            .iter_shared()
            .zip(on.iter_shared())
            .zip(parts.as_slice().chunks_exact(2))
            .zip(ids.as_slice())
            .map(|(((whole, on), p), id)| Hull { whole, on, mid: p[0], half: from(p[1]), id: *id as u32 })
            .collect();
    }

    /// Those lying near him, that he may lie on.
    #[func]
    fn by_others(&mut self, them: Array<Gd<Fallen>>) {
        let Some(b) = &mut self.him else { return };
        b.others.clear();
        let mid = b.limbs[b.core()].x;
        for o in them.iter_shared() {
            let o = o.bind();
            let Some(o) = &o.him else { continue };
            for l in o.limbs.iter().filter(|l| l.there && (l.x - mid).len() < 2.0) {
                b.others.extend(l.balls().iter().map(|(c, r)| (l.x + l.q.turn(*c), *r)));
            }
        }
    }

    /// `dt` of the game's time goes by. Is he still moving?
    #[func]
    fn step(&mut self, dt: f64) -> bool {
        self.begin();
        let Some(b) = &self.him else { return false };
        if !b.awake {
            return false;
        }
        let due = b.is_due(dt);
        if due {
            self.look_round();
            if !self.aloft {
                self.look_down();
            }
        }
        let Some(b) = self.him.as_mut() else { return false };
        if due {
            b.look_about(dt);
        }
        let on = match &mut self.lie {
            Some(lie) if !self.aloft => b.go_on(dt, lie),
            _ => b.go_on(dt, &mut Nowhere),
        };
        self.mark();
        on
    }

    // ----------------------------------------------------------------- drawn

    /// What is drawn of him: a node for each limb, and the skin, each of its bones on a
    /// limb and where on it.
    #[func]
    fn wear(&mut self, limbs: Array<Option<Gd<Node3D>>>, skin: Option<Gd<Skeleton3D>>, on: PackedInt32Array,
            off: Array<Transform3D>) {
        self.drawn.limbs = limbs.iter_shared().collect();
        self.drawn.skin = skin;
        self.drawn.bones = hung(&on, &off);
    }

    /// What stands in for him from far off, its skeleton, and the same for its joints
    /// (`FarMan`); or nothing.
    #[func]
    fn from_afar(&mut self, mesh: Option<Gd<MeshInstance3D>>, skeleton: Rid, on: PackedInt32Array,
            off: Array<Transform3D>) {
        self.drawn.far = mesh.map(|m| (m, skeleton));
        self.drawn.joints = hung(&on, &off);
    }

    /// Drawn where he was `share` of the way from the last tick to this. Is that how he
    /// will be drawn from now on, until something is done with him?
    #[func]
    fn draw(&mut self, share: f64) -> bool {
        let at: Vec<Transform3D> = (0..self.now.len() as i32).map(|k| self.limb(k, share)).collect();
        if at.len() != LIMBS {
            return true;
        }
        for (n, at) in self.drawn.limbs.iter_mut().zip(&at) {
            if let Some(n) = n.as_mut().filter(|n| n.is_instance_valid()) {
                n.set_global_transform(*at);
            }
        }
        if let Some((mesh, skeleton)) = self.drawn.far.as_mut().filter(|f| f.0.is_instance_valid()) {
            let mid = at[0].origin;
            mesh.set_global_transform(Transform3D::new(Basis::IDENTITY, mid));
            let mut rs = RenderingServer::singleton();
            for (i, (k, off)) in self.drawn.joints.iter().enumerate() {
                let mut x = at[*k] * *off;
                x.origin -= mid;
                rs.skeleton_bone_set_transform(*skeleton, i as i32, x);
            }
        }
        if let Some(skin) = self.drawn.skin.as_mut().filter(|s| s.is_instance_valid()) {
            let back = skin.get_global_transform().affine_inverse();
            for (i, (k, off)) in self.drawn.bones.iter().enumerate() {
                skin.set_bone_pose(i as i32, back * (at[*k] * *off));
            }
        }
        this_tick() != self.tick && !self.is_awake()
    }

    // ------------------------------------------------------------ asked about

    #[func]
    fn is_awake(&self) -> bool {
        self.him.as_ref().is_some_and(|b| b.awake)
    }

    /// Where the middle of his trunk is.
    #[func]
    fn middle(&self) -> Vector3 {
        self.him.as_ref().map_or(Vector3::ZERO, |b| to(b.limbs[if b.limbs[1].there { 1 } else { b.core() }].x))
    }

    /// Where limb `k`'s joint is, and how it is turned: `share` of the way from the last
    /// tick to this, and 1 for as he is.
    #[func]
    fn limb(&self, k: i32, share: f64) -> Transform3D {
        let share = self.on_his_way(share);
        match (self.then.get(k as usize), self.now.get(k as usize)) {
            (Some((x, q)), Some((x1, q1))) => frame((*x + (*x1 - *x) * share, q.toward(*q1, share))),
            _ => Transform3D::IDENTITY,
        }
    }

    /// How fast limb `k` goes, and how fast it turns.
    #[func]
    fn velocity(&self, k: i32) -> Vector3 {
        self.him.as_ref().and_then(|b| b.limbs.get(k as usize)).map_or(Vector3::ZERO, |l| to(l.v))
    }
    #[func]
    fn spin(&self, k: i32) -> Vector3 {
        self.him.as_ref().and_then(|b| b.limbs.get(k as usize)).map_or(Vector3::ZERO, |l| to(l.w))
    }

    /// The lowest and the highest of him.
    #[func]
    fn stands(&self) -> Vector2 {
        let Some(b) = &self.him else { return Vector2::ZERO };
        let (mut lo, mut hi) = (f64::INFINITY, f64::NEG_INFINITY);
        for l in b.limbs.iter().filter(|l| l.there) {
            for (c, r) in l.balls() {
                let y = (l.x + l.q.turn(*c)).y;
                lo = lo.min(y - r);
                hi = hi.max(y + r);
            }
        }
        Vector2::new(lo as f32, hi as f32)
    }

    /// How far apart the two sides of any of his joints are, and how far any of him is in
    /// the ground: what there is to go wrong with him, for a test.
    #[func]
    fn amiss(&mut self) -> Vector2 {
        let Some(b) = self.him.as_mut() else { return Vector2::ZERO };
        let deep = self.lie.as_mut().map_or(0.0, |l| b.deepest(l));
        Vector2::new(b.loosest() as f32, deep as f32)
    }

    /// The first of his limbs on the way from `a` to `z`: how far along it is, and which.
    /// Less than nought for none.
    #[func]
    fn met(&self, a: Vector3, z: Vector3) -> Vector2 {
        let mut best = Vector2::new(-1.0, -1.0);
        let Some(b) = &self.him else { return best };
        let (a, z) = (from(a), from(z));
        for (k, l) in b.limbs.iter().enumerate().filter(|(_, l)| l.there) {
            let (p, d) = (l.q.back(a - l.x), l.q.back(z - a));
            let (mut t0, mut t1) = (0.0f64, 1.0f64);
            for (p, d, h) in [(p.x, d.x, l.half.x), (p.y, d.y, l.half.y), (p.z, d.z, l.half.z)] {
                if d.abs() < 1e-12 {
                    if p.abs() > h {
                        t0 = 2.0;
                    }
                    continue;
                }
                let (e, f) = ((-h - p) / d, (h - p) / d);
                t0 = t0.max(e.min(f));
                t1 = t1.min(e.max(f));
            }
            if t0 <= t1 && (best.x < 0.0 || t0 < best.x as f64) {
                best = Vector2::new(t0 as f32, k as f32);
            }
        }
        best
    }

    // --------------------------------------------------------- hit and thrown

    /// Hit in limb `k` at `at`: see `limp::Body::strike`.
    #[func]
    fn strike(&mut self, k: i32, at: Vector3, push: Vector3, firm: f64) {
        if let Some(b) = &mut self.him {
            b.strike(k as usize, from(at), from(push), firm);
        }
    }

    #[func]
    fn gust(&mut self, at: Vector3, reach: f64, throw: f64, lift: f64) -> bool {
        self.him.as_mut().is_some_and(|b| b.gust(from(at), reach, throw, lift))
    }

    #[func]
    fn sent(&mut self, along: Vector3, round: Vector3) {
        if let Some(b) = &mut self.him {
            b.sent(from(along), from(round));
        }
    }

    #[func]
    fn give(&mut self, k: i32, fast: f64) {
        if let Some(b) = &mut self.him {
            b.give(k as usize, fast);
        }
    }

    /// Carried along with what he is lying on or in, from where that `was` to where it
    /// `is`. What there is round him is all to be looked up again.
    #[func]
    fn carried(&mut self, was: Transform3D, is: Transform3D) {
        self.begin();
        let Some(b) = &mut self.him else { return };
        // (worked out here and not handed over as one: where an aircraft is, five miles
        // out, is a number good to half a millimetre, and a flight of those adds up)
        let turn = turn_of(is.basis).after(turn_of(was.basis).undone()).unit();
        b.carried(turn, from(is.origin) - turn.turn(from(was.origin)));
        self.lie = None;
        self.round = None;
        self.boxes = 0;
        self.fixed.clear();
        self.mark();
    }

    /// Woken: what he lay on is not as it was.
    #[func]
    fn wake(&mut self) {
        self.lie = None;
        if let Some(b) = &mut self.him {
            b.wake();
        }
    }
}
