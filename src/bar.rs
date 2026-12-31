//! Hybrid: voice controls length, recording mode controls width. No idle clock.
const WINDOW: usize = 320;
#[derive(Default)]
pub(crate) struct Level {
    energy: f32,
    count: usize,
    last: u8,
}
impl Level {
    pub fn update(&mut self, pcm: &[f32]) -> Option<u8> {
        let mut peak = None;
        for x in pcm {
            self.energy += x * x;
            self.count += 1;
            if self.count == WINDOW {
                let rms = (self.energy / WINDOW as f32).sqrt();
                let v = ((rms - 0.003).max(0.0).sqrt() * 255.0 / 0.39).min(255.0) as u8;
                peak = Some(peak.unwrap_or(0).max(v));
                self.energy = 0.;
                self.count = 0;
            }
        }
        let v = peak?;
        if v == self.last || (v > 0 && self.last.abs_diff(v) < 5) {
            return None;
        }
        self.last = v;
        Some(v)
    }
}
#[repr(C)]
#[derive(Clone, Copy)]
pub struct InkBar {
    pub length: f64,
    pub width: f64,
    pub opacity: f64,
}
fn approach(current: f64, target: f64, elapsed: f64) -> f64 {
    let tau = if target > current { 0.065 } else { 0.240 };
    let remaining = (current - target) * (-elapsed / tau).exp();
    if remaining.abs() < 0.01 {
        target
    } else {
        target + remaining
    }
}
#[unsafe(no_mangle)]
pub extern "C" fn ink_bar(current: InkBar, mode: u8, level: u8, seconds: f64) -> InkBar {
    if mode == 0 {
        return InkBar {
            length: 24.,
            width: 1.5,
            opacity: 0.18,
        };
    }
    let v = level as f64 / 255.;
    let target = if v <= 0.25 {
        34. + 32. * v
    } else if v <= 0.60 {
        42. + 40. * (v - 0.25)
    } else {
        56. + 45. * (v - 0.60)
    };
    let width = if mode == 2 { 3.5 } else { 2. };
    InkBar {
        length: approach(current.length.max(34.), target, seconds),
        width,
        opacity: 1.,
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn level_uses_mic_frames() {
        let mut m = Level::default();
        assert_eq!(m.update(&[0.001; WINDOW]), None);
        assert_eq!(m.update(&[0.02; 120]), None);
        let quiet = m.update(&[0.02; 200]).unwrap();
        assert!(quiet > 0 && quiet < 255);
        assert_eq!(m.update(&[-0.7; WINDOW]), Some(255));
        assert_eq!(m.update(&[0.; WINDOW]), Some(0));
        assert_eq!(m.update(&[0.; WINDOW]), None);
    }
    #[test]
    fn hybrid_states_and_framerates() {
        let idle = ink_bar(
            InkBar {
                length: 0.,
                width: 0.,
                opacity: 0.,
            },
            0,
            0,
            0.,
        );
        assert_eq!((idle.length, idle.width, idle.opacity), (24., 1.5, 0.18));
        for fps in [60, 120] {
            let mut b = ink_bar(idle, 1, 0, 0.);
            assert_eq!((b.length, b.width), (34., 2.));
            for _ in 0..fps {
                let next = ink_bar(b, 1, 255, 1. / fps as f64);
                assert!((b.length..=74.).contains(&next.length));
                b = next;
            }
            assert_eq!(b.length, 74.);
            b = ink_bar(b, 2, 0, 0.240);
            assert_eq!(b.width, 3.5);
            assert!((b.length - 48.715).abs() < 0.01);
            assert_eq!(ink_bar(b, 2, 0, 3.).length, 34.);
        }
    }
}
