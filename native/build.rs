//! What the country is made by, as a number.
//!
//! The pictures of the planet, the painted ground and the surveyed roads are
//! kept on disk between runs, and are only good for as long as the code that
//! made them is the code that is here. That used to be judged by the size and
//! the date of the whole library, so a change to how a car crumples threw away
//! seven pictures of the planet, and the next start stood on the loading
//! screen for eighty seconds painting them again, byte for byte the same.
//!
//! So: a fingerprint of just the source that decides them, taken as it is
//! built. Comments and blank lines are not code and are left out.

use std::fs;

/// What decides how high the ground is and what colour.
const PAINTERS: [&str; 5] = ["field.rs", "index.rs", "raster.rs", "sphere.rs", "world.rs"];
/// ...and what lays the roads over it, measures it for the terrain and fills
/// the sky, which the world bake keeps as well.
const MAKERS: [&str; 5] = ["chunk.rs", "cloud.rs", "router.rs", "survey.rs", "tree.rs"];
/// What hands the scripts' side of it over, in lib.rs. The rest of that file
/// is everything else there is.
const HANDED: [&str; 8] = ["ground_mask", "route_many", "set_chart", "set_corridor", "set_segments", "set_world",
    "survey", "survey_limits"];

fn stir(h: &mut u64, text: &str) {
    for l in text.lines() {
        let l = l.trim();
        if l.is_empty() || l.starts_with("//") {
            continue;
        }
        for b in l.bytes().chain([10]) {
            *h = (*h ^ b as u64).wrapping_mul(0x100_0000_01b3);
        }
    }
}

fn main() {
    let read = |f: &str| {
        println!("cargo:rerun-if-changed=src/{f}");
        fs::read_to_string(format!("src/{f}")).unwrap_or_else(|e| panic!("{f}: {e}"))
    };
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-changed=Cargo.lock");
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    // the noise the whole of it is built on is somebody else's
    let lock = fs::read_to_string("Cargo.lock").unwrap_or_default();
    let noise = lock.split("[[package]]").find(|p| p.contains("name = \"fastnoise-lite\"")).unwrap_or("");
    stir(&mut h, noise);
    for f in PAINTERS {
        stir(&mut h, &read(f));
    }
    println!("cargo:rustc-env=PAINTERS={h:016x}");
    for f in MAKERS {
        stir(&mut h, &read(f));
    }
    let glue = read("lib.rs");
    for name in HANDED {
        let at = glue.find(&format!("\n    fn {name}(")).unwrap_or_else(|| panic!("lib.rs has no {name} any more"));
        let end = glue[at..].find("\n    }\n").map_or(glue.len(), |e| at + e);
        stir(&mut h, &glue[at..end]);
    }
    println!("cargo:rustc-env=MAKERS={h:016x}");
}
