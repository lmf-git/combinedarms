//! A head as a surface over the sphere of directions: the skull with the face
//! on it, and the hair, the beard and the brows, which are the skull's own
//! surface lifted off it where they grow (`Anatomy`).
//!
//! What a man is drawn with across a street; nearer, he is sculpted
//! (`sculpt.rs`). Four thousand directions, fifteen soft bumps at each, for
//! each of three or four layers: in script that was a tenth of a second, and it
//! was the whole of the hitch there was every time a man came back into a fight.
//!
//! The levels it is drawn at further off are the same grid taken every second,
//! fourth and eighth line, so they are the same vertices and only the indices
//! differ, and those are the same for every head there is (`grid`).
//!
//! Numbers and widths as the script had them: a `Vector3` holds singles, and
//! what is worked out from it is a double.

use godot::prelude::{Color, Vector2, Vector3};
use std::f64::consts::{PI, TAU};

pub const LAT: usize = 56;
pub const LON: usize = 72;

/// The cast of a face, each about 1.
pub struct Cast {
    pub nose: f64,
    pub jaw: f64,
    pub brow: f64,
    pub cheek: f64,
    pub lips: f64,
    pub chin: f64,
    pub female: bool,
    pub gape: bool,
}

/// What grows on the skull, if this is not the skull itself.
pub enum Layer<'a> {
    Skin,
    Hair(&'a str),
    Beard(&'a str),
    /// how thick, about 1
    Brows(f64),
}

fn smoothstep(from: f64, to: f64, x: f64) -> f64 {
    let s = ((x - from) / (to - from)).clamp(0.0, 1.0);
    s * s * (3.0 - 2.0 * s)
}

fn lerp(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

/// A soft bump: 1 at (x0, y0), falling off over sx across and sy up and down.
fn g2(x: f64, y: f64, x0: f64, y0: f64, sx: f64, sy: f64) -> f64 {
    let dx = (x - x0) / sx;
    let dy = (y - y0) / sy;
    (-(dx * dx + dy * dy)).exp()
}

fn tint(c: &mut Color, r: f32, g: f32, b: f32, w: f64) {
    *c = c.lerp(Color::from_rgb(r, g, b), w);
}

const MIDDLE: Vector3 = Vector3::new(0.0, 0.110, -0.005);

/// The skull's surface in direction `u` from its middle, and its colour: white
/// where it is only skin.
fn skull(u: Vector3, f: &Cast) -> (Vector3, Color) {
    let (uy, uz) = (u.y as f64, u.z as f64);
    // a head about fifteen centimetres across, twenty front to back, the eyes
    // halfway between the crown and the chin
    let rad = Vector3::new(0.077, 0.116, 0.098) * if f.female { 0.96 } else { 1.0 };
    let mut p = Vector3::new(u.x * rad.x, u.y * rad.y, u.z * rad.z);
    if uy > 0.0 {
        // the crown lower and rounder than the jaw is long
        p.y = (p.y as f64 * 0.86) as f32;
        p.x = (p.x as f64 * (1.0 + 0.06 * (uy * PI).sin())) as f32;
    } else {
        // a face is longer below the eyes than a ball is: room for a jaw and a
        // chin under the mouth
        p.y = (p.y as f64 * 1.12) as f32;
    }
    let y = p.y as f64;
    let front = (-uz).clamp(0.0, 1.0);
    // the jaw: narrower below the cheekbones, and the back of the head under
    // the skull pulls in to the neck
    let low = smoothstep(-0.03, -0.11, y);
    p.x = (p.x as f64 * lerp(1.0, 0.86 * f.jaw, low)) as f32;
    let in_z = if uz > 0.0 {
        lerp(1.0, 0.62, smoothstep(-0.04, -0.11, y))
    } else {
        lerp(1.0, 0.95, low)
    };
    p.z = (p.z as f64 * in_z) as f32;
    // the forehead flatter than the back of the skull
    if uz < 0.0 && y > 0.02 {
        p.z = (p.z as f64 * lerp(1.0, 0.93, smoothstep(0.02, 0.09, y))) as f32;
    }
    let x = p.x as f64;
    let ax = x.abs();
    let mut col = Color::WHITE;
    let mut bump = 0.010 * f.brow * g2(x, y, 0.0, 0.016, 0.055, 0.011) * front;
    let socket = g2(ax, y, 0.031, -0.003, 0.016, 0.012);
    bump -= 0.018 * socket * front;
    tint(&mut col, 0.70, 0.58, 0.56, socket * front * 0.8);
    bump += 0.005 * g2(ax, y, 0.040, -0.048, 0.022, 0.022) * front;
    bump += 0.007 * f.cheek * g2(ax, y, 0.046, -0.026, 0.018, 0.016) * front;
    let ridge = g2(x, y, 0.0, -0.016, 0.0085 * (0.8 + f.nose * 0.2), 0.030);
    let tip = smoothstep(0.010, -0.042, y) * (1.0 - smoothstep(-0.042, -0.054, y));
    bump += 0.040 * f.nose * ridge * tip * front.powi(3);
    let wing = g2(ax, y, 0.012 + 0.003 * f.nose, -0.046, 0.008, 0.007);
    bump += 0.010 * f.nose * wing * front;
    tint(&mut col, 0.72, 0.60, 0.58, g2(x, y, 0.0, -0.054, 0.012, 0.004) * front);
    tint(&mut col, 0.80, 0.68, 0.66, g2(ax, y + ax * 0.4, 0.026, -0.050, 0.004, 0.014) * front * 0.8);
    let lip = g2(x, y, 0.0, -0.067, 0.021, 0.009);
    bump += 0.009 * f.lips * lip * front.powi(2);
    let line = g2(x, y, 0.0, -0.068, 0.021, 0.0022);
    bump -= 0.005 * line * front;
    tint(&mut col, 0.86, 0.55, 0.53, (lip * 1.3).clamp(0.0, 1.0) * front);
    tint(&mut col, 0.45, 0.30, 0.30, line * front * 0.7);
    if f.gape {
        let hole = g2(x, y, 0.0, -0.071, 0.016, 0.009);
        bump -= 0.012 * hole * front;
        tint(&mut col, 0.10, 0.03, 0.03, (hole * 1.6).clamp(0.0, 1.0) * front);
    }
    // the chin: a point of bone under the lip, standing forward of it
    bump += 0.018 * f.chin * g2(x, y, 0.0, -0.108, 0.024, 0.016) * front;
    bump -= 0.004 * g2(x, y, 0.0, -0.084, 0.020, 0.006) * front;
    // the jaw's angle, under each ear, and the line of it to the chin
    bump += 0.007 * f.jaw * g2(ax, y, 0.056, -0.092, 0.012, 0.018);
    bump += 0.003 * f.jaw * g2(ax * 0.5 + y, 0.0, -0.095 + 0.028, 0.0, 0.012, 1.0) * (1.0 - front * 0.5);
    tint(&mut col, 0.80, 0.70, 0.68, smoothstep(-0.112, -0.130, y) * 0.8);
    (MIDDLE + p + u * bump as f32, col)
}

/// Where the scalp is: 1 over the crown and back, falling off at the hairline
/// over the forehead, above the ears, and at the nape.
fn scalp(q: Vector3, u: Vector3, nape: f64) -> f64 {
    let (uz, y) = (u.z as f64, q.y as f64);
    let front = (-uz).clamp(0.0, 1.0);
    // over the forehead high; down the temples to the top of the ear; down the
    // back to the nape
    let line = if uz <= 0.0 {
        lerp(0.020, 0.052, front.powf(0.8))
    } else {
        lerp(0.020, nape, (uz * 1.6).clamp(0.0, 1.0))
    };
    let ear = g2((q.x as f64).abs(), y, 0.075, -0.005, 0.02, 0.03);
    // a soft edge, wider than the gap between two vertices, so the line is not
    // a staircase
    smoothstep(line - 0.014, line + 0.010, y) * (1.0 - ear * 0.9)
}

const NAPE: f64 = -0.055;

fn hair(style: &str, q: Vector3, u: Vector3) -> f64 {
    let (ux, uy, uz) = (u.x as f64, u.y as f64, u.z as f64);
    let (x, y) = (q.x as f64, q.y as f64);
    let front = (-uz).clamp(0.0, 1.0);
    match style {
        "buzz" => 0.0018 * scalp(q, u, NAPE),
        "short" => (0.004 + 0.006 * smoothstep(0.0, 0.09, y)) * scalp(q, u, NAPE),
        "side_part" => {
            let lift =
                0.010 + 0.008 * smoothstep(0.02, 0.10, y) + 0.004 * (x / 0.07).clamp(-1.0, 1.0);
            lift * scalp(q, u, NAPE)
        }
        "curly" => {
            (0.012 + 0.004 * (ux * 60.0).sin() * (uy * 55.0).sin() * (uz * 50.0).sin())
                * scalp(q, u, NAPE)
        }
        "afro" => {
            (0.035 + 0.004 * (ux * 40.0).sin() * (uy * 44.0).sin()) * scalp(q, u, -0.07)
        }
        "mohawk" => {
            0.045 * smoothstep(0.018, 0.010, x.abs()) * smoothstep(0.0, 0.03, y)
                + 0.0012 * scalp(q, u, NAPE)
        }
        // round the sides and the back only
        "balding" => {
            0.005 * scalp(q, u, NAPE) * (1.0 - smoothstep(0.045, 0.075, y + front * 0.03))
        }
        "bob" | "long" | "ponytail" | "bun" => {
            let down = match style {
                "bob" => -0.085,
                "long" => -0.14,
                _ => -0.06,
            };
            // falls down the back and the sides to `down`, standing off the
            // neck as it goes; the face left clear
            let back = 1.0 - front;
            let reach = smoothstep(down - 0.01, down + 0.02, y) * (1.0 - smoothstep(0.12, 0.30, front));
            let on = scalp(q, u, NAPE).max(reach * smoothstep(0.15, 0.4, back));
            let hang = if style == "ponytail" || style == "bun" {
                0.006
            } else {
                0.010 + 0.025 * smoothstep(-0.02, down, y) * back
            };
            hang * on
        }
        _ => 0.0,
    }
}

fn beard(style: &str, q: Vector3, u: Vector3) -> f64 {
    let uz = u.z as f64;
    let (x, y) = (q.x as f64, q.y as f64);
    let ax = x.abs();
    let front = (-uz).clamp(0.0, 1.0);
    let side = (1.0 - uz.abs() * 0.2).clamp(0.0, 1.0);
    let lip_gap = 1.0 - g2(x, y, 0.0, -0.068, 0.020, 0.010);
    let jaw_zone = smoothstep(-0.035, -0.055, y) * smoothstep(-0.135, -0.11, y);
    let moust = g2(x, y, 0.0, -0.058, 0.026, 0.005) * front;
    let goat = g2(x, y, 0.0, -0.092, 0.020, 0.018) * front;
    let full = jaw_zone
        * lip_gap
        * (front * 2.5 + (1.0 - uz.abs()) * 0.8).clamp(0.0, 1.0)
        * (1.0 - smoothstep(0.6, 0.9, -uz) * smoothstep(-0.05, -0.035, y));
    let burns = smoothstep(0.050, 0.070, ax)
        * smoothstep(0.01, -0.03, y)
        * smoothstep(-0.12, -0.08, y)
        * side;
    match style {
        "stubble" => 0.0012 * full.max(moust.max(burns)),
        "moustache" => 0.006 * moust,
        "handlebar" => 0.007 * moust.max(g2(ax, y, 0.030, -0.060, 0.010, 0.006) * front),
        "goatee" => 0.008 * (goat * lip_gap).max(moust * 0.8),
        "full" => 0.012 * full.max(moust * 0.7).max(burns),
        "chinstrap" => {
            0.006 * g2(y + ax * 0.25, 0.0, -0.108, 0.0, 0.012, 1.0) * burns.max(jaw_zone)
        }
        _ => 0.0,
    }
}

/// An arch over each eye, heavier at the inner end.
fn brows(t: f64, q: Vector3, u: Vector3) -> f64 {
    if u.z > -0.3 {
        return 0.0;
    }
    let ax = (q.x as f64).abs();
    let along = ((ax - 0.012) / 0.040).clamp(0.0, 1.0);
    let arch = 0.020 + 0.006 * (along * PI).sin();
    let on = g2(ax, q.y as f64, 0.032, arch, 0.022, 0.0035 * t);
    0.0024 * t * on * (1.2 - 0.4 * along)
}

/// The three corners of each triangle, two to a square of the grid taken every
/// `step` lines, wound the way the engine draws the front of a face.
pub fn grid(step: usize) -> Vec<i32> {
    let mut out = Vec::with_capacity((LAT / step) * (LON / step) * 6);
    for j in (0..LAT).step_by(step) {
        for i in (0..LON).step_by(step) {
            for c in corners(j, i, step) {
                out.extend(c.map(|v| v as i32));
            }
        }
    }
    out
}

fn corners(j: usize, i: usize, step: usize) -> [[usize; 3]; 2] {
    let i2 = (i + step) % LON;
    let (a, b) = (j * LON, (j + step) * LON);
    [[a + i, b + i, a + i2], [a + i2, b + i, b + i2]]
}

/// Where on a picture laid round the head each vertex is.
pub fn uvs() -> Vec<Vector2> {
    let mut out = Vec::with_capacity((LAT + 1) * LON);
    for j in 0..=LAT {
        for i in 0..LON {
            out.push(Vector2::new(i as f32 / LON as f32, j as f32 / LAT as f32));
        }
    }
    out
}

pub struct Shell {
    pub at: Vec<Vector3>,
    pub normal: Vec<Vector3>,
    pub colour: Vec<Color>,
    /// how far out, in metres, each coarser level is: every second, fourth and
    /// eighth line
    pub out_by: [f32; 3],
}

pub fn shell(f: &Cast, layer: &Layer) -> Shell {
    let n = (LAT + 1) * LON;
    let mut at = Vec::with_capacity(n);
    let mut colour = Vec::with_capacity(n);
    for j in 0..=LAT {
        let phi = PI * j as f64 / LAT as f64;
        for i in 0..LON {
            let th = TAU * i as f64 / LON as f64;
            let u = Vector3::new(
                (phi.sin() * th.sin()) as f32,
                phi.cos() as f32,
                (-phi.sin() * th.cos()) as f32,
            );
            let (p, c) = skull(u, f);
            let q = p - MIDDLE;
            let t = match layer {
                Layer::Skin => {
                    at.push(p);
                    colour.push(c);
                    continue;
                }
                Layer::Hair(style) => hair(style, q, u),
                Layer::Beard(style) => beard(style, q, u),
                Layer::Brows(t) => brows(*t, q, u),
            };
            // where nothing grows it is sunk well under the skin, so the skull
            // never shows it between its own vertices
            let off = lerp(-0.012, t + 0.0008, smoothstep(0.0, 0.0012, t));
            at.push(p + u * off as f32);
            colour.push(Color::WHITE);
        }
    }
    // smooth: each corner the mean of the faces round it, and each pole, which
    // is a whole row of the grid in one place, of all of them round that
    let mut normal = vec![Vector3::ZERO; n];
    for j in 0..LAT {
        for i in 0..LON {
            for c in corners(j, i, 1) {
                let face = (at[c[0]] - at[c[2]]).cross(at[c[0]] - at[c[1]]);
                let len = face.length();
                if len > 1e-12 {
                    for v in c {
                        normal[v] += face / len;
                    }
                }
            }
        }
    }
    for row in [0, LAT * LON] {
        let sum = normal[row..row + LON].iter().fold(Vector3::ZERO, |a, b| a + *b);
        normal[row..row + LON].fill(sum);
    }
    for v in normal.iter_mut() {
        let len = v.length();
        *v = if len > 1e-12 { *v / len } else { Vector3::UP };
    }
    let out_by = [2, 4, 8].map(|step| out_by(&at, step));
    Shell { at, normal, colour, out_by }
}

/// The furthest any vertex is from the coarser surface over it.
fn out_by(at: &[Vector3], step: usize) -> f32 {
    let mut worst = 0.0f32;
    for j in (0..LAT).step_by(step) {
        for i in (0..LON).step_by(step) {
            let flat = corners(j, i, step).map(|c| {
                let n = (at[c[0]] - at[c[2]]).cross(at[c[0]] - at[c[1]]);
                let len = n.length();
                (at[c[0]], if len > 1e-12 { n / len } else { Vector3::ZERO })
            });
            for dj in 0..=step {
                for di in 0..=step {
                    let p = at[(j + dj) * LON + (i + di) % LON];
                    let (o, n) = flat[(dj + di > step) as usize];
                    worst = worst.max((p - o).dot(n).abs());
                }
            }
        }
    }
    worst
}
