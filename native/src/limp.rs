//! A body gone limp: limbs hung on one another by their joints, falling, thrown, and
//! coming to lie on whatever there is.
//!
//! The dead were the engine's own rigid bodies, and three things were wrong with that
//! which could not be put right from outside it.
//!
//! It takes one step a tick, however long the tick is, and what it puts right in that
//! step -- a joint a millimetre apart, a heel a millimetre in the road -- it turns into
//! speed by dividing by the tick. The game's clock runs a hundredth as fast while a
//! bullet is being watched on its way: the same millimetre, over a tick a hundredth as
//! long, is eight metres a second, and a man shot while somebody watched the round go
//! into him went up over the roofs. Its places are single precision besides: eight
//! kilometres out they come in half millimetres, and a limb falling at three metres a
//! second moves a quarter of one in such a tick.
//!
//! It knows only of what it has been given a body for, and that was the sixty-four boxes
//! nearest to whoever was looking on: everybody else fell through the walls.
//!
//! And a floor had to be laid under each of them, of his own, and carried along with him.
//!
//! So: his own steps, always as long as each other in the game's time and however many
//! of them have come due; places in double precision; and whatever there is round him,
//! looked up where it is kept.
//!
//! The method is the one the makers of such things have come round to ("Soft Step": Erin
//! Catto, "Solver2D", 2024), in three dimensions: very short steps, in each of which
//! every joint and every place he touches something is a push that lasts from one step to
//! the next, and is put right a little each time. What holds a man's shoulder off the
//! road is therefore known already as a step begins. (Worked out afresh every step, as I
//! had it first, he fell as well as he does now and then crept over the floor where he
//! lay, five centimetres a second, for ever.) Whatever has got into something, or come
//! apart, is brought out of it or together again at no more than a walking pace, and
//! that is taken off his speed before the step is over: a man killed with his elbow in a
//! door frame is not thrown out of it.
//!
//! Nothing here knows of the game or the engine: that is `fallen`.

use std::ops::{Add, AddAssign, Mul, Neg, Sub, SubAssign};

/// How long a step is, in seconds of the game's time.
pub const H: f64 = 1.0 / 480.0;
/// How fast he is brought out of what he has got into, metres a second; and how fast a
/// joint is turned back from past where it goes, a second.
const OUT: f64 = 1.2;
const BACK: f64 = 3.0;
/// Cloth and boots on a street; and how much of that there is against something upright.
/// (Leant on a wall he slides down it.)
const GRIP: f64 = 0.75;
const LEANT: f64 = 0.4;
/// How far to one side of where he touches the road it pushes back at what rolls on it,
/// in metres: he is soft. (An arm that had come off went along the street like a log.)
const ROLLS: f64 = 0.015;
/// How hard anything can press down on him, and how hard a vehicle can push him along, in
/// newton seconds a step and place. What is under a car has the road under it, and what is
/// in front of one may have a wall behind it, and neither of the two gives: without an end
/// to it he was driven through the wall, or drawn out along the road.
const UNDER: f64 = 1.5;
const SHOVED: f64 = 12.0;
/// What the air takes of how fast he is going, and of how fast he turns, a second.
const AIR: f64 = 0.06;
const AIR_TURN: f64 = 0.6;
/// How close something is before he is said to touch it.
const CLOSE: f64 = 0.015;
/// There is something left in him as he is hit, and it goes out of him in as long as this.
const TONE_FOR: f64 = 0.20;
/// Nothing of him goes faster than this, or turns faster.
const FASTEST: f64 = 70.0;
const FASTEST_TURN: f64 = 40.0;
/// Nor does it spin faster than this about its own length: an arm is easier to turn that
/// way than any other, and a sleeve that goes half round between two pictures flickers.
const FASTEST_ROLL: f64 = 16.0;
/// How many times over what holds him together and off things is gone through, a step.
const PASSES: usize = 2;
/// How quickly a joint that was past where it goes when he fell is brought back to it.
const EASE: f64 = 2.5;
/// He has come to rest when no limb has gone this far, or turned this far, in as long as this.
const REST_WAY: f64 = 0.006;
const REST_TURN: f64 = 0.04;
const REST_FOR: f64 = 0.25;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct V {
    pub x: f64,
    pub y: f64,
    pub z: f64,
}

pub const fn v(x: f64, y: f64, z: f64) -> V {
    V { x, y, z }
}

impl Add for V {
    type Output = V;
    #[inline]
    fn add(self, o: V) -> V {
        v(self.x + o.x, self.y + o.y, self.z + o.z)
    }
}
impl Sub for V {
    type Output = V;
    #[inline]
    fn sub(self, o: V) -> V {
        v(self.x - o.x, self.y - o.y, self.z - o.z)
    }
}
impl Mul<f64> for V {
    type Output = V;
    #[inline]
    fn mul(self, k: f64) -> V {
        v(self.x * k, self.y * k, self.z * k)
    }
}
impl Neg for V {
    type Output = V;
    #[inline]
    fn neg(self) -> V {
        v(-self.x, -self.y, -self.z)
    }
}
impl AddAssign for V {
    #[inline]
    fn add_assign(&mut self, o: V) {
        *self = *self + o;
    }
}
impl SubAssign for V {
    #[inline]
    fn sub_assign(&mut self, o: V) {
        *self = *self - o;
    }
}

impl V {
    pub const ZERO: V = v(0.0, 0.0, 0.0);

    #[inline]
    pub fn dot(self, o: V) -> f64 {
        self.x * o.x + self.y * o.y + self.z * o.z
    }
    #[inline]
    pub fn cross(self, o: V) -> V {
        v(self.y * o.z - self.z * o.y, self.z * o.x - self.x * o.z, self.x * o.y - self.y * o.x)
    }
    #[inline]
    pub fn len2(self) -> f64 {
        self.dot(self)
    }
    #[inline]
    pub fn len(self) -> f64 {
        self.len2().sqrt()
    }
    /// As long as one, or `or` if there is nothing of it.
    #[inline]
    pub fn unit(self, or: V) -> V {
        let l = self.len();
        if l > 1e-12 { self * (1.0 / l) } else { or }
    }
    /// No longer than `most`.
    #[inline]
    pub fn held(self, most: f64) -> V {
        let l = self.len();
        if l > most { self * (most / l) } else { self }
    }
    #[inline]
    fn times(self, o: V) -> V {
        v(self.x * o.x, self.y * o.y, self.z * o.z)
    }
    /// Some way across it, whichever.
    fn across(self) -> V {
        let a = if self.x.abs() < 0.6 { v(1.0, 0.0, 0.0) } else { v(0.0, 0.0, 1.0) };
        self.cross(a).unit(v(0.0, 1.0, 0.0))
    }
}

/// A turn.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Q {
    pub x: f64,
    pub y: f64,
    pub z: f64,
    pub w: f64,
}

impl Q {
    pub const NONE: Q = Q { x: 0.0, y: 0.0, z: 0.0, w: 1.0 };

    #[inline]
    pub fn after(self, o: Q) -> Q {
        Q {
            x: self.w * o.x + self.x * o.w + self.y * o.z - self.z * o.y,
            y: self.w * o.y - self.x * o.z + self.y * o.w + self.z * o.x,
            z: self.w * o.z + self.x * o.y - self.y * o.x + self.z * o.w,
            w: self.w * o.w - self.x * o.x - self.y * o.y - self.z * o.z,
        }
    }
    #[inline]
    pub fn undone(self) -> Q {
        Q { x: -self.x, y: -self.y, z: -self.z, w: self.w }
    }
    #[inline]
    pub fn unit(self) -> Q {
        let l = (self.x * self.x + self.y * self.y + self.z * self.z + self.w * self.w).sqrt();
        if l > 1e-12 {
            Q { x: self.x / l, y: self.y / l, z: self.z / l, w: self.w / l }
        } else {
            Q::NONE
        }
    }
    /// Something of his, out in the world.
    #[inline]
    pub fn turn(self, a: V) -> V {
        let u = v(self.x, self.y, self.z);
        let t = u.cross(a) * 2.0;
        a + t * self.w + u.cross(t)
    }
    /// Something in the world, as it is to him.
    #[inline]
    pub fn back(self, a: V) -> V {
        self.undone().turn(a)
    }
    /// Turned on by a small turn: which way about, and how far.
    #[inline]
    fn turned(self, by: V) -> Q {
        let d = Q { x: by.x * 0.5, y: by.y * 0.5, z: by.z * 0.5, w: 0.0 }.after(self);
        Q { x: self.x + d.x, y: self.y + d.y, z: self.z + d.z, w: self.w + d.w }.unit()
    }
    /// Between this and `o`, the short way.
    pub fn toward(self, o: Q, k: f64) -> Q {
        let s = if self.x * o.x + self.y * o.y + self.z * o.z + self.w * o.w < 0.0 { -k } else { k };
        let r = 1.0 - k;
        Q { x: self.x * r + o.x * s, y: self.y * r + o.y * s, z: self.z * r + o.z * s, w: self.w * r + o.w * s }
            .unit()
    }
    /// How far it is from this to `o`.
    fn apart(self, o: Q) -> f64 {
        let d = self.x * o.x + self.y * o.y + self.z * o.z + self.w * o.w;
        2.0 * d.abs().min(1.0).acos()
    }
}

/// How hard it is to turn something, or how easy, about any axis.
#[derive(Clone, Copy, Debug, Default)]
struct M([V; 3]);

impl M {
    #[inline]
    fn by(&self, a: V) -> V {
        v(self.0[0].dot(a), self.0[1].dot(a), self.0[2].dot(a))
    }
    #[inline]
    fn and(&self, o: &M) -> M {
        M([self.0[0] + o.0[0], self.0[1] + o.0[1], self.0[2] + o.0[2]])
    }
    /// What undoes it. (They are all the same either way over: the rows are the columns.)
    #[inline]
    fn undone(&self) -> M {
        let [a, b, c] = self.0;
        let (p, q, r) = (b.cross(c), c.cross(a), a.cross(b));
        let det = a.dot(p);
        if det.abs() < 1e-14 {
            return M::default();
        }
        let k = 1.0 / det;
        M([p * k, q * k, r * k])
    }
    /// `d` about each of the axes of something turned by `q`, out in the world.
    #[inline]
    fn about(q: Q, d: V) -> M {
        let (a, b, c) = (q.turn(v(1.0, 0.0, 0.0)), q.turn(v(0.0, 1.0, 0.0)), q.turn(v(0.0, 0.0, 1.0)));
        let row = |x: f64, y: f64, z: f64| a * (x * d.x) + b * (y * d.y) + c * (z * d.z);
        M([row(a.x, b.x, c.x), row(a.y, b.y, c.y), row(a.z, b.z, c.z)])
    }
}

/// How a push gives, by how soon it puts right what is wrong and how little it bounces.
#[derive(Clone, Copy)]
struct Soft {
    rate: f64,
    mass: f64,
    hold: f64,
}

fn soft(hertz: f64, zeta: f64) -> Soft {
    let om = std::f64::consts::TAU * hertz;
    let a = 2.0 * zeta + H * om;
    let b = H * om * a;
    let hold = 1.0 / (1.0 + b);
    Soft { rate: om / a, mass: b * hold, hold }
}

/// Something hard: a box, lying any way, and how it is going along and round.
#[derive(Clone, Copy, Debug)]
pub struct Block {
    /// Which it is, for as long as it is that one.
    pub id: u32,
    pub at: V,
    pub axes: [V; 3],
    pub half: V,
    pub v: V,
    pub w: V,
    /// There is a limit to how hard it holds him off (`SHOVED`): a vehicle.
    pub gives: bool,
}

impl Block {
    /// Standing still.
    pub fn still(id: u32, at: V, axes: [V; 3], half: V) -> Block {
        Block { id, at, axes, half, v: V::ZERO, w: V::ZERO, gives: false }
    }
    /// Where `p` is to it.
    #[inline]
    fn to(&self, p: V) -> V {
        let d = p - self.at;
        v(d.dot(self.axes[0]), d.dot(self.axes[1]), d.dot(self.axes[2]))
    }
    #[inline]
    fn out(&self, a: V) -> V {
        self.axes[0] * a.x + self.axes[1] * a.y + self.axes[2] * a.z
    }
    /// Is anything within `r` of `p` of it, near enough?
    #[inline]
    pub fn near(&self, p: V, r: f64) -> bool {
        let a = self.to(p);
        a.x.abs() < self.half.x + r && a.y.abs() < self.half.y + r && a.z.abs() < self.half.z + r
    }
    /// The way out of it for a ball `r` across the middle at `p`, and how far off its
    /// face that is: less than nought when it is in it. `None` when it is more than
    /// `close` off. `core` is where the middle of whoever's it is stands: what is right
    /// inside comes out on the side he is on. (Out of the nearest face, an arm flung
    /// through a wall fourteen centimetres thick came out in the next room and he hung
    /// there by it.)
    fn met(&self, p: V, r: f64, core: V, close: f64) -> Option<(V, f64)> {
        let a = self.to(p);
        let h = self.half;
        let q = v(a.x.clamp(-h.x, h.x), a.y.clamp(-h.y, h.y), a.z.clamp(-h.z, h.z));
        let d = a - q;
        let l2 = d.len2();
        if l2 > (r + close) * (r + close) {
            return None;
        }
        if l2 > 1e-14 {
            let l = l2.sqrt();
            return Some((self.out(d * (1.0 / l)), l - r));
        }
        let c = self.to(core);
        let mut best = (V::ZERO, f64::INFINITY);
        for his_side in [true, false] {
            for (k, axis) in self.axes.iter().enumerate() {
                let (ak, ck, hk) = match k {
                    0 => (a.x, c.x, h.x),
                    1 => (a.y, c.y, h.y),
                    _ => (a.z, c.z, h.z),
                };
                for side in [-1.0, 1.0] {
                    if his_side && ck * side <= hk {
                        continue;
                    }
                    let deep = hk - ak * side;
                    if deep < best.1 {
                        best = (*axis * side, deep);
                    }
                }
            }
            if best.1 < f64::INFINITY {
                break;
            }
        }
        Some((best.0, -best.1 - r))
    }
    /// How fast the place `p` of it is going.
    #[inline]
    fn going(&self, p: V) -> V {
        self.v + self.w.cross(p - self.at)
    }
}

/// The ground, at the corners of a grid of squares `GRID` across.
pub trait Ground {
    fn corner(&mut self, i: i32, j: i32) -> f64;
}
pub const GRID: f64 = 0.5;

/// How a joint bends.
#[derive(Clone, Copy, Debug)]
enum Bend {
    /// An elbow or a knee: about one axis, and the one way.
    Hinge { a: V, b: V, lo: f64, hi: f64 },
    /// A shoulder, a hip, the waist, the neck: the limb points somewhere in a cone, and
    /// turns so far about its own length. `rest` is the way it pointed when it was not
    /// turned, `ta` and `tb` the same line across it on either side of the joint.
    Ball { cone: V, half: f64, most: f64, rest: V, ta: V, tb: V, twist: f64, most_twist: f64 },
}

/// The end of how far something turns: about which way, how far it has left to go, how
/// easily it turns, and how hard it is being held there.
#[derive(Clone, Copy, Default)]
struct Stop {
    n: V,
    left: f64,
    mass: f64,
    held: f64,
    side: i8,
}

struct Joint {
    a: usize,
    b: usize,
    /// Where it is, from the middle of each of the two; and out in the world, this step.
    la: V,
    lb: V,
    ra: V,
    rb: V,
    bend: Bend,
    /// What it would take to stop it coming apart, and how far apart it is.
    pin: M,
    apart: V,
    /// What it takes to turn the one on the other.
    stiff: M,
    /// How far a hinge is off its axis, about each of two lines across it.
    across: [(V, f64); 2],
    askew: [f64; 2],
    askewed: [f64; 2],
    stops: [Stop; 2],
    /// The pushes, from one step to the next: together, and about.
    pull: V,
    drag: V,
    /// How hard it is to move when he has gone, and how much harder just before that.
    limp: f64,
    tone: f64,
}

pub struct Limb {
    /// He still has it.
    pub there: bool,
    pub mass: f64,
    /// One over its weight, and over how hard it is to turn about each of its axes; the
    /// same out in the world, as it is turned this step.
    im: f64,
    ii: V,
    iw: M,
    /// From the joint at its top to the middle of it, and half its size.
    pub mid: V,
    pub half: V,
    /// +1 if it stands up from its joint, -1 if it hangs from it.
    run: f64,
    /// What of it meets things: balls, from the middle of it.
    balls: Vec<(V, f64)>,
    pub reach: f64,
    /// Where its middle is, how it is turned, how fast it goes and how fast it turns.
    pub x: V,
    pub q: Q,
    pub v: V,
    pub w: V,
    /// As it was a step ago.
    was: (V, Q),
    /// Which of what is about him it is anywhere near, and of those lying by him.
    by: Vec<u16>,
    on: Vec<u16>,
    /// The square of ground it was over last.
    square: (i32, i32, [f64; 4]),
}

impl Limb {
    /// Pushed by `p` at `r` from its middle.
    #[inline]
    fn push(&mut self, r: V, p: V) {
        self.v += p * self.im;
        self.w += self.iw.by(r.cross(p));
    }
    /// How fast the place `r` from its middle is going.
    #[inline]
    fn going(&self, r: V) -> V {
        self.v + self.w.cross(r)
    }
    /// One over what it weighs to something pushing at `r` from its middle, along `n`.
    #[inline]
    fn yields(&self, r: V, n: V) -> f64 {
        let t = r.cross(n);
        self.im + t.dot(self.iw.by(t))
    }
    #[inline]
    fn along(&self) -> V {
        self.q.turn(v(0.0, self.run, 0.0))
    }
    /// The balls it meets things with, from the middle of it.
    pub fn balls(&self) -> &[(V, f64)] {
        &self.balls
    }
    /// Where its joint is, and how it is turned: `k` of the way from the last step to this.
    pub fn shown(&self, k: f64) -> (V, Q) {
        let q = self.was.1.toward(self.q, k);
        let x = self.was.0 + (self.x - self.was.0) * k;
        (x - q.turn(self.mid), q)
    }
}

/// How he is made, a limb at a time: the numbers a script gives (`Fallen.put_together`).
pub struct Made {
    pub up: Option<usize>,
    pub half: V,
    pub mid: V,
    pub mass: f64,
    /// 0 for the one that hangs from nothing, 1 a ball, 2 a hinge.
    pub joint: i32,
    /// A ball's cone, in the frame of the limb it hangs from; the axis a hinge bends
    /// about, when he fell with it straight.
    pub way: V,
    /// How far from the middle of the cone; how far a hinge closes, and how far it always is.
    pub far: f64,
    pub least: f64,
    pub twist: f64,
    /// Its twist is from how it is made; and not, from how he fell.
    pub from_made: bool,
    pub run: f64,
    /// How hard its joint is to move, newton metres: when he is gone, and more than that
    /// as he is hit.
    pub limp: f64,
    pub tone: f64,
    pub balls: Vec<(V, f64)>,
}

/// The limbs of a man, in the order they are kept in everywhere.
pub const LIMBS: usize = 13;

/// How far he goes out from the middle of him, to the front and to the back, with what he
/// has on: at the hips, and at the chest; and how big his head is, in what he wears on it.
#[derive(Clone, Copy, Debug)]
pub struct Girth {
    pub hips: (f64, f64),
    pub chest: (f64, f64),
    pub head: f64,
}

impl Default for Girth {
    fn default() -> Girth {
        Girth { hips: (0.105, 0.115), chest: (0.125, 0.125), head: 0.105 }
    }
}

/// A man: pelvis, torso, head, the two upper arms, the two forearms, the thighs, the
/// shins, the feet, the left one always first. Every limb is taken from the joint at its
/// top, at full stature, with his front to -Z.
///
/// What each weighs is not what it weighs: an arm of two kilos under a chest of twenty-six
/// is more than anybody can solve in the time there is, and it went into the road under
/// him. They are nearer to each other than they are, and together what he is.
pub fn man(g: &Girth) -> Vec<Made> {
    let ball = |x: f64, y: f64, z: f64, r: f64| (v(x, y, z), r);
    // a barrel as thick as he is there, front to back, and as far across as he is wide
    let round = |(front, back): (f64, f64)| {
        let r = ((front + back) * 0.5).clamp(0.09, 0.19);
        (r, (back - front) * 0.5)
    };
    let (hr, hz) = round(g.hips);
    let (cr, cz) = round(g.chest);
    let loose = |up: usize, half: V, mid: V, mass: f64| Made {
        up: Some(up),
        half: half * 0.5,
        mid,
        mass,
        joint: 1,
        way: V::ZERO,
        far: 0.0,
        least: 0.0,
        twist: 0.0,
        from_made: true,
        run: -1.0,
        limp: 1.0,
        tone: 0.0,
        balls: Vec::new(),
    };
    let side = |i: usize| if i == 0 { -1.0 } else { 1.0 };
    let mut out = vec![
        Made {
            up: None,
            joint: 0,
            run: 1.0,
            balls: vec![ball(-0.09, 0.0, hz, hr), ball(0.09, 0.0, hz, hr)],
            ..loose(0, v(0.34, 0.26, 0.22), v(0.0, 0.03, 0.0), 13.0)
        },
        Made {
            way: v(0.0, 0.94, -0.34),
            far: 0.62,
            twist: 0.55,
            run: 1.0,
            limp: 6.0,
            tone: 90.0,
            balls: vec![ball(-0.05, 0.14, cz * 0.6, cr * 0.94), ball(0.05, 0.14, cz * 0.6, cr * 0.94),
                ball(-0.06, 0.34, cz, cr), ball(0.06, 0.34, cz, cr),
                ball(-0.13, 0.42, 0.0, 0.09), ball(0.13, 0.42, 0.0, 0.09)],
            ..loose(0, v(0.38, 0.48, 0.24), v(0.0, 0.25, 0.0), 24.0)
        },
        Made {
            way: v(0.0, 0.985, -0.17),
            far: 0.8,
            twist: 0.9,
            run: 1.0,
            limp: 3.0,
            tone: 9.0,
            balls: vec![ball(0.0, 0.125, 0.0, g.head), ball(0.0, 0.06, -0.035, 0.075)],
            ..loose(1, v(0.24, 0.26, 0.26), v(0.0, 0.12, 0.0), 6.0)
        },
    ];
    for i in 0..2 {
        out.push(Made {
            way: v(side(i) * 0.62, -0.36, -0.62),
            far: 1.85,
            twist: 0.9,
            from_made: false,
            limp: 1.0,
            tone: 12.0,
            balls: vec![ball(0.0, -0.02, 0.0, 0.06), ball(0.0, -0.16, 0.0, 0.055)],
            ..loose(1, v(0.13, 0.32, 0.13), v(0.0, -0.15, 0.0), 3.0)
        });
    }
    for i in 0..2 {
        out.push(Made {
            joint: 2,
            way: v(1.0, 0.0, 0.0),
            far: 2.5,
            from_made: false,
            limp: 0.5,
            tone: 6.0,
            balls: vec![ball(0.0, 0.0, 0.0, 0.05), ball(0.0, -0.12, 0.0, 0.045), ball(0.0, -0.24, 0.0, 0.040),
                ball(0.0, -0.35, 0.0, 0.036)],
            ..loose(3 + i, v(0.11, 0.38, 0.11), v(0.0, -0.17, 0.0), 2.4)
        });
    }
    for i in 0..2 {
        out.push(Made {
            way: v(side(i) * 0.25, -0.75, -0.6),
            far: 1.1,
            twist: 0.5,
            limp: 3.0,
            tone: 50.0,
            balls: vec![ball(0.0, -0.08, 0.0, 0.092), ball(0.0, -0.26, 0.0, 0.08)],
            ..loose(0, v(0.17, 0.44, 0.17), v(0.0, -0.22, 0.0), 6.0)
        });
    }
    // A knee is never quite straight: dead straight it is a prop, and he stood there against
    // a wall like a plank.
    for i in 0..2 {
        out.push(Made {
            joint: 2,
            way: v(-1.0, 0.0, 0.0),
            far: 2.4,
            least: 0.1,
            from_made: false,
            limp: 1.5,
            tone: 40.0,
            balls: vec![ball(0.0, 0.0, 0.0, 0.065), ball(0.0, -0.15, 0.005, 0.058), ball(0.0, -0.30, 0.01, 0.052)],
            ..loose(7 + i, v(0.13, 0.46, 0.13), v(0.0, -0.22, 0.0), 3.6)
        });
    }
    // An ankle is as loose as the rest of him. With his boots fast to his shins he stood
    // there dead, bent over from the hips, until he had made up his mind which way.
    for i in 0..2 {
        out.push(Made {
            way: v(0.0, -0.96, 0.26),
            far: 0.6,
            twist: 0.35,
            limp: 0.6,
            tone: 25.0,
            balls: vec![ball(0.0, -0.042, 0.015, 0.05), ball(0.0, -0.05, -0.07, 0.042), ball(0.0, -0.055, -0.15, 0.037)],
            ..loose(9 + i, v(0.12, 0.10, 0.27), v(0.0, -0.04, -0.06), 2.0)
        });
    }
    out
}

/// Which of a man's limbs do not go through which: a line along each, from its joint, and
/// how near those lines may come.
pub fn man_apart() -> Vec<(usize, usize, V, V, V, V, f64)> {
    let trunk = (v(0.0, 0.10, 0.0), v(0.0, 0.36, 0.0), 0.12);
    let hips = (v(-0.05, 0.02, 0.0), v(0.05, 0.02, 0.0), 0.11);
    let fore = (v(0.0, -0.08, 0.0), v(0.0, -0.34, 0.0), 0.04);
    let thigh = (v(0.0, -0.12, 0.0), v(0.0, -0.40, 0.0), 0.07);
    let shin = (v(0.0, -0.05, 0.0), v(0.0, -0.44, 0.0), 0.05);
    let pair = |a: usize, x: (V, V, f64), b: usize, y: (V, V, f64)| (a, b, x.0, x.1, y.0, y.1, x.2 + y.2);
    vec![pair(5, fore, 1, trunk), pair(6, fore, 1, trunk), pair(5, fore, 0, hips), pair(6, fore, 0, hips),
        pair(7, thigh, 8, thigh), pair(9, shin, 10, shin), pair(9, shin, 8, thigh), pair(10, shin, 7, thigh)]
}

/// Two limbs that do not go through each other: a line along each, and how far apart
/// they stay -- no further than they were when he fell, and then as far as they are thick.
struct Apart {
    a: usize,
    b: usize,
    la: (V, V),
    lb: (V, V),
    far: f64,
    now: f64,
    /// This step's: where they are nearest, which way, how far off, how easily parted.
    ra: V,
    rb: V,
    n: V,
    gap: f64,
    mass: f64,
    press: f64,
}

/// A place where he touches something.
#[derive(Clone, Copy)]
struct Touch {
    limb: u16,
    /// Which ball of him, and what it is against: to find it again the next step.
    ball: u16,
    on: u32,
    r: V,
    n: V,
    t: V,
    s: V,
    gap: f64,
    /// How fast what he touches is going there.
    u: V,
    grip: f64,
    /// How hard it can press him at the most.
    most: f64,
    mn: f64,
    mt: f64,
    ms: f64,
    press: f64,
    drag: (f64, f64),
}

/// The ground, and those lying by him, as something he touches.
const GROUND: u32 = u32::MAX;
const OTHERS: u32 = 0x8000_0000;

pub struct Body {
    pub limbs: Vec<Limb>,
    joints: Vec<Joint>,
    apart: Vec<Apart>,
    touches: Vec<Touch>,
    touched: Vec<Touch>,
    /// What there is round him, and those lying by him; and which of it he is let through.
    pub blocks: Vec<Block>,
    through: Vec<u32>,
    pub others: Vec<(V, f64)>,
    /// Which way he falls, and how fast; how high the water stands.
    pub pull: V,
    pub sea: f64,
    /// How long he has been falling, and how much of a step is still owed him.
    pub age: f64,
    due: f64,
    /// How much was left in him when he was hit: none, and he drops.
    pub tone: f64,
    /// How long he has lain still, and where he was when that was last looked at; and how
    /// many times he was found to be standing.
    quiet: f64,
    asked: u8,
    since: f64,
    marks: Vec<(V, Q)>,
    pub awake: bool,
}

/// Two of them at once.
#[inline]
fn two(limbs: &mut [Limb], a: usize, b: usize) -> (&mut Limb, &mut Limb) {
    if a < b {
        let (l, r) = limbs.split_at_mut(b);
        (&mut l[a], &mut r[0])
    } else {
        let (l, r) = limbs.split_at_mut(a);
        (&mut r[0], &mut l[b])
    }
}

/// How far it is about `n` from `a` round to `b`.
#[inline]
fn round(n: V, a: V, b: V) -> f64 {
    a.cross(b).dot(n).atan2(a.dot(b))
}

/// How far a limb is turned about its own length from where it was made to be, and
/// about what: `a` and `b` how the two sides of its joint are turned.
fn twisted(bend: &Bend, a: Q, b: Q, run: f64) -> Option<(V, f64)> {
    let Bend::Ball { rest, ta, tb, .. } = bend else { return None };
    let n = a.turn(*rest) + b.turn(v(0.0, run, 0.0));
    // (folded right back on itself, there is no telling)
    if n.len2() < 0.1 {
        return None;
    }
    let n = n.unit(V::ZERO);
    let (p, q) = (a.turn(*ta), b.turn(*tb));
    let (p, q) = (p - n * p.dot(n), q - n * q.dot(n));
    if p.len2() < 0.02 || q.len2() < 0.02 {
        return None;
    }
    Some((n, round(n, p, q)))
}

/// One over how easily the one turns on the other about `n`.
#[inline]
fn hard(a: &Limb, b: &Limb, n: V) -> f64 {
    1.0 / (n.dot(a.iw.by(n)) + n.dot(b.iw.by(n))).max(1e-9)
}

impl Stop {
    /// Set where it is this step.
    fn at(&mut self, a: &Limb, b: &Limb, n: V, left: f64, side: i8) {
        if side != self.side {
            self.held = 0.0;
            self.side = side;
        }
        self.n = n;
        self.left = left;
        self.mass = hard(a, b, n);
    }
    fn away(&mut self) {
        self.held = 0.0;
        self.left = 1e9;
    }
    #[inline]
    fn turn(&self, a: &mut Limb, b: &mut Limb, by: f64) {
        a.w += a.iw.by(self.n) * by;
        b.w -= b.iw.by(self.n) * by;
    }
    #[inline]
    fn hold(&mut self, a: &mut Limb, b: &mut Limb, give: Option<&Soft>) {
        if self.left > 0.5 {
            return;
        }
        let off = (a.w - b.w).dot(self.n);
        let (bias, mass, hold) = stop(self.left, give, BACK);
        let now = (self.held - self.mass * mass * (off + bias) - hold * self.held).max(0.0);
        self.turn(a, b, now - self.held);
        self.held = now;
    }
}

/// What is to be made of something `left` from where it stops, or past it.
#[inline]
fn stop(left: f64, give: Option<&Soft>, most: f64) -> (f64, f64, f64) {
    if left > 0.0 {
        return (left / H, 1.0, 0.0);
    }
    match give {
        Some(s) => ((s.rate * left).max(-most), s.mass, s.hold),
        None => (0.0, 1.0, 0.0),
    }
}

impl Joint {
    /// Where it is this step, what it weighs to be moved, and what it was pushed by in
    /// the last one, again.
    fn begin(&mut self, a: &mut Limb, b: &mut Limb) {
        self.ra = a.q.turn(self.la);
        self.rb = b.q.turn(self.lb);
        self.apart = b.x + self.rb - a.x - self.ra;
        let im = a.im + b.im;
        // (what turning each of them does to a push on it, axis by axis)
        let yields = |r: V, iw: &M, e: V| iw.by(r.cross(e)).cross(r);
        let row = |e: V| e * im + yields(self.ra, &a.iw, e) + yields(self.rb, &b.iw, e);
        self.pin = M([row(v(1.0, 0.0, 0.0)), row(v(0.0, 1.0, 0.0)), row(v(0.0, 0.0, 1.0))]).undone();
        self.stiff = a.iw.and(&b.iw).undone();
        match &mut self.bend {
            Bend::Hinge { a: na, b: nb, lo, hi } => {
                let n = a.q.turn(*na);
                let off = n.cross(b.q.turn(*nb));
                let e = n.across();
                for (k, e) in [e, n.cross(e)].into_iter().enumerate() {
                    self.across[k] = (e, hard(a, b, e));
                    self.askew[k] = off.dot(e);
                }
                let is = round(n, a.along(), b.along());
                self.stops[0].at(a, b, n, *hi - is, 1);
                self.stops[1].at(a, b, -n, is - *lo, 1);
            }
            Bend::Ball { cone, half, most, .. } => {
                *half = (*half - EASE * H).max(*most);
                let (c, d) = (a.q.turn(*cone), b.along());
                let is = c.dot(d).clamp(-1.0, 1.0).acos();
                self.stops[0].at(a, b, c.cross(d).unit(c.across()), *half - is, 1);
                let is = twisted(&self.bend, a.q, b.q, b.run);
                if let (Some((n, is)), Bend::Ball { twist, most_twist, .. }) = (is, &mut self.bend) {
                    *twist = (*twist - EASE * H).max(*most_twist);
                    if is >= 0.0 {
                        self.stops[1].at(a, b, n, *twist - is, 1);
                    } else {
                        self.stops[1].at(a, b, -n, *twist + is, -1);
                    }
                } else {
                    self.stops[1].away();
                }
            }
        }
        // again
        a.push(self.ra, -self.pull);
        b.push(self.rb, self.pull);
        a.w -= a.iw.by(self.drag);
        b.w += b.iw.by(self.drag);
        if matches!(self.bend, Bend::Hinge { .. }) {
            for k in 0..2 {
                let t = self.across[k].0 * self.askewed[k];
                a.w -= a.iw.by(t);
                b.w += b.iw.by(t);
            }
        }
        for s in &self.stops {
            s.turn(a, b, s.held);
        }
    }

    /// Held together, held to how it bends, and hard to bend. `give`: put right a little
    /// of what it is out by; without, only stopped from getting any further out.
    fn hold(&mut self, a: &mut Limb, b: &mut Limb, give: Option<&Soft>, tone: f64) {
        // how hard he is to bend: flesh, and what is left in him of holding himself up
        let most = (self.limp * (1.0 + 0.75 * (b.w - a.w).len()) + self.tone * tone) * H;
        let was = self.drag;
        self.drag = (was - self.stiff.by(b.w - a.w)).held(most);
        let t = self.drag - was;
        a.w -= a.iw.by(t);
        b.w += b.iw.by(t);
        if matches!(self.bend, Bend::Hinge { .. }) {
            for k in 0..2 {
                let (e, mass) = self.across[k];
                let (bias, soft, hold) = match give {
                    Some(s) => ((s.rate * self.askew[k]).clamp(-BACK, BACK), s.mass, s.hold),
                    None => (0.0, 1.0, 0.0),
                };
                let by = -mass * soft * ((b.w - a.w).dot(e) + bias) - hold * self.askewed[k];
                self.askewed[k] += by;
                a.w -= a.iw.by(e) * by;
                b.w += b.iw.by(e) * by;
            }
        }
        for s in &mut self.stops {
            s.hold(a, b, give);
        }
        let off = b.going(self.rb) - a.going(self.ra);
        let (bias, soft, hold) = match give {
            Some(s) => ((self.apart * s.rate).held(OUT * 2.0), s.mass, s.hold),
            None => (V::ZERO, 1.0, 0.0),
        };
        let by = -(self.pin.by(off + bias) * soft) - self.pull * hold;
        self.pull += by;
        a.push(self.ra, -by);
        b.push(self.rb, by);
    }
}

impl Apart {
    /// Where the two lines come nearest: from the middle of each limb, and which way.
    fn near(&self, a: &Limb, b: &Limb) -> (V, V, V) {
        let (p, p1) = (a.x + a.q.turn(self.la.0), a.x + a.q.turn(self.la.1));
        let (q, q1) = (b.x + b.q.turn(self.lb.0), b.x + b.q.turn(self.lb.1));
        let (d1, d2, r) = (p1 - p, q1 - q, p - q);
        let (e1, e2) = (d1.len2().max(1e-9), d2.len2().max(1e-9));
        let (c, f, g) = (d1.dot(r), d2.dot(r), d1.dot(d2));
        let den = e1 * e2 - g * g;
        let mut s = if den > 1e-9 { ((g * f - c * e2) / den).clamp(0.0, 1.0) } else { 0.5 };
        let t = ((g * s + f) / e2).clamp(0.0, 1.0);
        s = ((g * t - c) / e1).clamp(0.0, 1.0);
        let (pa, pb) = (p + d1 * s, q + d2 * t);
        (pa - a.x, pb - b.x, pb - pa)
    }

    fn begin(&mut self, a: &mut Limb, b: &mut Limb) {
        // let out of each other slowly, if they were in each other when he fell
        self.now = (self.now + 0.4 * H).min(self.far);
        self.gap = 1e9;
        let far = a.reach + b.reach;
        let d = b.x - a.x;
        if d.len2() < far * far {
            let (ra, rb, d) = self.near(a, b);
            let is = d.len();
            if is < self.now + CLOSE && is > 1e-6 {
                self.n = d * (1.0 / is);
                self.ra = ra;
                self.rb = rb;
                self.gap = is - self.now;
                self.mass = 1.0 / (a.yields(ra, self.n) + b.yields(rb, self.n));
                a.push(ra, self.n * -self.press);
                b.push(rb, self.n * self.press);
                return;
            }
        }
        self.press = 0.0;
    }

    fn hold(&mut self, a: &mut Limb, b: &mut Limb, give: Option<&Soft>) {
        if self.gap > CLOSE {
            return;
        }
        let off = (b.going(self.rb) - a.going(self.ra)).dot(self.n);
        let (bias, mass, hold) = stop(self.gap, give, OUT);
        let now = (self.press - self.mass * mass * (off + bias) - hold * self.press).max(0.0);
        let by = self.n * (now - self.press);
        self.press = now;
        a.push(self.ra, -by);
        b.push(self.rb, by);
    }
}

impl Touch {
    #[inline]
    fn hold(&mut self, l: &mut Limb, give: Option<&Soft>) {
        let off = (l.going(self.r) - self.u).dot(self.n);
        let (bias, mass, hold) = stop(self.gap, give, OUT);
        let now = (self.press - self.mn * mass * (off + bias) - hold * self.press).clamp(0.0, self.most);
        l.push(self.r, self.n * (now - self.press));
        self.press = now;
        // and what it slides
        let off = l.going(self.r) - self.u;
        let was = self.drag;
        let mut now = (was.0 - self.mt * off.dot(self.t), was.1 - self.ms * off.dot(self.s));
        let most = self.grip * self.press;
        let is = now.0.hypot(now.1);
        if is > most {
            let k = if is > 1e-12 { most / is } else { 0.0 };
            now = (now.0 * k, now.1 * k);
        }
        l.push(self.r, self.t * (now.0 - was.0) + self.s * (now.1 - was.1));
        self.drag = now;
    }
}

impl Body {
    /// `at`: where each limb's joint is, and how it is turned. `size`: how big he is
    /// against what he is made as. `gone`: which he no longer has. `apart`: pairs of
    /// limbs, a line along each from its joint, and how near those lines may come.
    pub fn new(made: &[Made], at: &[(V, Q)], size: f64, gone: &[bool], apart: &[(usize, usize, V, V, V, V, f64)],
            vel: V) -> Body {
        let limbs: Vec<Limb> = made
            .iter()
            .zip(at)
            .enumerate()
            .map(|(i, (m, (joint, q)))| {
                let mid = m.mid * size;
                let half = m.half * size;
                let x = *joint + q.turn(mid);
                // a box's, and none of it easier to turn about its length than a third
                // of what it is across: there is an arm in the sleeve
                let s = half.times(half) * (m.mass / 3.0);
                let i3 = v(s.y + s.z, s.x + s.z, s.x + s.y);
                let least = i3.x.max(i3.y).max(i3.z) * 0.33;
                let ii = v(1.0 / i3.x.max(least), 1.0 / i3.y.max(least), 1.0 / i3.z.max(least));
                let balls: Vec<(V, f64)> = m.balls.iter().map(|(p, r)| (*p * size - mid, r * size)).collect();
                let reach = balls.iter().map(|(p, r)| p.len() + r).fold(half.len(), f64::max);
                Limb {
                    there: !gone.get(i).copied().unwrap_or(false),
                    mass: m.mass,
                    im: 1.0 / m.mass,
                    ii,
                    iw: M::about(*q, ii),
                    mid,
                    half,
                    run: m.run,
                    balls,
                    reach,
                    x,
                    q: *q,
                    v: vel,
                    w: V::ZERO,
                    was: (x, *q),
                    by: Vec::new(),
                    on: Vec::new(),
                    square: (i32::MIN, 0, [0.0; 4]),
                }
            })
            .collect();
        let mut joints = Vec::new();
        for (b, m) in made.iter().enumerate() {
            let Some(a) = m.up else { continue };
            if !limbs[a].there || !limbs[b].there {
                continue;
            }
            let (la, lb) = (&limbs[a], &limbs[b]);
            let pin = at[b].0;
            joints.push(Joint {
                a,
                b,
                la: la.q.back(pin - la.x),
                lb: lb.q.back(pin - lb.x),
                ra: V::ZERO,
                rb: V::ZERO,
                bend: Body::bend(m, la, lb),
                pin: M::default(),
                apart: V::ZERO,
                stiff: M::default(),
                across: [(V::ZERO, 0.0); 2],
                askew: [0.0; 2],
                askewed: [0.0; 2],
                stops: [Stop::default(); 2],
                pull: V::ZERO,
                drag: V::ZERO,
                limp: m.limp,
                tone: m.tone,
            });
        }
        let line = |l: &Limb, p: V| p * size - l.mid;
        let apart = apart
            .iter()
            .filter(|p| limbs[p.0].there && limbs[p.1].there)
            .map(|(a, b, a0, a1, b0, b1, far)| {
                let (l, m) = (&limbs[*a], &limbs[*b]);
                let mut p = Apart {
                    a: *a,
                    b: *b,
                    la: (line(l, *a0), line(l, *a1)),
                    lb: (line(m, *b0), line(m, *b1)),
                    far: far * size,
                    now: 0.0,
                    ra: V::ZERO,
                    rb: V::ZERO,
                    n: V::ZERO,
                    gap: 1e9,
                    mass: 0.0,
                    press: 0.0,
                };
                p.now = p.near(l, m).2.len().min(p.far);
                p
            })
            .collect();
        let marks = limbs.iter().map(|l| (l.x, l.q)).collect();
        Body {
            limbs,
            joints,
            apart,
            touches: Vec::new(),
            touched: Vec::new(),
            blocks: Vec::new(),
            through: Vec::new(),
            others: Vec::new(),
            pull: v(0.0, -9.81, 0.0),
            sea: -1e9,
            age: 0.0,
            due: 0.0,
            tone: 1.0,
            quiet: 0.0,
            asked: 0,
            since: 0.0,
            marks,
            awake: true,
        }
    }

    /// How the joint between two limbs bends, as they are now.
    fn bend(m: &Made, a: &Limb, b: &Limb) -> Bend {
        let (da, db) = (a.along(), b.along());
        if m.joint == 2 {
            // About the way it is bent now. The figure's arms are turned however they had
            // to be to put his hands where they were, so it is no use going by the frame of
            // the upper one unless he fell with it straight.
            let bent = da.cross(db);
            let own = a.q.turn(m.way);
            let n = if bent.len() > 0.2 {
                bent.unit(own)
            } else if bent.dot(own) < -0.03 {
                -own
            } else {
                own
            };
            let n = (n - da * n.dot(da)).unit(da.across());
            let is = round(n, da, db);
            return Bend::Hinge { a: a.q.back(n), b: b.q.back(n), lo: m.least, hi: is.max(m.far) };
        }
        let cone = m.way.unit(v(0.0, a.run, 0.0));
        let half = a.q.turn(cone).dot(db).clamp(-1.0, 1.0).acos();
        let side = v(1.0, 0.0, 0.0);
        let (rest, ta) = if m.from_made {
            (v(0.0, b.run, 0.0), side)
        } else {
            (a.q.back(db), a.q.back(b.q.turn(side)))
        };
        let mut bend = Bend::Ball { cone, half: half.max(m.far), most: m.far, rest, ta, tb: side, twist: m.twist,
            most_twist: m.twist };
        let is = twisted(&bend, a.q, b.q, b.run).map_or(0.0, |t| t.1.abs());
        if let Bend::Ball { twist, .. } = &mut bend {
            *twist = twist.max(is);
        }
        bend
    }

    /// The one that everything else hangs from, or as near to it as he still has.
    pub fn core(&self) -> usize {
        self.limbs.iter().position(|l| l.there).unwrap_or(0)
    }

    pub fn wake(&mut self) {
        self.awake = true;
        self.quiet = 0.0;
        self.since = 0.0;
        for (m, l) in self.marks.iter_mut().zip(&self.limbs) {
            *m = (l.x, l.q);
        }
    }

    /// How much of a step it is since the last one.
    pub fn between(&self) -> f64 {
        if self.awake { (self.due / H).clamp(0.0, 1.0) } else { 1.0 }
    }

    /// Whether `dt` more brings a step due: what is round him has to be looked up first.
    pub fn is_due(&self, dt: f64) -> bool {
        self.due + dt >= H
    }

    /// `dt` of the game's time has gone by. Is he still moving?
    pub fn go_on(&mut self, dt: f64, ground: &mut impl Ground) -> bool {
        if !self.awake {
            return false;
        }
        self.due += dt.min(0.1);
        while self.due >= H {
            self.due -= H;
            self.step(ground);
            if !self.awake {
                self.due = 0.0;
                return false;
            }
        }
        true
    }

    /// Which of what is about him each limb is near enough to meet in the next `dt`.
    ///
    /// What the middle of him is inside of is nothing to him until he is out of it: a
    /// hedge whose box is put down round a man lying there, or the floor of a storey. Each
    /// limb found its own way out of it, and they are not all the same way.
    pub fn look_about(&mut self, dt: f64) {
        let core = self.core();
        let (blocks, limbs, had) = (&self.blocks, &mut self.limbs, std::mem::take(&mut self.through));
        for b in blocks {
            let in_it = |k: usize| limbs.get(k).is_some_and(|l| l.there && b.near(l.x, -0.02));
            let still = |l: &Limb| l.there && l.balls.iter().any(|(c, r)| b.near(l.x + l.q.turn(*c), *r));
            if if had.contains(&b.id) { limbs.iter().any(still) } else { in_it(core) || in_it(1) } {
                self.through.push(b.id);
            }
        }
        for l in limbs.iter_mut().filter(|l| l.there) {
            let r = l.reach + 0.05 + (l.v.len() + 4.0) * dt;
            l.by.clear();
            for (i, b) in blocks.iter().enumerate() {
                if b.near(l.x, r + b.v.len() * dt) && !self.through.contains(&b.id) {
                    l.by.push(i as u16);
                }
            }
            l.on.clear();
            for (i, (at, or)) in self.others.iter().enumerate() {
                if (l.x - *at).len2() < (r + or) * (r + or) {
                    l.on.push(i as u16);
                }
            }
        }
    }

    fn step(&mut self, ground: &mut impl Ground) {
        self.age += H;
        let pull = self.pull;
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            l.was = (l.x, l.q);
            l.iw = M::about(l.q, l.ii);
            l.v += pull * H;
            // in the water he is held up by it, and it is thick: the thicker the faster
            // he goes into it
            let under = ((self.sea - l.x.y) / 0.2 + 0.5).clamp(0.0, 1.0);
            if under > 0.0 {
                l.v -= pull * (1.16 * under * H);
                l.v = l.v * (1.0 - (2.5 + 0.8 * l.v.len()) * under * H);
                l.w = l.w * (1.0 - 3.0 * under * H);
            }
            l.v = l.v * (1.0 - AIR * H);
            l.w = l.w * (1.0 - AIR_TURN * H);
        }
        self.feel(ground);
        let tone = self.tone * (-self.age / TONE_FOR).exp();
        let (joint, touch) = (soft(120.0, 5.0), soft(120.0, 10.0));
        let limbs = &mut self.limbs;
        for j in &mut self.joints {
            let (a, b) = two(limbs, j.a, j.b);
            j.begin(a, b);
        }
        for p in &mut self.apart {
            let (a, b) = two(limbs, p.a, p.b);
            p.begin(a, b);
        }
        for t in &self.touches {
            limbs[t.limb as usize].push(t.r, t.n * t.press + t.t * t.drag.0 + t.s * t.drag.1);
        }
        // what is wrong put right a little, and he is moved on; and then again without
        // that, so that what was put right has not made him any faster
        for give in [true, false] {
            for _ in 0..if give { PASSES } else { 1 } {
                for j in &mut self.joints {
                    let (a, b) = two(limbs, j.a, j.b);
                    j.hold(a, b, give.then_some(&joint), tone);
                }
                for p in &mut self.apart {
                    let (a, b) = two(limbs, p.a, p.b);
                    p.hold(a, b, give.then_some(&touch));
                }
                for t in &mut self.touches {
                    t.hold(&mut limbs[t.limb as usize], give.then_some(&touch));
                }
            }
            if !give {
                break;
            }
            for l in limbs.iter_mut().filter(|l| l.there) {
                l.x += l.v * H;
                l.q = l.q.turned(l.w * H);
            }
            for t in &mut self.touches {
                let l = &limbs[t.limb as usize];
                t.gap += (l.going(t.r) - t.u).dot(t.n) * H;
            }
            for p in &mut self.apart {
                p.gap += (limbs[p.b].going(p.rb) - limbs[p.a].going(p.ra)).dot(p.n) * H;
            }
            for j in &mut self.joints {
                let off = limbs[j.a].w - limbs[j.b].w;
                for s in &mut j.stops {
                    s.left += off.dot(s.n) * H;
                }
            }
        }
        for t in &self.touches {
            let l = &mut self.limbs[t.limb as usize];
            let about = l.iw.undone().by(l.w).held(ROLLS * t.press);
            l.w -= l.iw.by(about);
        }
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            l.v = l.v.held(FASTEST);
            let own = l.along();
            let roll = l.w.dot(own);
            l.w = (l.w + own * (roll.clamp(-FASTEST_ROLL, FASTEST_ROLL) - roll)).held(FASTEST_TURN);
        }
        for b in self.blocks.iter_mut().filter(|b| b.v != V::ZERO) {
            b.at += b.v * H;
        }
        self.settle(ground);
    }

    /// Everything he touches, or is about to.
    fn feel(&mut self, ground: &mut impl Ground) {
        std::mem::swap(&mut self.touches, &mut self.touched);
        self.touches.clear();
        let core = self.limbs[self.core()].x;
        let (blocks, others, old, out) = (&self.blocks, &self.others, &self.touched, &mut self.touches);
        let mut from = 0;
        let mut add = |l: &Limb, i: usize, k: usize, on: u32, r: V, n: V, gap: f64, u: V, gives: bool| {
            let t = n.across();
            let s = n.cross(t);
            // the same place as in the last step: they come in the same order
            let is = |o: &Touch| o.limb as usize == i && o.ball as usize == k && o.on == on;
            let had = old[from..].iter().position(is).map(|p| p + from).or_else(|| old.iter().position(is));
            let (press, drag) = match had {
                Some(p) => {
                    from = p + 1;
                    let o = &old[p];
                    let f = o.t * o.drag.0 + o.s * o.drag.1;
                    (o.press, (f.dot(t), f.dot(s)))
                }
                None => (0.0, (0.0, 0.0)),
            };
            out.push(Touch {
                limb: i as u16,
                ball: k as u16,
                on,
                r,
                n,
                t,
                s,
                gap,
                u,
                grip: GRIP * (LEANT + (1.0 - LEANT) * n.y.abs()),
                most: if n.y < -0.3 {
                    UNDER
                } else if gives && n.y < 0.5 {
                    SHOVED
                } else {
                    f64::INFINITY
                },
                mn: 1.0 / l.yields(r, n),
                mt: 1.0 / l.yields(r, t),
                ms: 1.0 / l.yields(r, s),
                press,
                drag,
            });
        };
        for (i, l) in self.limbs.iter_mut().enumerate().filter(|(_, l)| l.there) {
            let close = CLOSE + l.v.len() * H;
            for b in &l.by {
                let b = &blocks[*b as usize];
                let close = close + b.v.len() * H;
                if !b.near(l.x, l.reach + close) {
                    continue;
                }
                for k in 0..l.balls.len() {
                    let (c, r) = l.balls[k];
                    let arm = l.q.turn(c);
                    let p = l.x + arm;
                    if let Some((n, gap)) = b.met(p, r, core, close) {
                        let at = arm - n * r;
                        add(l, i, k, b.id, at, n, gap, b.going(l.x + at), b.gives);
                    }
                }
            }
            for o in &l.on {
                let (at, or) = &others[*o as usize];
                let far = l.reach + or + close;
                if (l.x - *at).len2() > far * far {
                    continue;
                }
                for k in 0..l.balls.len() {
                    let (c, r) = l.balls[k];
                    let arm = l.q.turn(c);
                    let d = l.x + arm - *at;
                    let gap = d.len() - r - or;
                    if gap < close {
                        let n = d.unit(v(0.0, 1.0, 0.0));
                        add(l, i, k, OTHERS + *o as u32, arm - n * r, n, gap, V::ZERO, false);
                    }
                }
            }
            // the ground last: whatever is seen to last has the last word
            for k in 0..l.balls.len() {
                let (c, r) = l.balls[k];
                let arm = l.q.turn(c);
                let p = l.x + arm;
                if let Some((n, gap)) = l.over(ground, p, r, close) {
                    add(l, i, k, GROUND, arm - n * r, n, gap, V::ZERO, false);
                }
            }
        }
    }

    /// Has he come to rest?
    fn settle(&mut self, ground: &mut impl Ground) {
        self.since += H;
        if self.since < REST_FOR {
            return;
        }
        self.since = 0.0;
        let mut stirs = false;
        for (m, l) in self.marks.iter_mut().zip(&self.limbs) {
            if l.there && ((l.x - m.0).len() > REST_WAY || l.q.apart(m.1) > REST_TURN) {
                stirs = true;
            }
            *m = (l.x, l.q);
        }
        if stirs {
            self.quiet = 0.0;
            return;
        }
        self.quiet += REST_FOR;
        // on his feet still, leant on something, and nothing under him: his knees go
        let core = self.core();
        let l = &mut self.limbs[core];
        let up = l.x.y - l.under(ground, l.x);
        let on = |t: &Touch| t.press > 0.0 && t.n.y > 0.5 && matches!(t.limb, 0 | 1 | 7 | 8);
        let stands = up > 0.4 && !self.touches.iter().any(on);
        if stands && self.asked < 6 {
            self.asked += 1;
            self.quiet = 0.0;
            for k in [9, 10] {
                self.give(k, 3.0);
            }
            return;
        }
        if self.quiet >= if stands { 4.0 * REST_FOR } else { REST_FOR } {
            self.awake = false;
            for l in &mut self.limbs {
                l.v = V::ZERO;
                l.w = V::ZERO;
                l.was = (l.x, l.q);
            }
        }
    }

    // -------------------------------------------------------------- hit and thrown

    /// How heavy he is, where the middle of him is, how fast that is going, and what he
    /// is like to turn, all of him as one piece.
    fn whole(&self) -> (f64, V, V, M) {
        let mut mass = 0.0;
        let (mut at, mut going) = (V::ZERO, V::ZERO);
        for l in self.limbs.iter().filter(|l| l.there) {
            mass += l.mass;
            at += l.x * l.mass;
            going += l.v * l.mass;
        }
        let mass = mass.max(1e-6);
        let (at, going) = (at * (1.0 / mass), going * (1.0 / mass));
        let mut turns = M::default();
        for l in self.limbs.iter().filter(|l| l.there) {
            let d = l.x - at;
            let own = M::about(l.q, v(1.0 / l.ii.x, 1.0 / l.ii.y, 1.0 / l.ii.z));
            let row = |e: V, x: f64| (e * d.len2() - d * x) * l.mass;
            let far = M([row(v(1.0, 0.0, 0.0), d.x), row(v(0.0, 1.0, 0.0), d.y), row(v(0.0, 0.0, 1.0), d.z)]);
            turns = turns.and(&own).and(&far);
        }
        (mass, at, going, turns)
    }

    /// Hit in limb `k`, at `at`, by `push` newton seconds. `firm` of it goes into the
    /// whole of him, as if he were one stiff piece, and moves and turns him about the
    /// middle of him by where it hit him: a round in the chest puts him on his back, one
    /// in the shin takes his legs away. What is left goes into the limb.
    ///
    /// All of it into the limb, as it would be, is a body that jerks and does not move:
    /// what the joints hand on is spent on the way.
    pub fn strike(&mut self, k: usize, at: V, push: V, firm: f64) {
        if k >= self.limbs.len() || !self.limbs[k].there {
            return;
        }
        let (mass, mid, going, turns) = self.whole();
        let way = push.unit(V::ZERO);
        // each round of a burst less than the last, up to as fast as a man is thrown at
        // all; and half as much of it once he is down, with the road to hold him
        let core = self.core();
        let down = self.touches.iter().any(|t| t.limb as usize == core && t.press > 0.0);
        let left = (1.0 - going.dot(way).max(0.0) / THROWN).clamp(0.0, 1.0) * if down { 0.5 } else { 1.0 };
        let by = push * (firm * left);
        let back = turns.undone();
        let spin = back.by((at - mid).cross(by)).held(SPUN);
        let mut round = V::ZERO;
        for l in self.limbs.iter().filter(|l| l.there) {
            round += M::about(l.q, v(1.0 / l.ii.x, 1.0 / l.ii.y, 1.0 / l.ii.z)).by(l.w);
            round += (l.x - mid).cross(l.v) * l.mass;
        }
        let turning = back.by(round).dot(spin.unit(V::ZERO)).max(0.0);
        let spin = spin * (1.0 - turning / (SPUN * 1.4)).clamp(0.0, 1.0);
        let along = (by * (1.0 / mass)).held(THROWN);
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            l.v += along + spin.cross(l.x - mid);
            l.w += spin;
        }
        // (and the limb no further ahead of the rest of him than it can be: a shotgun's
        // pellets all come at once)
        let l = &mut self.limbs[k];
        let own = push * (1.0 - firm);
        let ahead = (l.v - going).dot(way).max(0.0);
        l.v += (own * l.im).held(3.0) * (1.0 - ahead / 6.0).max(0.0);
        l.w += M::about(l.q, l.ii).by((at - l.x).cross(own)).held(6.0);
        self.wake();
    }

    /// Something has gone off at `at` that is felt out to `reach`: away from it at `throw`
    /// close to, and `lift` upward, the nearer the harder. Has it moved him?
    pub fn gust(&mut self, at: V, reach: f64, throw: f64, lift: f64) -> bool {
        let up = -self.pull.unit(v(0.0, -1.0, 0.0));
        let mut any = false;
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            let d = l.x - at;
            let far = d.len();
            if far >= reach {
                continue;
            }
            let near = (1.0 - far / reach) * (1.0 - far / reach);
            let to = (d.unit(up) * throw + up * lift) * near;
            let fast = to.len();
            if fast < 0.05 {
                continue;
            }
            // up to that, and not on top of what the last one gave him
            let way = to * (1.0 / fast);
            l.v += way * (fast - l.v.dot(way)).clamp(0.0, fast);
            any = true;
        }
        if any {
            self.wake();
        }
        any
    }

    /// Set going, all of him as one: so fast, and turning so.
    pub fn sent(&mut self, along: V, round: V) {
        let (_, mid, _, _) = self.whole();
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            l.v += along + round.cross(l.x - mid);
            l.w += round;
        }
        self.wake();
    }

    /// Limb `k` bends at its joint, so fast: a knee gives.
    pub fn give(&mut self, k: usize, fast: f64) {
        let Some(j) = self.joints.iter().find(|j| j.b == k) else { return };
        let Bend::Hinge { a: n, .. } = j.bend else { return };
        let (a, b) = two(&mut self.limbs, j.a, j.b);
        let n = a.q.turn(n);
        a.w -= n * (fast * 0.5);
        b.w += n * (fast * 0.5);
    }

    /// Carried off, all of him, by whatever he is lying on: `turn` about the world's
    /// middle, and then `along`.
    pub fn carried(&mut self, turn: Q, along: V) {
        for l in &mut self.limbs {
            for (x, q) in [(&mut l.x, &mut l.q), (&mut l.was.0, &mut l.was.1)] {
                *x = turn.turn(*x) + along;
                *q = turn.after(*q).unit();
            }
            l.v = turn.turn(l.v);
            l.w = turn.turn(l.w);
            l.square.0 = i32::MIN;
        }
        for m in &mut self.marks {
            *m = (turn.turn(m.0) + along, turn.after(m.1).unit());
        }
        for j in &mut self.joints {
            j.pull = turn.turn(j.pull);
            j.drag = turn.turn(j.drag);
        }
        self.touches.clear();
        self.blocks.clear();
        self.others.clear();
        for l in &mut self.limbs {
            l.by.clear();
            l.on.clear();
        }
    }

    /// The ground under him is not what it was.
    pub fn forget_ground(&mut self) {
        for l in &mut self.limbs {
            l.square.0 = i32::MIN;
        }
    }

    /// How far any of him is in the ground.
    pub fn deepest(&mut self, ground: &mut impl Ground) -> f64 {
        let mut most = 0.0f64;
        for l in self.limbs.iter_mut().filter(|l| l.there) {
            for k in 0..l.balls.len() {
                let (c, r) = l.balls[k];
                let p = l.x + l.q.turn(c);
                most = most.max(r - p.y + l.under(ground, p));
            }
        }
        most
    }

    /// How far apart the two sides of any of his joints are.
    pub fn loosest(&self) -> f64 {
        self.joints
            .iter()
            .map(|j| {
                let (a, b) = (&self.limbs[j.a], &self.limbs[j.b]);
                (a.x + a.q.turn(j.la) - b.x - b.q.turn(j.lb)).len()
            })
            .fold(0.0, f64::max)
    }
}

/// How fast a man is ever thrown by being shot, and how fast he is ever turned by it.
const THROWN: f64 = 3.4;
const SPUN: f64 = 4.5;

impl Limb {
    /// How high the ground is at `p`.
    fn under(&mut self, ground: &mut impl Ground, p: V) -> f64 {
        let (h, _, _) = self.lies(ground, p);
        h
    }

    /// The ground at `p`: how high, and how it slopes either way.
    #[inline]
    fn lies(&mut self, ground: &mut impl Ground, p: V) -> (f64, f64, f64) {
        let (gx, gz) = (p.x / GRID, p.z / GRID);
        let (i, j) = (gx.floor(), gz.floor());
        let (fx, fz) = (gx - i, gz - j);
        let (i, j) = (i as i32, j as i32);
        if self.square.0 != i || self.square.1 != j {
            self.square = (i, j, [ground.corner(i, j), ground.corner(i + 1, j), ground.corner(i, j + 1),
                ground.corner(i + 1, j + 1)]);
        }
        let [a, b, c, d] = self.square.2;
        let (n, s) = (a + (b - a) * fx, c + (d - c) * fx);
        (n + (s - n) * fz, ((b - a) * (1.0 - fz) + (d - c) * fz) / GRID, (s - n) / GRID)
    }

    /// Whether a ball `r` across the middle at `p` is in the ground, or within `close` of
    /// it: which way is out of it, and how far off it is.
    #[inline]
    fn over(&mut self, ground: &mut impl Ground, p: V, r: f64, close: f64) -> Option<(V, f64)> {
        let (h, dx, dz) = self.lies(ground, p);
        let n = v(-dx, 1.0, -dz).unit(v(0.0, 1.0, 0.0));
        let gap = (p.y - h) * n.y - r;
        (gap < close).then_some((n, gap))
    }
}
