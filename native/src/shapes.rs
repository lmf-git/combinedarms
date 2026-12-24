//! A mesh put together out of a few simple shapes, each used many times over:
//! moved into place, coloured, and all of them one surface.
//!
//! In script it is a crossing of the boundary for every corner of every shape
//! (`SurfaceTool`). A man's trunk is a hundred and twenty balls and tubes, and
//! each round into one already opened up has them made again with the hole in:
//! fifty milliseconds, of which this is a quarter of one.

use godot::prelude::{Color, Transform3D, Vector3};

pub struct Shape<'a> {
    pub at: &'a [Vector3],
    pub normal: &'a [Vector3],
    pub index: &'a [i32],
}

#[derive(Default)]
pub struct Lot {
    pub at: Vec<Vector3>,
    pub normal: Vec<Vector3>,
    pub colour: Vec<Color>,
    pub index: Vec<i32>,
}

impl Lot {
    pub fn add(&mut self, shape: &Shape, to: &Transform3D, colour: Color) {
        let first = self.at.len() as i32;
        self.at.extend(shape.at.iter().map(|v| *to * *v));
        // a normal goes as the inverse the other way up, or a ball squashed
        // flat is lit as if it were round
        let turn = if to.basis.determinant().abs() > 1e-30 {
            to.basis.inverse().transposed()
        } else {
            to.basis
        };
        self.normal.extend(shape.normal.iter().map(|n| {
            let n = turn * *n;
            let len = n.length();
            if len > 0.0 && len.is_finite() { n / len } else { Vector3::UP }
        }));
        self.colour.resize(self.at.len(), colour);
        self.index.extend(shape.index.iter().map(|i| first + i));
    }
}
