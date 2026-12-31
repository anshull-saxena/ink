//! 600 ms of real microphone history. 15 columns × 4 bits fit in one native message.
const WINDOW: usize = 640; // 40 ms at 16 kHz
const MASK: u64 = (1 << 60) - 1;
#[derive(Default)]
pub(crate) struct Wave {
    energy: f32,
    count: usize,
    bars: u64,
}
impl Wave {
    pub(crate) fn update(&mut self, samples: &[f32]) -> Option<u64> {
        let before = self.bars;
        for x in samples {
            self.energy += x * x;
            self.count += 1;
            if self.count == WINDOW {
                let rms = (self.energy / WINDOW as f32).sqrt();
                // Gate room noise, then compress the voice range. No effect on ASR samples.
                let height = ((rms - 0.003).max(0.0).sqrt() * 38.0).round().min(15.0) as u64;
                self.bars = ((self.bars << 4) | height) & MASK;
                self.count = 0;
                self.energy = 0.0;
            }
        }
        (before != self.bars).then_some(self.bars)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn follows_samples_not_callback_size() {
        let mut w = Wave::default();
        assert_eq!(w.update(&[0.001; WINDOW]), None);
        assert_eq!(w.update(&[0.02; 127]), None);
        let quiet = w.update(&[0.02; WINDOW - 127]).unwrap();
        let loud = w.update(&[-0.9; WINDOW]).unwrap();
        assert!(quiet > 0 && quiet < loud & 15);
        assert_eq!(loud >> 4, quiet);
        assert_eq!(w.update(&[0.0; WINDOW]), Some(loud << 4));
        assert_eq!(w.update(&[0.0; 14 * WINDOW]), Some(0));
        assert_eq!(w.update(&[0.0; WINDOW]), None);
    }
}
