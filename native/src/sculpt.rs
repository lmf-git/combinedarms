//! Bodies and faces, sculpted: a signed distance field made of rounded
//! shapes blended into one another, meshed as one closed surface.
//!
//! The script describes a person as a list of shapes -- a ribcage, a pair of
//! pectorals, a deltoid, a bicep, a calf; a cranium, a nose, a brow, lips --
//! each joined to what came before with a smooth union (so a shoulder grows
//! out of the trunk instead of meeting it), or carved out of it with a smooth
//! subtraction (an eye socket, a nostril, the line of the mouth). This meshes
//! the result with surface nets, and gives every vertex:
//!
//! - a normal from the field's gradient, so the shading is as smooth as the
//!   shape;
//! - a colour: the colour of the shapes it is nearest, blended over a few
//!   millimetres -- skin, a sleeve, the lips -- darkened by how enclosed it
//!   is (ambient occlusion from the field), which is what makes a crease, a
//!   nostril or an armpit read;
//! - up to four bones, weighted by how near it is to the shapes each bone
//!   owns, so it bends where the shapes meet.
//!
//! One shape is 20 floats:
//!   0 kind  0 round cone a..b (radii ra, rb), 1 ellipsoid (centre a, radii
//!           b), 2 rounded box (centre a, half size b, rounding ra), 3 plane
//!           (point a, normal b)
//!   1 op    0 smooth union, 1 smooth subtraction, 2 smooth intersection,
//!           3 paint (colour and weights only: the shape is not changed)
//!           4 begin a group (what follows is shaped on its own)
//!           5 end a group, joined to what came before (smooth union, k)
//!           6 end a group, kept only where it overlaps what came before
//!             (smooth intersection, k)
//!           7 grow everything so far outward by `a.x` metres (a shell)
//!   2..4 a   5..7 b   8 ra   9 rb   10 k (blend radius)
//!   11 bone  12..15 colour rgba (a: what it is made of -- see the shader)
//!   16 owns  1 if it takes part in colour and weights, 0 if only in shape
//!   17 strength of its colour against the others (0 for 1)
//!   18 0 colour and bones, 1 colour only, 2 bones only
//!   19 spare

use godot::prelude::*;
use rayon::prelude::*;

const STRIDE: usize = 20;

#[derive(Clone, Copy)]
struct Shape {
    kind: u8,
    op: u8,
    a: [f32; 3],
    b: [f32; 3],
    ra: f32,
    rb: f32,
    k: f32,
    bone: i32,
    col: [f32; 4],
    owns: bool,
    strength: f32,
    mode: u8,
}

fn sub(p: [f32; 3], q: [f32; 3]) -> [f32; 3] {
    [p[0] - q[0], p[1] - q[1], p[2] - q[2]]
}
fn dot(p: [f32; 3], q: [f32; 3]) -> f32 {
    p[0] * q[0] + p[1] * q[1] + p[2] * q[2]
}
fn len(p: [f32; 3]) -> f32 {
    dot(p, p).sqrt()
}

/// Distance to one shape (negative inside).
fn sd(s: &Shape, p: [f32; 3]) -> f32 {
    match s.kind {
        0 => {
            // round cone between two balls: the exact one is fiddly; the
            // capsule with its radius taken along the segment is close enough
            // for anything that tapers gently
            let ba = sub(s.b, s.a);
            let pa = sub(p, s.a);
            let h = (dot(pa, ba) / dot(ba, ba).max(1e-9)).clamp(0.0, 1.0);
            let d = [pa[0] - ba[0] * h, pa[1] - ba[1] * h, pa[2] - ba[2] * h];
            len(d) - (s.ra + (s.rb - s.ra) * h)
        }
        1 => {
            // ellipsoid, the usual bound
            let q = sub(p, s.a);
            let r = s.b;
            let k0 = len([q[0] / r[0], q[1] / r[1], q[2] / r[2]]);
            let k1 = len([q[0] / (r[0] * r[0]), q[1] / (r[1] * r[1]), q[2] / (r[2] * r[2])]);
            if k1 < 1e-9 {
                -r[0].min(r[1]).min(r[2])
            } else {
                k0 * (k0 - 1.0) / k1
            }
        }
        2 => {
            let q = sub(p, s.a);
            let d = [
                q[0].abs() - s.b[0] + s.ra,
                q[1].abs() - s.b[1] + s.ra,
                q[2].abs() - s.b[2] + s.ra,
            ];
            let o = len([d[0].max(0.0), d[1].max(0.0), d[2].max(0.0)]);
            o + d[0].max(d[1]).max(d[2]).min(0.0) - s.ra
        }
        _ => dot(sub(p, s.a), s.b),
    }
}

fn smin(a: f32, b: f32, k: f32) -> f32 {
    if k <= 0.0 {
        return a.min(b);
    }
    let h = 0.5 + 0.5 * (b - a) / k;
    // one of them alone, to the last bit: what leaves the other out altogether
    // (`Blocks`) has to come to the same
    if h >= 1.0 {
        return a;
    }
    if h <= 0.0 {
        return b;
    }
    b + (a - b) * h - k * h * (1.0 - h)
}
fn smax(a: f32, b: f32, k: f32) -> f32 {
    -smin(-a, -b, k)
}

/// The field at `p`, of those of `shapes` on `list`.
fn field(shapes: &[Shape], list: &[u16], p: [f32; 3]) -> f32 {
    let mut f = f32::INFINITY;
    let mut stack: [f32; 8] = [0.0; 8];
    let mut top = 0usize;
    for &i in list {
        let s = &shapes[i as usize];
        match s.op {
            4 => {
                if top < 8 {
                    stack[top] = f;
                    top += 1;
                }
                f = f32::INFINITY;
                continue;
            }
            5 | 6 => {
                if top > 0 {
                    top -= 1;
                    let saved = stack[top];
                    f = if saved.is_infinite() {
                        if s.op == 5 { f } else { f32::INFINITY }
                    } else if f.is_infinite() {
                        if s.op == 5 { saved } else { f32::INFINITY }
                    } else if s.op == 5 {
                        smin(saved, f, s.k)
                    } else {
                        smax(saved, f, s.k)
                    };
                }
                continue;
            }
            7 => {
                if !f.is_infinite() {
                    f -= s.a[0];
                }
                continue;
            }
            _ => {}
        }
        let d = sd(s, p);
        f = match s.op {
            0 => {
                if f.is_infinite() {
                    d
                } else {
                    smin(f, d, s.k)
                }
            }
            1 => smax(f, -d, s.k),
            2 => smax(f, d, s.k),
            _ => f,
        };
    }
    f
}

fn parse(src: &[f32]) -> Vec<Shape> {
    src.chunks_exact(STRIDE)
        .map(|c| Shape {
            kind: c[0] as u8,
            op: c[1] as u8,
            a: [c[2], c[3], c[4]],
            b: [c[5], c[6], c[7]],
            ra: c[8],
            rb: c[9],
            k: c[10],
            bone: c[11] as i32,
            col: [c[12], c[13], c[14], c[15]],
            owns: c[16] > 0.5,
            strength: if c[17] > 0.0 { c[17] } else { 1.0 },
            mode: c[18] as u8,
        })
        .collect()
}

// ------------------------------------------------------------- where it matters
// A person is some sixty shapes in a box that is mostly air, and all of them were
// asked at every point of it. The box is gone through in blocks instead, and in
// each it is worked out what every shape can come to anywhere in the block: most
// have no say in it, and in most blocks what is left cannot be nought, so there is
// no surface there to look for.

/// Cells to a block each way, and blocks to one of the big ones, which are gone
/// through first.
const LEAF: usize = 4;
const BIG: usize = 4;
/// What the sums may be out by, in metres.
const SLACK: f32 = 2e-5;

/// The least and the most `s` can come to (`sd`) anywhere within `half` of `c` each
/// way.
fn span(s: &Shape, c: [f32; 3], half: f32) -> (f32, f32) {
    // how near and how far along each axis
    let q = |d: usize| {
        let q = (c[d] - s.a[d]).abs();
        ((q - half).max(0.0), q + half)
    };
    let (lo, hi) = match s.kind {
        0 => {
            let r = half * 1.732_051;
            let d = sd(s, c);
            // as far as the middle is off, and what the taper comes to on the way
            let by = r + (s.rb - s.ra).abs() * (r / len(sub(s.b, s.a)).max(1e-9)).min(1.0);
            (d - by, d + by)
        }
        1 => {
            // (k0 - 1) by k0 / k1, and that is never past its radii
            let (mut k0, mut k1) = ([0f32; 2], [0f32; 2]);
            for d in 0..3 {
                let (l, h) = q(d);
                let r = s.b[d];
                for (e, x) in [l, h].into_iter().enumerate() {
                    k0[e] += (x / r) * (x / r);
                    k1[e] += (x / (r * r)) * (x / (r * r));
                }
            }
            let (k0, k1) = (k0.map(f32::sqrt), k1.map(f32::sqrt));
            let (rl, rh) = (s.b[0].min(s.b[1]).min(s.b[2]), s.b[0].max(s.b[1]).max(s.b[2]));
            let gl = if k1[1] > 1e-9 { (k0[0] / k1[1]).max(rl) } else { rl };
            let gh = if k1[0] > 1e-9 { (k0[1] / k1[0]).min(rh) } else { rh };
            ((k0[0] - 1.0) * if k0[0] >= 1.0 { gl } else { gh }, (k0[1] - 1.0) * if k0[1] >= 1.0 { gh } else { gl })
        }
        2 => {
            // it only grows with how far off each way
            let (x, y, z) = (q(0), q(1), q(2));
            let of = |v: [f32; 3]| sd(s, [s.a[0] + v[0], s.a[1] + v[1], s.a[2] + v[2]]);
            (of([x.0, y.0, z.0]), of([x.1, y.1, z.1]))
        }
        _ => {
            let d = sd(s, c);
            let by = half * (s.b[0].abs() + s.b[1].abs() + s.b[2].abs());
            (d - by, d + by)
        }
    };
    (lo - SLACK, hi + SLACK)
}

/// The least and the most something comes to, or `None` where there is nothing.
type Span = Option<(f32, f32)>;

/// Those `from` the list with a say in the field anywhere within `half` of `c` each
/// way, into `out`, and what the field can come to there. `joined`: for the end of a
/// group kept only where it overlaps, the same end for a group kept as it is.
fn prune(shapes: &[Shape], joined: &[u16], from: &[u16], c: [f32; 3], half: f32, out: &mut Vec<u16>) -> Span {
    out.clear();
    let mut f: Span = None;
    // what each group open now began on, and where on the list
    let mut held: Vec<(Span, usize)> = Vec::with_capacity(4);
    // where what the field is so far begins on the list: what is k or more nearer
    // than all of that has it to itself
    let mut base = 0;
    for &i in from {
        let s = &shapes[i as usize];
        let clear = s.k.max(0.0) + SLACK;
        match s.op {
            0 => {
                let d = span(s, c, half);
                f = match f {
                    Some(a) if d.0 - a.1 >= clear => Some(a),
                    Some(a) if a.0 - d.1 < clear => {
                        out.push(i);
                        Some((smin(a.0, d.0, s.k), smin(a.1, d.1, s.k)))
                    }
                    _ => {
                        out.truncate(base);
                        out.push(i);
                        Some(d)
                    }
                };
            }
            1 | 2 => {
                if let Some(a) = f {
                    let d = span(s, c, half);
                    let d = if s.op == 1 { (-d.1, -d.0) } else { d };
                    if a.0 - d.1 < clear {
                        out.push(i);
                        f = Some((smax(a.0, d.0, s.k), smax(a.1, d.1, s.k)));
                    }
                }
            }
            4 => {
                held.push((f, out.len()));
                out.push(i);
                base = out.len();
                f = None;
            }
            5 | 6 => {
                let Some((was, at)) = held.pop() else { continue };
                base = held.last().map_or(0, |h| h.1 + 1);
                let (a, g) = match (was, f) {
                    (Some(a), Some(g)) => (a, g),
                    (None, Some(_)) if s.op == 5 => {
                        out.push(i);
                        continue;
                    }
                    (Some(_), None) if s.op == 5 => {
                        out.truncate(at);
                        f = was;
                        continue;
                    }
                    _ => {
                        out.truncate(base);
                        f = None;
                        continue;
                    }
                };
                // the group has no say; or it has it to itself; or both do
                let (off, own) = if s.op == 5 { (g.0 - a.1, a.0 - g.1) } else { (a.0 - g.1, g.0 - a.1) };
                if off >= clear {
                    out.truncate(at);
                    f = was;
                } else if own >= clear {
                    out.drain(base..at);
                    out.push(joined[i as usize]);
                } else {
                    out.push(i);
                    f = Some(if s.op == 5 {
                        (smin(a.0, g.0, s.k), smin(a.1, g.1, s.k))
                    } else {
                        (smax(a.0, g.0, s.k), smax(a.1, g.1, s.k))
                    });
                }
            }
            7 => {
                if let Some(a) = f {
                    out.push(i);
                    f = Some((a.0 - s.a[0], a.1 - s.a[0]));
                }
            }
            _ => {}
        }
    }
    f
}

/// One block: which shapes the field is there, which give the surface its colour and
/// bones (as from and to on its layer's list), and where it is: 0 the surface may be
/// in it, 1 it is all outside, -1 all inside.
#[derive(Clone, Copy, Default)]
struct Leaf {
    field: (u32, u32),
    own: (u32, u32),
    side: i8,
}

struct Blocks {
    shapes: Vec<Shape>,
    /// All of them, for anywhere past the box.
    all: Vec<u16>,
    owners: Vec<u16>,
    lo: [f32; 3],
    size: f32,
    n: [usize; 3],
    /// `BIG` blocks thick each: the lists, and the blocks, x quickest.
    layers: Vec<(Vec<u16>, Vec<Leaf>)>,
}

impl Blocks {
    /// `dims` points of the grid each way from `lo`; `reach` how far off a shape
    /// gives colour and bones.
    fn new(mut shapes: Vec<Shape>, dims: [usize; 3], cell: f32, lo: [f32; 3], reach: f32) -> Blocks {
        let many = shapes.len();
        let mut joined = vec![0u16; many];
        for i in 0..many {
            if shapes[i].op == 6 {
                joined[i] = shapes.len() as u16;
                shapes.push(Shape { op: 5, ..shapes[i] });
            } else {
                joined[i] = i as u16;
            }
        }
        let all: Vec<u16> = (0..many as u16).filter(|i| shapes[*i as usize].op != 3).collect();
        let owners: Vec<u16> = (0..many as u16).filter(|i| shapes[*i as usize].owns && shapes[*i as usize].op < 4).collect();
        let n = dims.map(|d| d.div_ceil(LEAF));
        let size = cell * LEAF as f32;
        let mid = |b: [usize; 3], half: f32| -> [f32; 3] {
            [lo[0] + b[0] as f32 * size + half, lo[1] + b[1] as f32 * size + half, lo[2] + b[2] as f32 * size + half]
        };
        let near = |from: &[u16], c: [f32; 3], half: f32, out: &mut Vec<u16>| {
            out.clear();
            out.extend(from.iter().filter(|i| span(&shapes[**i as usize], c, half).0 <= reach));
        };
        let keep = |all: &mut Vec<u16>, l: &[u16]| {
            let at = all.len() as u32;
            all.extend_from_slice(l);
            (at, all.len() as u32)
        };
        let side = |f: Span| match f {
            Some((l, h)) if l < SLACK && h > -SLACK => 0,
            Some((_, h)) if h <= -SLACK => -1,
            _ => 1,
        };
        let layers = (0..n[2].div_ceil(BIG))
            .into_par_iter()
            .map(|t| {
                let deep = BIG.min(n[2] - t * BIG);
                let mut lists: Vec<u16> = Vec::new();
                let mut leaves = vec![Leaf::default(); n[0] * n[1] * deep];
                let (mut big, mut own, mut few, mut few_own) = (Vec::new(), Vec::new(), Vec::new(), Vec::new());
                for bj in (0..n[1]).step_by(BIG) {
                    for bi in (0..n[0]).step_by(BIG) {
                        let half = size * BIG as f32 * 0.5;
                        let c = mid([bi, bj, t * BIG], half);
                        let s = side(prune(&shapes, &joined, &all, c, half, &mut big));
                        near(&owners, c, half, &mut own);
                        let whole = Leaf { field: keep(&mut lists, &big), own: keep(&mut lists, &own), side: s };
                        for k in 0..deep {
                            for j in bj..(bj + BIG).min(n[1]) {
                                for i in bi..(bi + BIG).min(n[0]) {
                                    let l = &mut leaves[(k * n[1] + j) * n[0] + i];
                                    *l = whole;
                                    if s == 0 {
                                        let half = size * 0.5;
                                        let c = mid([i, j, t * BIG + k], half);
                                        l.side = side(prune(&shapes, &joined, &big, c, half, &mut few));
                                        l.field = keep(&mut lists, &few);
                                        near(&own, c, half, &mut few_own);
                                        l.own = keep(&mut lists, &few_own);
                                    }
                                }
                            }
                        }
                    }
                }
                (lists, leaves)
            })
            .collect();
        Blocks { shapes, all, owners, lo, size, n, layers }
    }

    fn leaf(&self, i: usize, j: usize, k: usize) -> &Leaf {
        &self.layers[k / BIG].1[((k % BIG) * self.n[1] + j) * self.n[0] + i]
    }

    fn list(&self, k: usize, of: (u32, u32)) -> &[u16] {
        &self.layers[k / BIG].0[of.0 as usize..of.1 as usize]
    }

    /// The block `p` is in, if it is in one.
    fn at(&self, p: [f32; 3]) -> Option<[usize; 3]> {
        let mut b = [0usize; 3];
        for d in 0..3 {
            let x = (p[d] - self.lo[d]) / self.size;
            if !(x >= 0.0 && x < self.n[d] as f32) {
                return None;
            }
            b[d] = x as usize;
        }
        Some(b)
    }

    /// The field at `p`, wherever it is.
    fn field(&self, p: [f32; 3]) -> f32 {
        let list = match self.at(p) {
            Some([i, j, k]) => self.list(k, self.leaf(i, j, k).field),
            None => &self.all,
        };
        field(&self.shapes, list, p)
    }

    /// Those that may give `p` its colour and its bones.
    fn owners(&self, p: [f32; 3]) -> &[u16] {
        match self.at(p) {
            Some([i, j, k]) => self.list(k, self.leaf(i, j, k).own),
            None => &self.owners,
        }
    }
}

/// The mesh: [vertices, normals, colours, indices, bones, weights], or an
/// empty array. `cell` the grid's spacing; `lo`/`hi` the box to mesh in;
/// `soft` how far (metres) colour and weight blend between shapes; `ao` how
/// strongly enclosure darkens.
pub fn mesh(src: &[f32], cell: f32, lo: [f32; 3], hi: [f32; 3], soft: f32, ao: f32) -> Option<MeshOut> {
    let shapes = parse(src);
    if shapes.is_empty() || cell <= 0.0 {
        return None;
    }
    let nx = (((hi[0] - lo[0]) / cell).ceil() as usize + 1).max(2);
    let ny = (((hi[1] - lo[1]) / cell).ceil() as usize + 1).max(2);
    let nz = (((hi[2] - lo[2]) / cell).ceil() as usize + 1).max(2);
    if nx * ny * nz > 6_000_000 {
        return None;
    }
    let at = |i: usize, j: usize, k: usize| -> [f32; 3] {
        [lo[0] + i as f32 * cell, lo[1] + j as f32 * cell, lo[2] + k as f32 * cell]
    };
    // past this a shape's part in the colour and the bones comes to nothing (below)
    let reach = 7.0 * soft.max(1e-4);
    let blocks = Blocks::new(shapes, [nx, ny, nz], cell, lo, reach);
    let shapes = &blocks.shapes;
    let [bx, by, _] = blocks.n;
    // the field on the grid, a layer of blocks per task: at every corner of a block
    // the surface may be in, and of the rest only which side of it they are on
    let mut grid = vec![0f32; nx * ny * nz];
    grid.par_chunks_mut(nx * ny * LEAF).enumerate().for_each(|(bk, slab)| {
        let deep = slab.len() / (nx * ny);
        for bj in 0..by {
            for bi in 0..bx {
                let l = blocks.leaf(bi, bj, bk);
                let list = blocks.list(bk, l.field);
                // (its low sides are the high ones of the blocks before it)
                let mut wanted = [false; 8];
                for (n, w) in wanted.iter_mut().enumerate() {
                    let (di, dj, dk) = (n & 1, (n >> 1) & 1, (n >> 2) & 1);
                    *w = bi >= di && bj >= dj && bk >= dk && blocks.leaf(bi - di, bj - dj, bk - dk).side == 0;
                }
                let any = wanted.iter().any(|w| *w);
                for ck in 0..deep {
                    for j in bj * LEAF..((bj + 1) * LEAF).min(ny) {
                        let row = (ck * ny + j) * nx;
                        for i in bi * LEAF..((bi + 1) * LEAF).min(nx) {
                            let low = [i % LEAF == 0, j % LEAF == 0, ck == 0];
                            let ask = any && (0..8).any(|n| wanted[n]
                                && (0..3).all(|d| (n >> d) & 1 == 0 || low[d]));
                            slab[row + i] = if ask {
                                field(shapes, list, at(i, j, bk * LEAF + ck))
                            } else {
                                l.side as f32
                            };
                        }
                    }
                }
            }
        }
    });
    let g = |i: usize, j: usize, k: usize| grid[(k * ny + j) * nx + i];
    // a vertex in each cell the surface passes through: the mean of where it
    // crosses the cell's edges
    let cells = (nx - 1) * (ny - 1) * (nz - 1);
    let cid = |i: usize, j: usize, k: usize| (k * (ny - 1) + j) * (nx - 1) + i;
    // the cells of one layer in blocks the surface may be in, in order
    let each = |j: usize, k: usize, from: usize, to: &mut dyn FnMut(usize)| {
        for bi in from / LEAF..bx {
            if blocks.leaf(bi, j / LEAF, k / LEAF).side == 0 {
                for i in (bi * LEAF).max(from)..((bi + 1) * LEAF).min(nx - 1) {
                    to(i);
                }
            }
        }
    };
    let found: Vec<Vec<(usize, [f32; 3])>> = (0..nz - 1)
        .into_par_iter()
        .map(|k| {
            let mut out = Vec::new();
            for j in 0..ny - 1 {
                each(j, k, 0, &mut |i| {
                    let mut v = [0f32; 8];
                    let mut inside = 0;
                    for n in 0..8 {
                        let (di, dj, dk) = (n & 1, (n >> 1) & 1, (n >> 2) & 1);
                        v[n] = g(i + di, j + dj, k + dk);
                        if v[n] < 0.0 {
                            inside += 1;
                        }
                    }
                    if inside == 0 || inside == 8 {
                        return;
                    }
                    const EDGES: [(usize, usize); 12] = [
                        (0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7),
                    ];
                    let mut sum = [0f32; 3];
                    let mut n = 0.0;
                    for (e0, e1) in EDGES {
                        let (a, b) = (v[e0], v[e1]);
                        if (a < 0.0) != (b < 0.0) {
                            let t = a / (a - b);
                            let p0 = [(e0 & 1) as f32, ((e0 >> 1) & 1) as f32, ((e0 >> 2) & 1) as f32];
                            let p1 = [(e1 & 1) as f32, ((e1 >> 1) & 1) as f32, ((e1 >> 2) & 1) as f32];
                            for d in 0..3 {
                                sum[d] += p0[d] + (p1[d] - p0[d]) * t;
                            }
                            n += 1.0;
                        }
                    }
                    let o = at(i, j, k);
                    out.push((cid(i, j, k),
                        [o[0] + sum[0] / n * cell, o[1] + sum[1] / n * cell, o[2] + sum[2] / n * cell]));
                });
            }
            out
        })
        .collect();
    let mut index_of = vec![-1i32; cells];
    let mut verts: Vec<[f32; 3]> = Vec::with_capacity(found.iter().map(Vec::len).sum());
    for (c, p) in found.into_iter().flatten() {
        index_of[c] = verts.len() as i32;
        verts.push(p);
    }
    if verts.is_empty() {
        return None;
    }
    // a quad across every grid edge the surface crosses, from the four cells
    // round it; wound by which way the field goes along the edge
    let quads: Vec<Vec<i32>> = (1..nz - 1)
        .into_par_iter()
        .map(|k| {
            let mut idx: Vec<i32> = Vec::new();
            for j in 1..ny - 1 {
                each(j, k, 1, &mut |i| {
                    let v0 = g(i, j, k);
                    for axis in 0..3 {
                        let v1 = match axis {
                            0 => g(i + 1, j, k),
                            1 => g(i, j + 1, k),
                            _ => g(i, j, k + 1),
                        };
                        if (v0 < 0.0) == (v1 < 0.0) {
                            continue;
                        }
                        // the four cells sharing this edge
                        let q: [usize; 4] = match axis {
                            0 => [cid(i, j - 1, k - 1), cid(i, j, k - 1), cid(i, j, k), cid(i, j - 1, k)],
                            1 => [cid(i - 1, j, k - 1), cid(i - 1, j, k), cid(i, j, k), cid(i, j, k - 1)],
                            _ => [cid(i - 1, j - 1, k), cid(i, j - 1, k), cid(i, j, k), cid(i - 1, j, k)],
                        };
                        let a = [index_of[q[0]], index_of[q[1]], index_of[q[2]], index_of[q[3]]];
                        if a.iter().any(|x| *x < 0) {
                            continue;
                        }
                        // Godot's front faces wind clockwise seen from outside
                        if v0 < 0.0 {
                            idx.extend_from_slice(&[a[0], a[2], a[1], a[0], a[3], a[2]]);
                        } else {
                            idx.extend_from_slice(&[a[0], a[1], a[2], a[0], a[2], a[3]]);
                        }
                    }
                });
            }
            idx
        })
        .collect();
    let idx = quads.concat();
    // per vertex: normal, colour, weights
    let h = cell * 0.5;
    let per: Vec<([f32; 3], [f32; 4], [i32; 4], [f32; 4])> = verts
        .par_iter()
        .map(|p| {
            let dx = blocks.field([p[0] + h, p[1], p[2]]) - blocks.field([p[0] - h, p[1], p[2]]);
            let dy = blocks.field([p[0], p[1] + h, p[2]]) - blocks.field([p[0], p[1] - h, p[2]]);
            let dz = blocks.field([p[0], p[1], p[2] + h]) - blocks.field([p[0], p[1], p[2] - h]);
            let l = len([dx, dy, dz]).max(1e-9);
            let n = [dx / l, dy / l, dz / l];
            // how shut in it is: the field along the normal, against how far
            // out each step went
            let mut occ = 0.0;
            let mut w = 0.5;
            for s in 1..=5 {
                let t = soft.max(cell) * 0.9 * s as f32;
                let d = blocks.field([p[0] + n[0] * t, p[1] + n[1] * t, p[2] + n[2] * t]);
                occ += w * (t - d).max(0.0) / t;
                w *= 0.5;
            }
            let shade = (1.0 - ao * occ).clamp(0.35, 1.0);
            // colour and bones from the shapes it is nearest
            let mut col = [0f32; 4];
            let mut cw = 0.0;
            let mut bw: Vec<(i32, f32)> = Vec::new();
            let mut best = (0usize, f32::INFINITY);
            for &si in blocks.owners(*p) {
                let s = &shapes[si as usize];
                let d = sd(s, *p);
                if d < best.1 && s.mode != 2 {
                    best = (si as usize, d);
                }
                let wt = (-(d.max(0.0)) / soft.max(1e-4)).exp();
                if wt < 1e-3 {
                    continue;
                }
                // colour sharper than the weights: a hem, not a smear
                if s.mode != 2 {
                    let wc = (-(d.max(0.0)) / (soft * 0.35).max(1e-4)).exp() * s.strength;
                    for c in 0..4 {
                        col[c] += s.col[c] * wc;
                    }
                    cw += wc;
                }
                if s.bone >= 0 && s.op != 3 && s.mode != 1 {
                    if let Some(e) = bw.iter_mut().find(|e| e.0 == s.bone) {
                        e.1 += wt;
                    } else {
                        bw.push((s.bone, wt));
                    }
                }
            }
            if (cw <= 1e-6 || bw.is_empty()) && best.1 > reach {
                // (none of them near: the nearest there is, then)
                for &si in &blocks.owners {
                    let s = &shapes[si as usize];
                    let d = sd(s, *p);
                    if d < best.1 && s.mode != 2 {
                        best = (si as usize, d);
                    }
                }
            }
            if cw <= 1e-6 {
                col = shapes[best.0].col;
                cw = 1.0;
                bw.push((shapes[best.0].bone.max(0), 1.0));
            }
            if bw.is_empty() {
                bw.push((shapes[best.0].bone.max(0), 1.0));
            }
            for c in 0..4 {
                col[c] /= cw;
            }
            for c in 0..3 {
                col[c] *= shade;
            }
            bw.sort_by(|x, y| y.1.partial_cmp(&x.1).unwrap_or(std::cmp::Ordering::Equal));
            bw.truncate(4);
            let tot: f32 = bw.iter().map(|e| e.1).sum::<f32>().max(1e-9);
            let mut bi = [0i32; 4];
            let mut bwt = [0f32; 4];
            for (q, e) in bw.iter().enumerate() {
                bi[q] = e.0;
                bwt[q] = e.1 / tot;
            }
            (n, col, bi, bwt)
        })
        .collect();
    Some(MeshOut { verts, idx, per })
}

pub struct MeshOut {
    pub verts: Vec<[f32; 3]>,
    pub idx: Vec<i32>,
    pub per: Vec<([f32; 3], [f32; 4], [i32; 4], [f32; 4])>,
}

// ------------------------------------------------------------------- hair
// Strands grown off the hair shell (see `HairStrands` on the script side,
// which this replaces for speed): a ribbon per lock, combed by style.

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> f32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        ((self.0 >> 40) as f32) / ((1u64 << 24) as f32)
    }
    fn range(&mut self, a: f32, b: f32) -> f32 {
        a + (b - a) * self.next()
    }
}

fn norm(v: [f32; 3]) -> [f32; 3] {
    let l = len(v).max(1e-9);
    [v[0] / l, v[1] / l, v[2] / l]
}
fn add(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
}
fn mul(a: [f32; 3], k: f32) -> [f32; 3] {
    [a[0] * k, a[1] * k, a[2] * k]
}
fn cross(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}
fn head_normal(p: [f32; 3]) -> [f32; 3] {
    let q = [p[0], p[1] - 0.125, p[2]];
    norm([q[0] / (0.08 * 0.08), q[1] / (0.11 * 0.11), q[2] / (0.10 * 0.10)])
}
fn keep_out(p: [f32; 3]) -> [f32; 3] {
    let c = [0.0, 0.125, 0.0];
    let r = [0.081, 0.111, 0.101];
    let q = sub(p, c);
    let k = len([q[0] / r[0], q[1] / r[1], q[2] / r[2]]);
    if k < 1.0 && p[1] > 0.05 {
        return add(c, mul(q, 1.0 / k));
    }
    p
}

pub struct HairOut {
    pub v: Vec<[f32; 3]>,
    pub n: Vec<[f32; 3]>,
    pub t: Vec<[f32; 4]>,
    pub uv: Vec<[f32; 2]>,
    pub c: Vec<[f32; 4]>,
    pub idx: Vec<i32>,
}

pub fn hair(pv: &[[f32; 3]], pn: &[[f32; 3]], style: &str, col: [f32; 3], seed: u64) -> HairOut {
    let mut out = HairOut { v: vec![], n: vec![], t: vec![], uv: vec![], c: vec![], idx: vec![] };
    if pv.is_empty() || matches!(style, "bald" | "buzz" | "mohawk") {
        return out;
    }
    let mut rng = Rng(seed.wrapping_mul(2654435761).max(1));
    let long = matches!(style, "long" | "bob");
    let curls = matches!(style, "curly" | "afro");
    let want = if long { 1700 } else if curls { 1500 } else { 1400 };
    let stride = (pv.len() / want).max(1);
    let length: f32 = match style {
        "short" => 0.045, "side_part" => 0.06, "balding" => 0.03, "curly" => 0.03, "afro" => 0.035,
        "bob" => 0.17, "long" => 0.34, "ponytail" | "bun" => 0.05, _ => 0.04,
    };
    let width: f32 = if long { 0.011 } else if curls { 0.007 } else { 0.009 };
    let crown = [0.0, 0.205, 0.03];
    const SEGS: usize = 6;
    let mut i = (rng.next() * stride as f32) as usize % stride;
    while i < pv.len() {
        let root = pv[i];
        let n0 = norm(pn[i]);
        i += stride;
        if n0[1] < -0.6 {
            continue;
        }
        // long hair from the front of the hairline would hang over the face:
        // swept back instead (its direction, below), and none right at it
        if long && root[2] < -0.07 && root[0].abs() < 0.05 {
            continue;
        }
        // nor off the cut edge beside the ear and down the temple, where the
        // shell faces forward and a lock would stick out sideways
        if long && root[1] < 0.13 && root[2] < 0.01 && (n0[2] < -0.3 || root[0].abs() > 0.07) {
            continue;
        }
        let shade = rng.range(0.82, 1.18);
        let c = [col[0] * shade, col[1] * shade, col[2] * shade, 1.0];
        let ln = length * rng.range(0.75, 1.15);
        let mut p = add(root, mul(n0, 0.0008));
        let mut pts = vec![p];
        let mut nrm = vec![n0];
        let ph = rng.next() * std::f32::consts::TAU;
        for k in 0..SEGS {
            let n = head_normal(p);
            let dir;
            if curls {
                let t = k as f32 / SEGS as f32;
                let side = norm(cross(n, [0.0, 1.0, 0.0]));
                let fwd = norm(cross(n, side));
                let out_k = if style == "afro" { 0.35 } else { 0.15 };
                dir = norm(add(add(mul(n, out_k), mul(side, (ph + t * 5.0).cos() * 0.8)),
                    mul(fwd, (ph + t * 5.0).sin() * 0.8)));
            } else {
                let mut away = sub(p, crown);
                away[1] = 0.0;
                let mut away_n = norm(away);
                // long hair is never combed forward, onto the face
                if long && away_n[2] < 0.0 {
                    away_n[2] *= 0.15;
                    away_n = norm(away_n);
                }
                let mut d = if long {
                    // falling: down and back, parted off the crown
                    add([0.0, -1.0, 0.35], mul(away_n, 0.45))
                } else {
                    add([0.0, -0.6, 0.55], mul(away_n, 0.8))
                };
                if style == "side_part" {
                    d = add(d, [(p[0] - 0.02).signum() * 0.9, 0.2, 0.0]);
                }
                if long && p[2] < -0.015 {
                    // in front: swept back over the head, a little aside
                    d = add(d, [(p[0] + 0.001).signum() * 0.35, 0.2, 1.1]);
                }
                let dn = dot(d, n);
                let along = sub(d, mul(n, dn));
                // at the very top there is no 'down' along the scalp: part
                // outward from the crown instead
                d = if len(along) < 0.25 { norm(sub(away_n, mul(n, dot(away_n, n)))) } else { norm(along) };
                if long && (p[1] < 0.07 || p[2] > 0.06) && !(p[2] < 0.0 && p[0].abs() < 0.09) {
                    d = norm(add([0.0, -1.0, 0.0], mul(n, 0.15)));
                }
                dir = d;
            }
            let seg = ln / SEGS as f32;
            let prev = p;
            p = add(p, mul(dir, seg));
            if !curls {
                p = keep_out(p);
                // eased aside from the face over a few steps, not snapped out
                // to the side of it in one
                if p[2] < 0.005 && p[0].abs() < 0.088 && p[1] < 0.16 {
                    let side = (p[0] + 0.0001).signum() * 0.088;
                    p[0] += (side - p[0]) * 0.45;
                }
            }
            // and never a jump: no step longer than the strand's own
            let step = sub(p, prev);
            let sl = len(step);
            if sl > seg * 1.25 {
                p = add(prev, mul(step, seg * 1.25 / sl));
            }
            pts.push(p);
            nrm.push(head_normal(p));
        }
        let base = out.v.len() as i32;
        let last = pts.len() - 1;
        for k in 0..pts.len() {
            let a = pts[k];
            let t2 = k as f32 / last as f32;
            let along = norm(sub(pts[(k + 1).min(last)], pts[k.saturating_sub(1)]));
            let nn = nrm[k];
            let across = norm(cross(along, nn));
            let w = width * (1.0 + (0.45 - 1.0) * t2);
            for e in 0..2 {
                let off = if e == 0 { -0.5 } else { 0.5 };
                out.v.push(add(a, mul(across, w * off)));
                out.n.push(nn);
                out.t.push([along[0], along[1], along[2], 1.0]);
                out.uv.push([if e == 0 { 0.0 } else { 1.0 }, t2]);
                out.c.push(c);
            }
        }
        for k in 0..last {
            let v0 = base + k as i32 * 2;
            out.idx.extend_from_slice(&[v0, v0 + 2, v0 + 1, v0 + 1, v0 + 2, v0 + 3]);
        }
    }
    out
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct Sculpt {
    base: Base<RefCounted>,
}

#[godot_api]
impl Sculpt {
    /// Mesh `shapes` (20 floats each, see the module) in the box `lo`..`hi`
    /// at `cell` spacing. Returns [PackedVector3Array vertices, normals,
    /// PackedColorArray colours, PackedInt32Array indices, PackedInt32Array
    /// bones (4 a vertex), PackedFloat32Array weights (4 a vertex)], or an
    /// empty array.
    /// Hair strands off a hair shell's `verts` and `normals` (`HairStrands`):
    /// [vertices, normals, tangents (4 floats each), uvs, colours, indices],
    /// or an empty array.
    #[func]
    fn hair(&self, verts: PackedVector3Array, normals: PackedVector3Array, style: GString, col: Color,
            seed: i64) -> VarArray {
        let pv: Vec<[f32; 3]> = verts.as_slice().iter().map(|v| [v.x, v.y, v.z]).collect();
        let pn: Vec<[f32; 3]> = normals.as_slice().iter().map(|v| [v.x, v.y, v.z]).collect();
        let h = hair(&pv, &pn, &style.to_string(), [col.r, col.g, col.b], seed as u64);
        let mut arr = VarArray::new();
        if h.v.is_empty() {
            return arr;
        }
        let v: Vec<Vector3> = h.v.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect();
        let n: Vec<Vector3> = h.n.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect();
        let t: Vec<f32> = h.t.iter().flat_map(|p| p.iter().copied()).collect();
        let uv: Vec<Vector2> = h.uv.iter().map(|p| Vector2::new(p[0], p[1])).collect();
        let c: Vec<Color> = h.c.iter().map(|p| Color::from_rgba(p[0], p[1], p[2], p[3])).collect();
        arr.push(&PackedVector3Array::from(v.as_slice()).to_variant());
        arr.push(&PackedVector3Array::from(n.as_slice()).to_variant());
        arr.push(&PackedFloat32Array::from(t.as_slice()).to_variant());
        arr.push(&PackedVector2Array::from(uv.as_slice()).to_variant());
        arr.push(&PackedColorArray::from(c.as_slice()).to_variant());
        arr.push(&PackedInt32Array::from(h.idx.as_slice()).to_variant());
        arr
    }

    /// Where the line `from`..`to` first meets a body that has moved since it was
    /// shaped: `home` puts a point of the world back where it was at rest, one for each
    /// bone. How far along the line (0 to 1), and how far from him it was there: less
    /// than `cloth` where it met him, and where it went by, the place it came nearest.
    ///
    /// What belongs to a bone is asked of by itself, so the flesh that joins two of them
    /// is some millimetres thinner than it is drawn.
    #[func]
    fn met(&self, shapes: PackedFloat32Array, home: Array<Transform3D>, from: Vector3, to: Vector3,
            cloth: f64) -> Vector2 {
        let shapes = parse(shapes.as_slice());
        let mut best = (1.0f32, f32::INFINITY);
        for (b, home) in home.iter_shared().enumerate() {
            if !shapes.iter().any(|s| s.op < 3 && s.bone == b as i32) {
                continue;
            }
            // his own, and what puts groups of them together
            let list: Vec<u16> = (0..shapes.len() as u16)
                .filter(|&i| {
                    let s = &shapes[i as usize];
                    s.op > 3 || (s.op < 3 && s.bone == b as i32)
                })
                .collect();
            let (a, z) = (home * from, home * to);
            let way = z - a;
            let long = way.length().max(1e-6);
            let mut t = 0.0f32;
            // (what blends or squashes a shape makes the distance to it no more than a
            // good guess: short steps, and shorter close to)
            for _ in 0..400 {
                let p = a + way * t;
                let off = field(&shapes, &list, [p.x, p.y, p.z]);
                let met = best.1 < cloth as f32;
                if off < cloth as f32 {
                    if !met || t < best.0 {
                        best = (t, off);
                    }
                    break;
                }
                if !met && off < best.1 {
                    best = (t, off);
                }
                t += ((off - cloth as f32) * 0.6).clamp(0.0008, 0.25) / long;
                if t > 1.0 || (met && t >= best.0) {
                    break;
                }
            }
        }
        Vector2::new(best.0, best.1)
    }

    #[func]
    fn mesh(&self, shapes: PackedFloat32Array, cell: f64, lo: Vector3, hi: Vector3, soft: f64,
            ao: f64) -> VarArray {
        let src = shapes.as_slice();
        let out = crate::pool::by_caller(|| mesh(src, cell as f32, [lo.x, lo.y, lo.z],
            [hi.x, hi.y, hi.z], soft as f32, ao as f32));
        let mut arr = VarArray::new();
        let Some(m) = out else { return arr; };
        let v: Vec<Vector3> = m.verts.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect();
        let n: Vec<Vector3> = m.per.iter().map(|e| Vector3::new(e.0[0], e.0[1], e.0[2])).collect();
        let c: Vec<Color> = m.per.iter().map(|e| Color::from_rgba(e.1[0], e.1[1], e.1[2], e.1[3])).collect();
        let mut b: Vec<i32> = Vec::with_capacity(m.per.len() * 4);
        let mut w: Vec<f32> = Vec::with_capacity(m.per.len() * 4);
        for e in &m.per {
            b.extend_from_slice(&e.2);
            w.extend_from_slice(&e.3);
        }
        arr.push(&PackedVector3Array::from(v.as_slice()).to_variant());
        arr.push(&PackedVector3Array::from(n.as_slice()).to_variant());
        arr.push(&PackedColorArray::from(c.as_slice()).to_variant());
        arr.push(&PackedInt32Array::from(m.idx.as_slice()).to_variant());
        arr.push(&PackedInt32Array::from(b.as_slice()).to_variant());
        arr.push(&PackedFloat32Array::from(w.as_slice()).to_variant());
        // where each is at rest, for the surface's pattern (see `Flesh`)
        let uv: Vec<Vector2> = m.verts.iter().map(|p| Vector2::new(p[0], p[1])).collect();
        let uv2: Vec<Vector2> = m.verts.iter().map(|p| Vector2::new(p[2], 0.0)).collect();
        arr.push(&PackedVector2Array::from(uv.as_slice()).to_variant());
        arr.push(&PackedVector2Array::from(uv2.as_slice()).to_variant());
        arr
    }
}
