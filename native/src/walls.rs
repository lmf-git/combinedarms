//! A building's walls once they have been broken up: ragged pieces, with cracks
//! run into them, and which of them are left with nothing to hold them.
//!
//! A wall is drawn again whenever anything in it changes, which is every round
//! that takes a piece out of it and every shell that opens it up. Put together a
//! corner at a time in script, a wall with a few cracks in it was a millisecond,
//! and a rocket cracks a dozen (`BuildingShell._piece_arrays`). It then has to be
//! asked of every wall near by whether what it stood on or hung from is still
//! there, and that was as much again (`BuildingShell._drop_loose`).

use godot::prelude::{Color, Vector2, Vector3};

/// Points round the outline of a piece: a corner, and the bend in the edge after
/// it, four times over.
const ROUND: usize = 8;

/// A stretch of wall as it was broken up (`BuildingShell._fracture_now`), in its
/// building's own frame.
pub struct Wall<'a> {
    /// How many pieces along it, and up it.
    pub along: usize,
    pub up: usize,
    /// Its length, height and thickness, and those of one piece's square.
    pub size: [f64; 3],
    pub cell: [f64; 2],
    /// Whether it runs along x, or along z.
    pub runs_x: bool,
    pub mid: Vector3,
    /// How far what stands on the ground goes into it.
    pub deep: f64,
    /// Each piece's outline, `ROUND` points along the wall and up it.
    pub outline: &'a [Vector2],
    /// How cracked each piece is, 0 to 1. Below nought it is not there any more.
    pub cracked: &'a [f64],
    /// What the cracks in each are drawn from.
    pub seeds: &'a [i64],
    /// Which of its two faces there is anything of to be seen.
    pub seen: [bool; 2],
}

/// What it comes to: triangles, and the cracks' own, over the face of it.
#[derive(Default)]
pub struct Drawn {
    pub at: Vec<Vector3>,
    pub normal: Vec<Vector3>,
    pub crack_at: Vec<Vector3>,
    pub crack_normal: Vec<Vector3>,
    pub crack_uv: Vec<Vector2>,
}

/// What a building is but for where it has been broken up: boxes. One box a metre
/// across, its corners and the way each faces, stretched to each size and set at
/// each middle in turn -- `boxes` is the one and then the other of every box.
pub fn stamped(corners: &[Vector3], faces: &[Vector3], boxes: &[Vector3]) -> (Vec<Vector3>, Vec<Vector3>) {
    let many = boxes.len() / 2 * corners.len();
    let (mut at, mut normal) = (Vec::with_capacity(many), Vec::with_capacity(many));
    for b in boxes.chunks_exact(2) {
        let (size, mid) = (b[0], b[1]);
        at.extend(corners.iter().map(|c| {
            Vector3::new(size.x * c.x + mid.x, size.y * c.y + mid.y, size.z * c.z + mid.z)
        }));
        normal.extend_from_slice(faces);
    }
    (at, normal)
}

/// The engine's own random numbers (`RandomNumberGenerator`), so that a crack is
/// the crack it always was.
struct Dice {
    state: u64,
}

impl Dice {
    const INC: u64 = (1442695040888963407 << 1) | 1;

    fn new(seed: i64) -> Self {
        let mut d = Dice { state: 0 };
        d.roll();
        d.state = d.state.wrapping_add(seed as u64);
        d.roll();
        d
    }

    fn roll(&mut self) -> u32 {
        let was = self.state;
        self.state = was.wrapping_mul(6364136223846793005).wrapping_add(Self::INC);
        ((((was >> 18) ^ was) >> 27) as u32).rotate_right((was >> 59) as u32)
    }

    /// 0 to 1.
    fn share(&mut self) -> f64 {
        let zeros = self.roll();
        if zeros == 0 {
            return 0.0;
        }
        let bits = (self.roll() | 0x8000_0001) as f32;
        (bits * 2f32.powi(-32 - zeros.leading_zeros() as i32)) as f64
    }

    fn between(&mut self, lo: f64, hi: f64) -> f64 {
        (self.share() as f32 * (hi as f32 - lo as f32) + lo as f32) as f64
    }
}

/// `a`, `b`, `c` as a triangle facing `n`: wound clockwise seen from there, which
/// is how the engine's front faces are.
fn facing(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> Option<[usize; 3]> {
    let raw = (b - a).cross(c - a);
    if (raw.length_squared() as f64) < 1e-12 {
        return None;
    }
    Some(if raw.dot(n) > 0.0 { [0, 2, 1] } else { [0, 1, 2] })
}

impl Drawn {
    fn tri(&mut self, p: [Vector3; 3], n: Vector3) {
        if let Some(order) = facing(p[0], p[1], p[2], n) {
            self.at.extend(order.map(|i| p[i]));
            self.normal.extend([n; 3]);
        }
    }

    fn crack(&mut self, p: [Vector3; 3], uv: [Vector2; 3], n: Vector3) {
        if let Some(order) = facing(p[0], p[1], p[2], n) {
            self.crack_at.extend(order.map(|i| p[i]));
            self.crack_uv.extend(order.map(|i| uv[i]));
            self.crack_normal.extend([n; 3]);
        }
    }
}

/// Is `p` inside `outline`?
fn inside(p: Vector2, outline: &[Vector2]) -> bool {
    let mut odd = false;
    let mut b = outline[outline.len() - 1];
    for &a in outline {
        if (a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x {
            odd = !odd;
        }
        b = a;
    }
    odd
}

impl Wall<'_> {
    /// Everything there is a list of, there is as much of as there are pieces.
    fn sound(&self) -> bool {
        let n = self.along * self.up;
        n > 0 && self.cracked.len() == n && self.seeds.len() == n && self.outline.len() == n * ROUND
    }

    fn stands(&self, i: usize, j: usize) -> bool {
        self.cracked[j * self.along + i] >= 0.0
    }

    fn piece(&self, c: usize) -> &[Vector2] {
        &self.outline[c * ROUND..(c + 1) * ROUND]
    }

    fn ways(&self) -> (Vector3, Vector3) {
        if self.runs_x { (Vector3::RIGHT, Vector3::BACK) } else { (Vector3::BACK, Vector3::RIGHT) }
    }

    /// Is `at` (along it and up, from its middle) on a piece still standing? The
    /// outlines are ragged across the grid lines, so the pieces round the one it
    /// falls in are asked as well.
    fn solid(&self, at: Vector2) -> bool {
        let square = |v: f32, whole: f64, cell: f64| ((v as f64 + whole * 0.5) / cell).floor() as i64;
        let (i0, j0) = (square(at.x, self.size[0], self.cell[0]), square(at.y, self.size[1], self.cell[1]));
        (j0 - 1..j0 + 2).any(|j| {
            (i0 - 1..i0 + 2).any(|i| {
                (0..self.up as i64).contains(&j)
                    && (0..self.along as i64).contains(&i)
                    && self.stands(i as usize, j as usize)
                    && inside(at, self.piece(j as usize * self.along + i as usize))
            })
        })
    }

    pub fn draw(&self) -> Drawn {
        let mut out = Drawn::default();
        self.draw_into(&mut out);
        out
    }

    fn draw_into(&self, out: &mut Drawn) {
        if !self.sound() {
            return;
        }
        for j in 0..self.up {
            for i in 0..self.along {
                if !self.stands(i, j) {
                    continue;
                }
                self.slab(i, j, out);
                if self.cracked[j * self.along + i] > 0.12 {
                    self.cracks(i, j, out);
                }
            }
        }
    }

    /// One piece: its faces, fanned from its middle, and round its edge only
    /// where that can be seen -- where the piece beside it is gone, or it is the
    /// wall's own edge.
    fn slab(&self, i: usize, j: usize, out: &mut Drawn) {
        let (along, thru) = self.ways();
        let low = -self.size[1] * 0.5 + 1e-4;
        let mut round = [Vector2::ZERO; ROUND];
        round.copy_from_slice(self.piece(j * self.along + i));
        if self.deep > 0.0 && j == 0 {
            for q in round.iter_mut().filter(|q| q.y as f64 <= low) {
                q.y = (q.y as f64 - self.deep) as f32;
            }
        }
        let c2 = round.iter().fold(Vector2::ZERO, |s, q| s + *q) / ROUND as f32;
        let put = |q: Vector2| self.mid + along * q.x + Vector3::new(0.0, q.y, 0.0);
        let half = thru * (self.size[2] * 0.5) as f32;
        let faces = [(half, thru), (-half, -thru)];
        for (o, n) in faces.into_iter().zip(self.seen).filter(|f| f.1).map(|f| f.0) {
            for k in 0..ROUND {
                out.tri([put(c2) + o, put(round[k]) + o, put(round[(k + 1) % ROUND]) + o], n);
            }
        }
        let open = [
            j == 0 || !self.stands(i, j - 1),
            i == self.along - 1 || !self.stands(i + 1, j),
            j == self.up - 1 || !self.stands(i, j + 1),
            i == 0 || !self.stands(i - 1, j),
        ];
        for k in (0..ROUND).filter(|k| open[k / 2]) {
            let (a, b) = (round[k], round[(k + 1) % ROUND]);
            let mut e = Vector2::new(b.y - a.y, a.x - b.x);
            if e.length_squared() < 1e-10 {
                continue;
            }
            if e.dot((a + b) * 0.5 - c2) < 0.0 {
                e = -e;
            }
            let e = e.normalized();
            let n = along * e.x + Vector3::new(0.0, e.y, 0.0);
            let (a, b) = (put(a), put(b));
            out.tri([a + half, b + half, b - half], n);
            out.tri([a + half, b - half, a - half], n);
        }
    }

    /// The cracks in a piece: a few lines out from near its middle, each a run of
    /// short kinked strokes, more of them and longer the more cracked it is, on
    /// each face. They run out over its neighbours a little, as cracks do.
    fn cracks(&self, i: usize, j: usize, out: &mut Drawn) {
        let (along, thru) = self.ways();
        let c = j * self.along + i;
        let amount = self.cracked[c];
        let [du, dv] = self.cell;
        let mut dice = Dice::new(self.seeds[c]);
        let middle = Vector2::new(
            (-self.size[0] * 0.5 + du * (i as f64 + 0.5)) as f32,
            (-self.size[1] * 0.5 + dv * (j as f64 + 0.5)) as f32,
        );
        let (lines, strokes) = (2 + (amount * 3.0) as usize, 2 + (amount * 5.0) as usize);
        let stroke = du.min(dv) * 0.22;
        for _ in 0..lines {
            let off = [dice.between(-0.2, 0.2) * du, dice.between(-0.2, 0.2) * dv];
            let mut q = middle + Vector2::new(off[0] as f32, off[1] as f32);
            let mut way = dice.share() * std::f64::consts::TAU;
            let mut wide = 0.012 + 0.022 * amount;
            let mut run = 0.0;
            for _ in 0..strokes {
                way += dice.between(-0.7, 0.7);
                let step = Vector2::new(way.cos() as f32, way.sin() as f32);
                let next = q + step * stroke as f32 * dice.between(0.6, 1.3) as f32;
                if next.x.abs() as f64 > self.size[0] * 0.5 || next.y.abs() as f64 > self.size[1] * 0.5 {
                    break;
                }
                // Drawn wider than the crack itself: the shader (`_cracks`) cuts
                // the ragged line and its chipped lip out of the middle of it.
                let side = Vector2::new(-step.y, step.x) * wide as f32 * 0.5 * 2.2;
                // Only over wall that is there. Run on over a piece that has been
                // knocked out, a stroke hung in the hole, drawn in the colour of
                // whatever was behind it.
                if ![next, q + side, q - side, next + side * 0.7, next - side * 0.7]
                    .into_iter()
                    .all(|p| self.solid(p))
                {
                    break;
                }
                let on = run + q.distance_to(next) as f64;
                for face in [1.0f32, -1.0].into_iter().zip(self.seen).filter(|f| f.1).map(|f| f.0) {
                    let o = self.mid + thru * ((self.size[2] * 0.5 + 0.004) as f32 * face);
                    let put = |p: Vector2| o + along * p.x + Vector3::new(0.0, p.y, 0.0);
                    let (a0, a1) = (put(q - side), put(q + side));
                    let (b0, b1) = (put(next - side * 0.7), put(next + side * 0.7));
                    let uv = |x: f32, y: f64| Vector2::new(x, y as f32);
                    out.crack([a0, a1, b1], [uv(0.0, run), uv(1.0, run), uv(1.0, on)], thru * face);
                    out.crack([a0, b1, b0], [uv(0.0, run), uv(1.0, on), uv(0.0, on)], thru * face);
                }
                run = on;
                q = next;
                wide *= 0.8;
            }
        }
    }
}

/// One of a building's columns once something has come off it: its cover in ragged
/// pieces, as a wall's are, and where those have gone the core of it, rough, eaten
/// into where it has been hit again, and the bars that stand in it.
pub struct Column<'a> {
    /// How wide it is and how high, and how thick its cover.
    pub size: [f64; 3],
    pub mid: Vector3,
    /// How many rows of pieces there are up it, and how many to a row on each of its
    /// sides: the two across x, and the two across z.
    pub up: usize,
    pub across: [usize; 4],
    pub deep: f64,
    /// As a wall's (`Wall`), one side's after another's.
    pub outline: &'a [Vector2],
    pub cracked: &'a [f64],
    pub seeds: &'a [i64],
    /// How far the core is eaten into behind each.
    pub eaten: &'a [f64],
    /// Broken off, at its foot and at its head.
    pub broken: [bool; 2],
}

/// What is behind the cover, which is not the colour of the wall.
#[derive(Default)]
pub struct Rough {
    pub at: Vec<Vector3>,
    pub normal: Vec<Vector3>,
    pub colour: Vec<Color>,
}

/// Points along a side of the core, and which side each quarter of the way round it
/// is: +x, +z, -x, -z of `Column::across`.
const SEGS: usize = 4;
const TURN: [usize; 4] = [0, 2, 1, 3];
const OUT: [Vector3; 4] = [Vector3::RIGHT, Vector3::LEFT, Vector3::BACK, Vector3::FORWARD];
/// The colours of broken concrete, and of the bars in it (as light, not as paint).
const CONCRETE: [f32; 3] = [0.27, 0.25, 0.22];
const RUST: [f32; 3] = [0.12, 0.052, 0.026];

impl Rough {
    fn tri(&mut self, p: [Vector3; 3], out: Vector3, colour: [f32; 3], shade: f64) {
        let n = (p[1] - p[0]).cross(p[2] - p[0]);
        if (n.length_squared() as f64) < 1e-14 {
            return;
        }
        let n = n.normalized() * if n.dot(out) < 0.0 { -1.0 } else { 1.0 };
        if let Some(order) = facing(p[0], p[1], p[2], n) {
            self.at.extend(order.map(|i| p[i]));
            self.normal.extend([n; 3]);
            let [r, g, b] = colour.map(|c| c * shade as f32);
            self.colour.extend([Color::from_rgb(r, g, b); 3]);
        }
    }

    /// A bar from `a` to `b`, `r` from its middle to its sides.
    fn bar(&mut self, a: Vector3, b: Vector3, r: f64) {
        if a.distance_squared_to(b) < 1e-8 {
            return;
        }
        let way = (b - a).normalized();
        let s = way.cross(if way.y.abs() < 0.9 { Vector3::UP } else { Vector3::RIGHT }).normalized() * r as f32;
        let t = way.cross(s);
        for (p, q) in [(s, t), (t, -s), (-s, -t), (-t, s)] {
            let (l, m) = (p + q, q - p);
            self.tri([a + l, a + m, b + m], q, RUST, 1.0);
            self.tri([a + l, b + m, b + l], q, RUST, 1.0);
        }
    }
}

impl Column<'_> {
    /// Where side `s`'s pieces begin.
    fn first(&self, s: usize) -> usize {
        self.across[..s].iter().sum::<usize>() * self.up
    }

    fn sound(&self) -> bool {
        let n = self.first(4);
        n > 0 && self.cracked.len() == n && self.seeds.len() == n && self.eaten.len() == n
            && self.outline.len() == n * ROUND
    }

    /// How long side `s` is: the two across x have the corners.
    fn long(&self, s: usize) -> f64 {
        if s < 2 { self.size[0] } else { self.size[0] - self.size[2] * 2.0 }
    }

    /// Has any of row `j` of side `s` gone?
    fn bare(&self, s: usize, j: usize) -> bool {
        let from = self.first(s) + j * self.across[s];
        self.cracked[from..from + self.across[s]].iter().any(|&c| c < 0.0)
    }

    /// How far the core is eaten into at `u` along side `s` and `y` up from its middle.
    fn eaten_at(&self, s: usize, u: f64, y: f64) -> f64 {
        let (du, dv) = (self.long(s) / self.across[s] as f64, self.size[1] / self.up as f64);
        let mut most = 0.0f64;
        for (c, &e) in self.eaten[self.first(s)..self.first(s + 1)].iter().enumerate().filter(|c| *c.1 > 0.0) {
            let (i, j) = (c % self.across[s], c / self.across[s]);
            let a = (u + self.long(s) * 0.5 - du * (i as f64 + 0.5)) / (du * 1.15);
            let b = (y + self.size[1] * 0.5 - dv * (j as f64 + 0.5)) / (dv * 1.15);
            let near = 1.0 - a * a - b * b;
            if near > 0.0 {
                most = most.max(e * near.sqrt());
            }
        }
        most
    }

    /// Something of its own for each place on it, 0 to 1, and the same each time.
    fn speck(&self, a: usize, b: usize) -> f64 {
        let mut x = (self.seeds[0] as u64) ^ ((a as u64) << 32) ^ (b as u64).wrapping_mul(0x9E37_79B9);
        x = (x ^ (x >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        x = (x ^ (x >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        ((x ^ (x >> 31)) >> 40) as f64 / (1u64 << 24) as f64
    }

    pub fn draw(&self) -> (Drawn, Rough) {
        let (mut out, mut rough) = (Drawn::default(), Rough::default());
        if !self.sound() {
            return (out, rough);
        }
        let [wide, high, cover] = self.size;
        for s in 0..4 {
            let (from, to) = (self.first(s), self.first(s + 1));
            Wall {
                along: self.across[s],
                up: self.up,
                size: [self.long(s), high, cover],
                cell: [self.long(s) / self.across[s] as f64, high / self.up as f64],
                runs_x: s >= 2,
                mid: self.mid + OUT[s] * ((wide - cover) * 0.5) as f32,
                deep: self.deep,
                outline: &self.outline[from * ROUND..to * ROUND],
                cracked: &self.cracked[from..to],
                seeds: &self.seeds[from..to],
                seen: [s % 2 == 0, s % 2 == 1],
            }
            .draw_into(&mut out);
        }
        self.core(&mut rough);
        self.bars(&mut rough);
        (out, rough)
    }

    /// Where the core ends, down and up, at place `m` round it: raggedly, where it is
    /// broken off.
    fn ends(&self, m: usize) -> (f64, f64) {
        let (half, rag) = (self.size[1] * 0.5, 0.34f64.min(self.size[1] * 0.4));
        (
            if self.broken[0] { -half + rag * self.speck(m, 901) } else { -half - self.deep },
            if self.broken[1] { half - rag * self.speck(m, 902) } else { half },
        )
    }

    /// The core where it can be seen: a ring of points at each height, pushed in by as
    /// much as has been eaten out of it there, and a little anyhow.
    fn core(&self, out: &mut Rough) {
        let (h, high) = (self.size[0] * 0.5 - self.size[2], self.size[1]);
        let (around, rows) = (SEGS * 4, self.up * 2);
        let put = |m: usize, v: usize| -> Vector3 {
            let m = m % around;
            let (q, t) = (m / SEGS, m % SEGS);
            let u = h * (2.0 * t as f64 / SEGS as f64 - 1.0);
            let (x, z) = [(h, u), (-u, h), (-h, -u), (u, -h)][q];
            let (lo, hi) = self.ends(m);
            let y = lo + (hi - lo) * v as f64 / rows as f64;
            let mut p = Vector3::new(x as f32, y as f32, z as f32);
            for q in [q, (q + 3) % 4].into_iter().take(if t == 0 { 2 } else { 1 }) {
                let in_by = 0.004 + 0.034 * self.speck(m, v) + self.eaten_at(TURN[q], if q % 2 == 0 { z } else { x }, y);
                p -= OUT[TURN[q]] * in_by as f32;
            }
            p
        };
        for m in 0..around {
            let q = m / SEGS;
            for v in 0..rows {
                let j = v / 2;
                let shown = [q, (q + 1) % 4, (q + 3) % 4].into_iter().any(|q| {
                    (j.saturating_sub(1)..(j + 2).min(self.up)).any(|j| self.bare(TURN[q], j))
                });
                if !shown {
                    continue;
                }
                let [a, b, c, d] = [put(m, v), put(m + 1, v), put(m + 1, v + 1), put(m, v + 1)];
                let shade = |k: usize| 0.8 + 0.3 * self.speck(m * 2 + k, 500 + v);
                let face = OUT[TURN[q]];
                out.tri([a, b, c].map(|p| self.mid + p), face, CONCRETE, shade(0));
                out.tri([a, c, d].map(|p| self.mid + p), face, CONCRETE, shade(1));
            }
        }
        for (end, v, way) in [(0, 0, Vector3::DOWN), (1, rows, Vector3::UP)] {
            if !self.broken[end] {
                continue;
            }
            let ring: Vec<Vector3> = (0..around).map(|m| put(m, v)).collect();
            let y = ring.iter().map(|p| p.y).sum::<f32>() / around as f32;
            let top = Vector3::new(0.05, y, -0.04) + way * (0.02 + 0.05 * (high.min(1.0))) as f32;
            for m in 0..around {
                out.tri([ring[m], ring[(m + 1) % around], top].map(|p| self.mid + p), way, CONCRETE,
                    0.82 + 0.3 * self.speck(m, 903 + end));
            }
        }
    }

    /// The bars that stand in the core, at its corners and the middles of its sides, and
    /// the ties round them; and what of them sticks out where it is broken off.
    fn bars(&self, out: &mut Rough) {
        let b = self.size[0] * 0.5 - self.size[2] - 0.004;
        let (half, dv) = (self.size[1] * 0.5, self.size[1] / self.up as f64);
        for m in 0..8 {
            let (q, corner) = (m / 2, m % 2 == 0);
            let u = if corner { -b } else { 0.0 };
            let (x, z) = [(b, u), (-u, b), (-b, -u), (u, -b)][q];
            let bares = |j: usize| self.bare(TURN[q], j) || (corner && self.bare(TURN[(q + 3) % 4], j));
            let (lo, hi) = self.ends(m * 2);
            let put = |y: f64| self.mid + Vector3::new(x as f32, y as f32, z as f32);
            let mut from = None;
            for j in 0..self.up + 1 {
                let shown = j < self.up && bares(j);
                if shown && from.is_none() {
                    from = Some(j);
                } else if !shown {
                    if let Some(f) = from.take() {
                        let (y0, y1) = (-half + dv * f as f64, -half + dv * j as f64);
                        out.bar(put(y0.max(lo)), put(y1.min(hi)), 0.015);
                    }
                }
            }
            for (end, y, way) in [(0, lo, -1.0f32), (1, hi, 1.0)] {
                if !self.broken[end] {
                    continue;
                }
                // out of the end of it, and bent over
                let [far, lean, turn] = [910, 911, 912].map(|k| self.speck(m, k + end * 10));
                let side = Vector3::new(x as f32, 0.0, z as f32).normalized()
                    .rotated(Vector3::UP, ((turn - 0.5) * 1.6) as f32);
                let one = put(y) + (Vector3::UP * way + side * (0.35 * lean) as f32) * (0.10 + 0.16 * far) as f32;
                let two = one + (Vector3::UP * way * (1.0 - 0.7 * lean) as f32 + side * (0.25 + 0.9 * lean) as f32)
                    * (0.08 + 0.26 * far) as f32;
                out.bar(put(y - 0.05 * way as f64), one, 0.015);
                out.bar(one, two, 0.015);
            }
        }
        let (lo, hi) = self.ends(0);
        let mut y = -half + 0.13;
        while y < half {
            let j = (((y + half) / dv) as usize).min(self.up - 1);
            for q in (0..4).filter(|_| y > lo && y < hi) {
                let s = TURN[q];
                // (snapped, where the core has been eaten away from behind it)
                if !self.bare(s, j) || self.eaten_at(s, 0.0, y) > 0.09 {
                    continue;
                }
                let along = if s < 2 { Vector3::BACK } else { Vector3::RIGHT } * b as f32;
                let at = self.mid + OUT[s] * (b + 0.02) as f32 + Vector3::new(0.0, y as f32, 0.0);
                out.bar(at - along, at + along, 0.007);
            }
            y += 0.27;
        }
    }
}

/// How near, up or down, a face has to be to rest on or hold another, and how much
/// of one has to be over the other, and past its face, to bear on it.
const GAP: f64 = 0.3;
const LAP: f64 = 0.05;

/// A footprint on the ground: its low corner and its high one.
#[derive(Clone, Copy)]
struct Foot([f32; 4]);

impl Foot {
    fn about(x: f32, z: f32, wide: f64, deep: f64) -> Self {
        let (x0, z0) = ((x as f64 - wide * 0.5) as f32, (z as f64 - deep * 0.5) as f32);
        Foot([x0, z0, x0 + wide as f32, z0 + deep as f32])
    }

    fn laps(&self, o: &Foot) -> bool {
        let ([ax, az, ax1, az1], [bx, bz, bx1, bz1]) = (self.0, o.0);
        (ax1.min(bx1) - ax.max(bx)) as f64 > LAP && (az1.min(bz1) - az.max(bz)) as f64 > LAP
    }
}

/// A part of a building or a piece of one, as something that may bear on another.
#[derive(Clone, Copy)]
struct Block {
    foot: Foot,
    lo: f64,
    hi: f64,
}

impl Block {
    fn about(mid: Vector3, [wide, tall, deep]: [f64; 3]) -> Self {
        let y = mid.y as f64;
        Block { foot: Foot::about(mid.x, mid.z, wide, deep), lo: y - tall * 0.5, hi: y + tall * 0.5 }
    }

    /// Does it reach up to a face at `y`, from under it?
    fn under(&self, y: f64) -> bool {
        self.hi >= y - GAP && self.lo <= y - LAP
    }

    /// Does it come down to a face at `y`, from over it?
    fn over(&self, y: f64) -> bool {
        self.lo <= y + GAP && self.hi >= y + LAP
    }
}

/// Which pieces of the first `asked` of some parts of a building have nothing to
/// hold them: [part, piece] each, as they go.
///
/// A piece is held if it is joined, through the pieces round it, to one along the
/// foot of its part with something standing under it, or one along the top with
/// something built in over it. The ground, from `ground` down, holds anything, and
/// so does the block over what has been built, from `block` up. What falls out
/// may have been holding something else, so it is gone over until nothing more
/// goes.
///
/// `parts` is the middle and the size of each; `grid` how many pieces it is in,
/// along and up, which for a whole one is one; `standing` whether each piece still
/// is. Those after the first `asked` bear on the rest, and are taken to stay up.
pub fn loose(parts: &[Vector3], grid: &[i32], standing: &[u8], asked: usize, ground: f64, block: f64) -> Vec<i32> {
    let mut first = vec![0];
    for g in grid.chunks_exact(2) {
        first.push(first[first.len() - 1] + (g[0].max(0) * g[1].max(0)) as usize);
    }
    let count = first.len() - 1;
    if parts.len() != count * 2 || standing.len() != first[count] || asked > count || grid.iter().any(|&g| g < 1) {
        return Vec::new();
    }
    let mut up: Vec<bool> = standing.iter().map(|&s| s != 0).collect();
    let mut whole = Vec::with_capacity(count);
    let mut blocks = Vec::with_capacity(up.len());
    for (p, g) in parts.chunks_exact(2).zip(grid.chunks_exact(2)) {
        let (mid, size) = (p[0], [p[1].x as f64, p[1].y as f64, p[1].z as f64]);
        let runs_x = size[0] >= size[2];
        let long = if runs_x { size[0] } else { size[2] };
        let (across, tall) = (long / g[0] as f64, size[1] / g[1] as f64);
        let piece = if runs_x { [across, tall, size[2]] } else { [size[0], tall, across] };
        whole.push(Block::about(mid, size));
        for j in 0..g[1] {
            for i in 0..g[0] {
                let u = (-long * 0.5 + across * (i as f64 + 0.5)) as f32;
                let v = (-size[1] * 0.5 + tall * (j as f64 + 0.5)) as f32;
                let along = if runs_x { Vector3::new(u, 0.0, 0.0) } else { Vector3::new(0.0, 0.0, u) };
                blocks.push(Block::about(mid + along + Vector3::new(0.0, v, 0.0), piece));
            }
        }
    }

    // What each wall is held by: the pieces of it that something is under or over
    // for good, and those that are held by a piece of another wall, and by which.
    let mut held_by: Vec<(Vec<usize>, Vec<(usize, usize)>)> = Vec::with_capacity(asked);
    for w in 0..asked {
        let (mut fast, mut leaning) = (Vec::new(), Vec::new());
        let (along, rows) = (grid[w * 2] as usize, grid[w * 2 + 1] as usize);
        let Block { lo, hi, foot } = whole[w];
        let bottom = first[w]..first[w] + along;
        let top = first[w] + along * (rows - 1)..first[w + 1];
        if lo <= ground + GAP {
            fast.extend(bottom.clone());
        }
        if hi >= block - GAP {
            fast.extend(top.clone());
        }
        // its foot on what is under it, and its top to what is over it
        let faces: [(_, _, fn(&Block, f64) -> bool); 2] = [(bottom, lo, Block::under), (top, hi, Block::over)];
        for q in (0..count).filter(|&q| q != w && whole[q].foot.laps(&foot)) {
            for (row, y, bears) in faces.iter().filter(|(_, y, bears)| bears(&whole[q], *y)) {
                for by in (first[q]..first[q + 1]).filter(|&b| up[b] && bears(&blocks[b], *y)) {
                    for c in row.clone().filter(|&c| blocks[c].foot.laps(&blocks[by].foot)) {
                        if q < asked { leaning.push((c, by)) } else { fast.push(c) }
                    }
                }
            }
        }
        held_by.push((fast, leaning));
    }

    let mut out = Vec::new();
    loop {
        let before = out.len();
        for (w, (fast, leaning)) in held_by.iter().enumerate() {
            let (from, along) = (first[w], grid[w * 2] as usize);
            let mut held = vec![false; first[w + 1] - from];
            let mut todo: Vec<usize> = fast.iter().copied()
                .chain(leaning.iter().filter(|l| up[l.1]).map(|l| l.0))
                .map(|c| c - from)
                .collect();
            while let Some(c) = todo.pop() {
                if held[c] || !up[from + c] {
                    continue;
                }
                held[c] = true;
                if c % along > 0 {
                    todo.push(c - 1);
                }
                if c % along + 1 < along {
                    todo.push(c + 1);
                }
                if c >= along {
                    todo.push(c - along);
                }
                if c + along < held.len() {
                    todo.push(c + along);
                }
            }
            for c in (0..held.len()).filter(|&c| !held[c]) {
                if std::mem::replace(&mut up[from + c], false) {
                    out.extend([w as i32, c as i32]);
                }
            }
        }
        if out.len() == before {
            return out;
        }
    }
}
