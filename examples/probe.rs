//! Replay raw 16 kHz mono f32le speech without opening a microphone or touching the clipboard.
use ink_dictation::Dictation;
use std::{env, fs, time::Instant};
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<_> = env::args().collect();
    if args.len() != 4 {
        return Err("usage: probe model.tzf language audio.f32le".into());
    }
    let bytes = fs::read(&args[3])?;
    if bytes.is_empty() || bytes.len() % 4 != 0 {
        return Err("invalid PCM length".into());
    }
    let pcm: Vec<_> = bytes
        .chunks_exact(4)
        .map(|x| f32::from_le_bytes(x.try_into().unwrap()))
        .collect();
    let start = Instant::now();
    let mut model = tinyasr::Models::load_file(&args[1])?;
    model.set_threads(4);
    println!(
        "load={:?} chunk={}ms audio={}ms",
        start.elapsed(),
        model.chunk_ms(),
        pcm.len() / 16
    );
    for _ in 0..5 {
        let t = Instant::now();
        let mut d = Dictation::new(&model, &args[2])?;
        let mut first = None;
        for (i, x) in pcm.chunks(320).enumerate() {
            if d.push(x) {
                first.get_or_insert(((i + 1) * 320).min(pcm.len()) / 16);
            }
        }
        let stop = Instant::now();
        let text = d.finish();
        let finish = stop.elapsed();
        println!(
            "first_audio_ms={first:?} finish={finish:?} speed={:.2}x {text}",
            pcm.len() as f64 / 16000. / t.elapsed().as_secs_f64()
        );
    }
    Ok(())
}
