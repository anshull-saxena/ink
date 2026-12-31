use tinyasr::{Event, Models, Options, Session};

pub struct Dictation<'a> {
    session: Session<'a>,
    model: &'a Models,
    lang: String,
    elapsed: usize,
    quiet: usize,
    text: String,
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
            text: String::new(),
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
                        if !word.join && !self.text.is_empty() {
                            self.text.push(' ');
                        }
                        self.text.push_str(&word.text);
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
        self.text
    }
}

mod bridge;
mod control;
mod wave;
