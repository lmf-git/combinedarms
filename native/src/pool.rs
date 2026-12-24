//! Which threads a piece of work goes on.
//!
//! The shared pool, a thread to every core, is for what somebody is standing
//! waiting for: the ground under a scatter, a chunk to be meshed, the sight
//! lines off a radar scope. Anything nobody is waiting for goes on a pool of
//! its own instead, half the cores, and is collected when it is ready. On the
//! shared one it took every worker there was, and whatever the frame did ask
//! for waited behind it: a nuclear burst invalidated a town's worth of route
//! tiles and the frame stood still until they were rebuilt, and fourteen
//! sight lines, a quarter of a millisecond's work, took up to eight hundred
//! and fifty of them while a map was being drawn.
//!
//! A job on one of these pools keeps its own parallel loops on it.
//!
//! And the scripts have threads of their own, for a body being sculpted or the
//! undergrowth being laid, which ask this library for the loops in it like
//! anybody else. Those go by who is asking: see `by_caller`.

use std::sync::OnceLock;
use std::thread::{current, ThreadId};

use rayon::prelude::*;
use rayon::ThreadPool;

fn aside(cell: &'static OnceLock<ThreadPool>, name: &'static str) -> &'static ThreadPool {
    cell.get_or_init(|| {
        let cores = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(4);
        rayon::ThreadPoolBuilder::new()
            .num_threads((cores / 2).max(2))
            .thread_name(move |i| format!("{name} {i}"))
            // One that goes wrong is a picture not drawn or a route not
            // found, and has said so already. Without this it is the game gone.
            .panic_handler(|_| ())
            .build()
            .expect("a pool of threads")
    })
}

/// For routes, and the tiles of the ground they are found over.
pub fn routes() -> &'static ThreadPool {
    static POOL: OnceLock<ThreadPool> = OnceLock::new();
    aside(&POOL, "route")
}

/// For pictures: the map's sheets, and the planet's as it is seen from over
/// it. Not the routes' pool, or men would stand about while a map was drawn.
pub fn pictures() -> &'static ThreadPool {
    static POOL: OnceLock<ThreadPool> = OnceLock::new();
    aside(&POOL, "picture")
}

/// The thread the frames are made on, once somebody is waiting for frames.
static FRAME: OnceLock<ThreadId> = OnceLock::new();

/// The world is up, and this is the thread its frames are made on. Until then
/// everybody is waiting for everything, and it all goes on the shared pool.
pub fn playing() {
    let _ = FRAME.set(current().id());
}

/// `f`, with the parallel loops in it on the shared pool if it is the frame
/// that is asking, and on one of their own if it is some other thread, which
/// is there to keep the frame from waiting. Asked for on the shared pool, a
/// stranger's face was in front of the ground round a new crater, and the
/// frame that wanted the ground stood behind it for up to forty milliseconds.
pub fn by_caller<R: Send>(f: impl FnOnce() -> R + Send) -> R {
    match FRAME.get() {
        Some(id) if *id != current().id() && rayon::current_thread_index().is_none() => {
            static POOL: OnceLock<ThreadPool> = OnceLock::new();
            aside(&POOL, "worker").install(f)
        }
        _ => f(),
    }
}

/// `f` of every number below `n`, in order: a batch of points, mostly, by
/// where each of them stands in it.
///
/// On the shared pool, unless there are no more than `few` of them. Those are
/// done here and now by whoever asked: they are done sooner than the pool can
/// be woken to them, and cannot be kept waiting behind anything else on it.
pub fn each<R: Send>(n: usize, few: usize, f: impl Fn(usize) -> R + Sync + Send) -> Vec<R> {
    if n <= few {
        return (0..n).map(f).collect();
    }
    by_caller(|| (0..n).into_par_iter().with_min_len(few / 4 + 1).map(f).collect())
}
