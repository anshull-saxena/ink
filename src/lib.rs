use tinyasr::{Event, Models, Options, Session};

pub struct Dictation<'a> {
    session: Session<'a>,
    model: &'a Models,
    lang: String,
    elapsed: usize,
    quiet: usize,
    text: Joiner,
}
// Words that only take a capital because the recognizer was restarted before them.
const LINKS: [&str; 24] = [
    "And", "But", "Or", "So", "Because", "With", "Until", "To", "Of", "In", "On", "At", "For", "From",
    "By", "As", "If", "Then", "Than", "That", "Which", "Who", "When", "While",
];
#[derive(Default)]
struct Joiner {
    text: String,
    // The last words were cut off by us, not ended by the speaker.
    seam: bool,
}
impl Joiner {
    fn add(&mut self, word: &str, join: bool) {
        if !join && !self.text.is_empty() {
            self.text.push(' ');
        }
        let cut = std::mem::take(&mut self.seam) && !join;
        if cut && LINKS.contains(&word.trim_end_matches([',', '.'])) {
            self.text.push_str(&word.to_lowercase());
        } else {
            self.text.push_str(word);
        }
    }
    // The recognizer closes an unfinished sentence with an ellipsis. The speaker never paused there.
    fn cut(&mut self) {
        let kept = self.text.trim_end_matches(['.', '…']).len();
        let end = &self.text[kept..];
        if end.contains('…') || end.len() >= 3 {
            self.text.truncate(kept);
            self.seam = true;
        }
    }
}
impl<'a> Dictation<'a> {
    pub fn new(model: &'a Models, language: &str) -> Result<Self, String> {
        let options = Options {
            low_cpu: true,
            ..Options::default()
        };
        Ok(Self {
            session: Session::new(model, language, options)?,
            model,
            lang: language.to_owned(),
            elapsed: 0,
            quiet: 0,
            text: Joiner::default(),
        })
    }
    // Partials measure responsiveness, but only committed words may reach the caret.
    fn collect(&mut self, events: Vec<Event>) -> bool {
        let mut heard = false;
        for event in events {
            match event {
                Event::Commit(words) => {
                    for word in words {
                        heard = true;
                        self.text.add(&word.text, word.join);
                    }
                }
                Event::Partial { open, tail } => heard |= !open.is_empty() || !tail.is_empty(),
                Event::Eou { .. } => (),
            }
        }
        heard
    }
    pub fn push(&mut self, pcm: &[f32]) -> bool {
        // Keep the model resident, but bound the full-context attention window. Prefer
        // a 160 ms pause after 8 seconds; force a boundary after 16 s of continuous voice.
        const HZ: usize = 16_000;
        let mut heard = false;
        for frame in pcm.chunks(640) {
            self.elapsed += frame.len();
            if frame.iter().map(|v| v * v).sum::<f32>() < 0.000_025 * frame.len() as f32 {
                self.quiet += frame.len();
            } else {
                self.quiet = 0;
            }
            let events = self.session.push(frame);
            heard |= self.collect(events);
            if self.elapsed >= 16 * HZ || (self.elapsed >= 8 * HZ && self.quiet >= 2560) {
                let options = Options {
                    low_cpu: true,
                    ..Options::default()
                };
                if let Ok(next) = Session::new(self.model, &self.lang, options) {
                    let events = self.session.finish();
                    heard |= self.collect(events);
                    self.text.cut();
                    self.session = next;
                    self.elapsed = 0;
                    self.quiet = 0;
                }
            }
        }
        heard
    }
    pub fn finish(mut self) -> String {
        let events = self.session.finish();
        self.collect(events);
        self.text.text
    }
}

mod bridge;
mod control;
mod bar;

#[cfg(test)]
mod tests {
    use super::Joiner;
    fn run(parts: &[&str]) -> String {
        let mut all = Joiner::default();
        for (i, part) in parts.iter().enumerate() {
            if i > 0 {
                all.cut();
            }
            part.split(' ').for_each(|w| all.add(w, false));
        }
        all.text
    }
    #[test]
    fn cuts_leave_no_trace() {
        assert_eq!(run(&["was empty...", "And our"]), "was empty and our");
        assert_eq!(run(&["with rice…", "London is"]), "with rice London is");
        assert_eq!(run(&["old office.", "Until then"]), "old office. Until then");
        assert_eq!(run(&["wait..."]), "wait...");
    }
}
