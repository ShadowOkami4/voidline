//! Live audio bars, as cava drew them for the shell: what the default output
//! plays (its monitor, through PipeWire's Pulse server), 32 bars from low to
//! high notes, 60 times a second, 0..1000. Read only while a client wants
//! them ({"bars":true}); otherwise nothing is recorded.
//!
//!   {"topic":"bars","v":[…32 numbers…]}
//!   {"topic":"bars","error":"…"}      no sound server: the shell uses cava

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

use libpulse_binding::def::BufferAttr;
use libpulse_binding::sample::{Format, Spec};
use libpulse_binding::stream::Direction;
use libpulse_simple_binding::Simple;
use realfft::RealFftPlanner;
use serde_json::json;

use crate::Hub;

pub const BARS: usize = 32;
const RATE: u32 = 48000;
const HOP: usize = (RATE / 60) as usize; // one frame of bars
const SIZE: usize = 4096;                // the window the notes are read from
const LOW: f32 = 50.0;
const HIGH: f32 = 10000.0;

/// Starts and stops the reading as clients come and go.
pub async fn run(hub: Arc<Hub>) {
    let mut want = hub.bars_want.subscribe();
    let mut stop: Option<Arc<AtomicBool>> = None;
    loop {
        let on = *want.borrow_and_update();
        match (on, &stop) {
            (true, None) => {
                let flag = Arc::new(AtomicBool::new(false));
                let (h, f) = (hub.clone(), flag.clone());
                std::thread::spawn(move || read(h, f));
                stop = Some(flag);
            }
            (false, Some(f)) => { f.store(true, Ordering::Relaxed); stop = None; }
            _ => {}
        }
        if want.changed().await.is_err() { return; }
    }
}

fn read(hub: Arc<Hub>, stop: Arc<AtomicBool>) {
    let spec = Spec { format: Format::F32le, channels: 1, rate: RATE };
    let attr = BufferAttr { maxlength: u32::MAX, tlength: u32::MAX, prebuf: u32::MAX, minreq: u32::MAX, fragsize: (HOP * 4) as u32 };
    let s = match Simple::new(None, "voidlined", Direction::Record, Some("@DEFAULT_MONITOR@"), "audio bars", &spec, None, Some(&attr)) {
        Ok(s) => s,
        Err(e) => { hub.send(json!({ "topic": "bars", "error": e.to_string() })); return }
    };
    let mut a = Analyzer::new();
    let mut raw = vec![0u8; HOP * 4];
    let mut samples = vec![0f32; HOP];
    while !stop.load(Ordering::Relaxed) {
        if s.read(&mut raw).is_err() { hub.send(json!({ "topic": "bars", "error": "read" })); return; }
        for (i, c) in raw.chunks_exact(4).enumerate() { samples[i] = f32::from_le_bytes([c[0], c[1], c[2], c[3]]); }
        if let Some(out) = a.push(&samples) { hub.send(json!({ "topic": "bars", "v": out })); }
    }
}

/// From one frame of sound (HOP samples) to bars, as cava does: notes on a
/// logarithmic scale, loudness that adapts, bars that fall with gravity.
pub struct Analyzer {
    fft: Arc<dyn realfft::RealToComplex<f32>>,
    input: Vec<f32>,
    spectrum: Vec<realfft::num_complex::Complex<f32>>,
    window: Vec<f32>,
    edges: Vec<usize>,
    lift: Vec<f32>,
    ring: Vec<f32>,
    sens: f32,
    mem: [f32; BARS],
    fall: [f32; BARS],
    silent: u32,
}

impl Analyzer {
    pub fn new() -> Self {
        let fft = RealFftPlanner::<f32>::new().plan_fft_forward(SIZE);
        let window = (0..SIZE).map(|i| 0.5 - 0.5 * (std::f32::consts::TAU * i as f32 / (SIZE - 1) as f32).cos()).collect();
        // Bar edges, spaced as notes are, as FFT bins.
        let bin = RATE as f32 / SIZE as f32;
        let edges: Vec<usize> = (0..=BARS).map(|i| {
            let f = LOW * (HIGH / LOW).powf(i as f32 / BARS as f32);
            ((f / bin).round() as usize).clamp(1, SIZE / 2)
        }).collect();
        // High notes carry less energy: lift them, as cava's equalizer does.
        let lift = (0..BARS).map(|i| ((edges[i] + edges[i + 1]) as f32 * 0.5 * bin / LOW).powf(0.6)).collect();
        Analyzer { input: fft.make_input_vec(), spectrum: fft.make_output_vec(), fft, window, edges, lift,
                   ring: vec![0.0; SIZE], sens: 1.0, mem: [0.0; BARS], fall: [0.0; BARS], silent: 0 }
    }

    /// The bars for this frame, 0..1000; None while it is silent and the
    /// bars are already down.
    pub fn push(&mut self, samples: &[f32]) -> Option<Vec<u32>> {
        let n = samples.len().min(SIZE);
        self.ring.copy_within(n.., 0);
        self.ring[SIZE - n..].copy_from_slice(&samples[samples.len() - n..]);
        for i in 0..SIZE { self.input[i] = self.ring[i] * self.window[i]; }
        self.fft.process(&mut self.input, &mut self.spectrum).ok()?;
        let mut bars = [0f32; BARS];
        let mut loud = false;
        for b in 0..BARS {
            let (a, z) = (self.edges[b], self.edges[b + 1].max(self.edges[b] + 1).min(self.spectrum.len()));
            let peak = self.spectrum[a..z].iter().map(|c| c.norm()).fold(0f32, f32::max);
            bars[b] = (peak * self.lift[b] / SIZE as f32).sqrt() * self.sens * 4.0;
            if bars[b] > 0.02 { loud = true; }
        }
        // Lower when bars hit the top, slowly higher while it plays quietly.
        if bars.iter().any(|&v| v > 1.0) { self.sens *= 0.985; } else if loud { self.sens = (self.sens * 1.002).min(20.0); }
        for b in 0..BARS {
            let v = bars[b].min(1.0);
            if v >= self.mem[b] { self.mem[b] = v; self.fall[b] = 0.0; }
            else { self.fall[b] += 0.0028; self.mem[b] = (self.mem[b] - self.fall[b] * self.fall[b] * 60.0).max(v); }
        }
        self.silent = if loud { 0 } else { self.silent + 1 };
        if self.silent > 60 && self.mem.iter().all(|&v| v == 0.0) { return None; }
        Some(self.mem.iter().map(|v| (v.clamp(0.0, 1.0) * 1000.0).round() as u32).collect())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tone(hz: f32, frames: usize) -> Vec<u32> {
        let mut a = Analyzer::new();
        let mut last = Vec::new();
        for f in 0..frames {
            let s: Vec<f32> = (0..HOP).map(|i| 0.3 * (std::f32::consts::TAU * hz * (f * HOP + i) as f32 / RATE as f32).sin()).collect();
            if let Some(v) = a.push(&s) { last = v; }
        }
        last
    }
    fn loudest(v: &[u32]) -> usize { (0..v.len()).max_by_key(|&i| v[i]).unwrap() }
    fn bar_of(hz: f32) -> usize { ((hz / LOW).ln() / (HIGH / LOW).ln() * BARS as f32) as usize }

    #[test]
    fn notes_land_in_their_bars() {
        for hz in [80.0, 440.0, 2000.0, 6000.0] {
            let v = tone(hz, 120);
            let b = loudest(&v);
            assert!(b.abs_diff(bar_of(hz)) <= 1, "{hz} Hz: loudest bar {b}, expected about {}: {v:?}", bar_of(hz));
            assert!(v[b] > 300 && v[b] <= 1000, "{hz} Hz too weak or strong: {v:?}");
        }
    }
    #[test]
    fn silence_goes_quiet() {
        let mut a = Analyzer::new();
        let mut out = 0;
        for _ in 0..120 { if a.push(&vec![0.0; HOP]).is_some() { out += 1; } }
        assert!(out <= 62, "silence keeps sending: {out}");
    }
}
