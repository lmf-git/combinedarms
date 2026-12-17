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
    let h = (0.5 + 0.5 * (b - a) / k).clamp(0.0, 1.0);
    b + (a - b) * h - k * h * (1.0 - h)
}
fn smax(a: f32, b: f32, k: f32) -> f32 {
    -smin(-a, -b, k)
}

fn field(shapes: &[Shape], p: [f32; 3]) -> f32 {
    let mut f = f32::INFINITY;
    let mut stack: [f32; 8] = [0.0; 8];
    let mut top = 0usize;
    for s in shapes {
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
    // the field on the grid, a z slice per task
    let mut grid = vec![0f32; nx * ny * nz];
    grid.par_chunks_mut(nx * ny).enumerate().for_each(|(k, slab)| {
        for j in 0..ny {
            for i in 0..nx {
                slab[j * nx + i] = field(&shapes, at(i, j, k));
            }
        }
    });
    let g = |i: usize, j: usize, k: usize| grid[(k * ny + j) * nx + i];
    // a vertex in each cell the surface passes through: the mean of where it
    // crosses the cell's edges
    let cells = (nx - 1) * (ny - 1) * (nz - 1);
    let cid = |i: usize, j: usize, k: usize| (k * (ny - 1) + j) * (nx - 1) + i;
    let found: Vec<Option<[f32; 3]>> = (0..cells)
        .into_par_iter()
        .map(|c| {
            let i = c % (nx - 1);
            let j = (c / (nx - 1)) % (ny - 1);
            let k = c / ((nx - 1) * (ny - 1));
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
                return None;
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
            Some([o[0] + sum[0] / n * cell, o[1] + sum[1] / n * cell, o[2] + sum[2] / n * cell])
        })
        .collect();
    let mut index_of = vec![-1i32; cells];
    let mut verts: Vec<[f32; 3]> = Vec::new();
    for (c, f) in found.iter().enumerate() {
        if let Some(p) = f {
            index_of[c] = verts.len() as i32;
            verts.push(*p);
        }
    }
    if verts.is_empty() {
        return None;
    }
    // a quad across every grid edge the surface crosses, from the four cells
    // round it; wound by which way the field goes along the edge
    let mut idx: Vec<i32> = Vec::new();
    for k in 1..nz - 1 {
        for j in 1..ny - 1 {
            for i in 1..nx - 1 {
                let v0 = g(i, j, k);
                for axis in 0..3 {
                    let (i1, j1, k1) = match axis {
                        0 => (i + 1, j, k),
                        1 => (i, j + 1, k),
                        _ => (i, j, k + 1),
                    };
                    if i1 >= nx || j1 >= ny || k1 >= nz {
                        continue;
                    }
                    let v1 = g(i1, j1, k1);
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
            }
        }
    }
    // per vertex: normal, colour, weights
    let h = cell * 0.5;
    let per: Vec<([f32; 3], [f32; 4], [i32; 4], [f32; 4])> = verts
        .par_iter()
        .map(|p| {
            let dx = field(&shapes, [p[0] + h, p[1], p[2]]) - field(&shapes, [p[0] - h, p[1], p[2]]);
            let dy = field(&shapes, [p[0], p[1] + h, p[2]]) - field(&shapes, [p[0], p[1] - h, p[2]]);
            let dz = field(&shapes, [p[0], p[1], p[2] + h]) - field(&shapes, [p[0], p[1], p[2] - h]);
            let l = len([dx, dy, dz]).max(1e-9);
            let n = [dx / l, dy / l, dz / l];
            // how shut in it is: the field along the normal, against how far
            // out each step went
            let mut occ = 0.0;
            let mut w = 0.5;
            for s in 1..=5 {
                let t = soft.max(cell) * 0.9 * s as f32;
                let d = field(&shapes, [p[0] + n[0] * t, p[1] + n[1] * t, p[2] + n[2] * t]);
                occ += w * (t - d).max(0.0) / t;
                w *= 0.5;
            }
            let shade = (1.0 - ao * occ).clamp(0.35, 1.0);
            // colour and bones from the shapes it is nearest
            let mut col = [0f32; 4];
            let mut cw = 0.0;
            let mut bw: Vec<(i32, f32)> = Vec::new();
            let mut best = (0usize, f32::INFINITY);
            for (si, s) in shapes.iter().enumerate() {
                if !s.owns || s.op >= 4 {
                    continue;
                }
                let d = sd(s, *p);
                if d < best.1 && s.mode != 2 {
                    best = (si, d);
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

    #[func]
    fn mesh(&self, shapes: PackedFloat32Array, cell: f64, lo: Vector3, hi: Vector3, soft: f64,
            ao: f64) -> VarArray {
        let out = mesh(shapes.as_slice(), cell as f32, [lo.x, lo.y, lo.z], [hi.x, hi.y, hi.z],
            soft as f32, ao as f32);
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
