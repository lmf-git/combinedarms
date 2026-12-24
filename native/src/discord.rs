//! Direct Discord RPC over the application's local IPC socket.
//! No Discord SDK or third-party IPC crate is used.
//!
//! Whoever is at the other end of that socket answers in their own time. The
//! game used to shake hands from its own frame, waiting up to half a second
//! for the reply, and when none came it dropped the line and rang again five
//! seconds later: with a Discord too busy to answer, half a second of nothing
//! on the screen, every five seconds. (On Windows the pipe has no time limit,
//! and it would have waited for ever.) So the talking is done by a thread of
//! its own (`talk`). The game says what it is doing and gets on with it.

use godot::prelude::*;
use std::io::{Read, Write};
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::OnceLock;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

#[cfg(unix)]
use std::os::unix::net::UnixStream;

#[cfg(windows)]
use std::fs::OpenOptions;

enum IpcStream {
    #[cfg(unix)]
    Unix(UnixStream),
    #[cfg(windows)]
    Pipe(std::fs::File),
}

impl IpcStream {
    fn write_all(&mut self, bytes: &[u8]) -> bool {
        match self {
            #[cfg(unix)]
            IpcStream::Unix(s) => s.write_all(bytes).is_ok(),
            #[cfg(windows)]
            IpcStream::Pipe(s) => s.write_all(bytes).is_ok(),
        }
    }

    fn read_exact(&mut self, bytes: &mut [u8]) -> bool {
        match self {
            #[cfg(unix)]
            IpcStream::Unix(s) => s.read_exact(bytes).is_ok(),
            #[cfg(windows)]
            IpcStream::Pipe(s) => s.read_exact(bytes).is_ok(),
        }
    }
}

/// What the presence is to say.
#[derive(Clone, PartialEq)]
struct Said {
    app_id: String,
    details: String,
    state: String,
}

/// What the game tells the thread that does the talking.
enum Word {
    Say(Said),
    /// The game is closing. Answered once the line is down.
    Close(Sender<()>),
}

/// The least there is between two things said to Discord, which takes no
/// notice of more, and between two tries at reaching one that is not there.
const EVERY: Duration = Duration::from_secs(5);
/// How long it is given to answer.
const PATIENCE: Duration = Duration::from_millis(500);

static TALKER: OnceLock<Sender<Word>> = OnceLock::new();

fn talker() -> &'static Sender<Word> {
    TALKER.get_or_init(|| {
        let (tx, rx) = mpsc::channel();
        // Without a thread to be had there is no presence, and that is all:
        // what is said to a line nobody is on goes nowhere.
        let _ = std::thread::Builder::new()
            .name("discord".into())
            .spawn(move || talk(rx));
        tx
    })
}

/// Pass on the last thing the game said, once Discord will take it. Asleep
/// while there is nothing it has not been told.
fn talk(rx: Receiver<Word>) {
    let mut ipc = DiscordIpc::default();
    let mut want: Option<Said> = None;
    let mut told: Option<Said> = None;
    let mut due = Instant::now();
    loop {
        let word = if want == told {
            rx.recv().map_err(|_| RecvTimeoutError::Disconnected)
        } else {
            rx.recv_timeout(due.saturating_duration_since(Instant::now()))
        };
        match word {
            Ok(Word::Say(s)) => want = Some(s),
            Ok(Word::Close(down)) => {
                ipc.stream = None;
                (want, told) = (None, None);
                let _ = down.send(());
            }
            Err(RecvTimeoutError::Timeout) => {}
            Err(RecvTimeoutError::Disconnected) => return,
        }
        if want == told || Instant::now() < due {
            continue;
        }
        due = Instant::now() + EVERY;
        if want.as_ref().is_some_and(|s| ipc.say(s)) {
            told = want.clone();
        }
    }
}

fn unix_now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |t| t.as_secs())
}

#[derive(Default)]
struct DiscordIpc {
    stream: Option<IpcStream>,
    nonce: u64,
    /// When the game was first said to be running, which is what the line
    /// counts from.
    start: u64,
}

impl DiscordIpc {
    fn say(&mut self, s: &Said) -> bool {
        if !self.connect(&s.app_id) {
            return false;
        }
        if self.start == 0 {
            self.start = unix_now();
        }
        self.set_activity(&s.details, &s.state, self.start)
    }

    fn connect(&mut self, app_id: &str) -> bool {
        if self.stream.is_some() {
            return true;
        }
        let Some(stream) = open_ipc() else {
            return false;
        };
        self.stream = Some(stream);
        let hand = format!(
            "{{\"v\":1,\"client_id\":\"{}\"}}",
            json_escape(app_id)
        );
        // Its answer is that it is there. What it says is nothing to us.
        let mut head = [0u8; 8];
        let there = self.stream.as_mut().is_some_and(|stream| {
            send_frame(stream, 0, hand.as_bytes()) && stream.read_exact(&mut head)
        });
        if !there {
            self.stream = None;
        }
        there
    }

    fn set_activity(&mut self, details: &str, state: &str, start: u64) -> bool {
        let Some(stream) = self.stream.as_mut() else {
            return false;
        };
        self.nonce += 1;
        let pid = std::process::id();
        let body = format!(
            "{{\"cmd\":\"SET_ACTIVITY\",\"args\":{{\"pid\":{},\"activity\":{{\"details\":\"{}\",\"state\":\"{}\",\"timestamps\":{{\"start\":{}}}}}}},\"nonce\":\"discord-{}\"}}",
            pid,
            json_escape(details),
            json_escape(state),
            start,
            self.nonce
        );
        if !send_frame(stream, 1, body.as_bytes()) {
            self.stream = None;
            return false;
        }
        true
    }
}

fn open_ipc() -> Option<IpcStream> {
    #[cfg(unix)]
    {
        let mut paths = Vec::new();
        if let Ok(dir) = std::env::var("XDG_RUNTIME_DIR") {
            paths.push(format!("{}/discord-ipc-0", dir));
        }
        if let Ok(dir) = std::env::var("TMPDIR") {
            paths.push(format!("{}/discord-ipc-0", dir));
        }
        if let Ok(home) = std::env::var("HOME") {
            paths.push(format!("{}/.config/discord/discord-ipc-0", home));
        }
        for path in paths {
            if let Ok(s) = UnixStream::connect(path) {
                let _ = s.set_read_timeout(Some(PATIENCE));
                let _ = s.set_write_timeout(Some(PATIENCE));
                return Some(IpcStream::Unix(s));
            }
        }
    }

    #[cfg(windows)]
    {
        for i in 0..10 {
            let pipe = format!(r"\\.\pipe\discord-ipc-{}", i);
            if let Ok(f) = OpenOptions::new()
                .read(true)
                .write(true)
                .open(&pipe)
            {
                return Some(IpcStream::Pipe(f));
            }
        }
    }
    None
}

fn send_frame(stream: &mut IpcStream, opcode: u32, body: &[u8]) -> bool {
    let mut packet = Vec::with_capacity(8 + body.len());
    packet.extend_from_slice(&opcode.to_le_bytes());
    packet.extend_from_slice(&(body.len() as u32).to_le_bytes());
    packet.extend_from_slice(body);
    stream.write_all(&packet)
}

fn title_words(s: &str) -> String {
    s.split_whitespace()
        .map(|word| {
            let mut chars = word.chars();
            match chars.next() {
                Some(first) => {
                    let mut out = first.to_uppercase().to_string();
                    out.extend(chars);
                    out
                }
                None => String::new(),
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c.is_control() => {
                out.push_str(&format!("\\u{:04x}", c as u32));
            }
            c => out.push(c),
        }
    }
    out
}

/// The mission's name as the presence gives it.
fn mission_name(mission: &str) -> &str {
    match mission {
        "takeoff" => "Runway Operations",
        "landing" => "Approach",
        "ramp" => "Ramp",
        "free" => "Free Flight",
        "patrol" => "Patrol",
        "conquest" => "Conquest",
        "rush" => "Rush",
        "warlords" => "Warlords",
        "tdm" => "Team Deathmatch",
        "ffa" => "Free For All",
        "cqb" => "Street Fight",
        "ground" => "Ground Combat",
        "arms" => "Combined Arms",
        "range" => "Firing Range",
        "carrier" => "Carrier Trap",
        "launch" => "Orbital Launch",
        "moon" => "Lunar Mission",
        "strike" => "Strike",
        "sandbox" => "Sandbox",
        other => other,
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct DiscordPresence {
    /// What the game last said, as it said it: it says it every frame.
    last: Option<(GString, GString, GString, bool)>,
    base: Base<RefCounted>,
}

#[godot_api]
impl DiscordPresence {
    #[func]
    fn update_presence(
        &mut self,
        app_id: GString,
        mission: GString,
        selected: GString,
        in_hangar: bool,
    ) {
        let now = (app_id, mission, selected, in_hangar);
        if self.last.as_ref() == Some(&now) {
            return;
        }
        let details = if in_hangar {
            "In the menu".to_string()
        } else {
            mission_name(&now.1.to_string()).to_string()
        };
        // The game says what you are doing in its own words when it can: "@"
        // and then the line itself -- on foot, driving, sailing or flying, by
        // name. A bare id is still taken as an aeroplane, as it always was.
        let selected = now.2.to_string();
        let state = if let Some(said) = selected.strip_prefix('@') {
            said.to_string()
        } else if selected == "foot" {
            "On foot".to_string()
        } else if !selected.is_empty() {
            format!("Flying {}", title_words(&selected.replace(':', " ")))
        } else {
            "Combined Arms".to_string()
        };
        let _ = talker().send(Word::Say(Said { app_id: now.0.to_string(), details, state }));
        self.last = Some(now);
    }

    /// The game is closing: hang up, which is what takes the line down. Waited
    /// for, so that the thread is not still talking when this code is unloaded
    /// from under it, but for no longer than an answer is ever waited for.
    #[func]
    fn shutdown_native(&mut self) {
        self.last = None;
        if let Some(tx) = TALKER.get() {
            let (down, hung_up) = mpsc::channel();
            if tx.send(Word::Close(down)).is_ok() {
                let _ = hung_up.recv_timeout(PATIENCE);
            }
        }
    }
}
