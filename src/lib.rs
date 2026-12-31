use tinyasr::{Event, Models, Options, Session};

pub struct Dictation<'a> {
    session: Session<'a>,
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
        let events = self.session.push(pcm);
        self.collect(events)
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
