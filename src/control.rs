//! Keep physical key transitions distinct from synthetic repeats and button taps.
#[derive(Default, PartialEq, Debug, Clone, Copy)]
enum State {
    #[default]
    Ready,
    Held,
    Locked,
    Finishing,
}
#[repr(u8)]
#[derive(Debug, PartialEq)]
pub enum Action {
    None,
    Start,
    Finish,
    Cancel,
}
#[derive(Default)]
pub struct Control {
    state: State,
}
impl Control {
    pub const fn new() -> Self {
        Self {
            state: State::Ready,
        }
    }
    pub fn mode(&self) -> u8 {
        match self.state {
            State::Held => 1,
            State::Locked => 2,
            _ => 0,
        }
    }
    pub fn update(&mut self, event: u8) -> Action {
        use State::*;
        let (state, action) = match (self.state, event) {
            (Ready, 1) => (Held, Action::Start),
            // A quick Mac Fn tap reserves the double-tap gesture. Never decode a tap.
            (Held, 7) => (Ready, Action::Cancel),
            (Held, 2) | (Locked, 1 | 3 | 4) | (Held, 4) => (Finishing, Action::Finish),
            (Ready, 3 | 4) => (Locked, Action::Start),
            (Held, 3) => (Locked, Action::None),
            (Held | Locked | Finishing, 5) => (Ready, Action::Cancel),
            (_, 6) => (Ready, Action::None),
            _ => return Action::None,
        };
        self.state = state;
        action
    }
}
#[cfg(test)]
mod tests {
    use super::{Action::*, Control};
    #[test]
    fn hold_and_repeat() {
        let mut c = Control::default();
        assert_eq!(
            [1, 1, 2, 2, 1, 6, 1].map(|e| c.update(e)),
            [Start, None, Finish, None, None, None, Start]
        );
    }
    #[test]
    fn hands_free_ignores_release() {
        let mut c = Control::default();
        assert_eq!(
            [1, 3, 2, 1, 2].map(|e| c.update(e)),
            [Start, None, None, Finish, None]
        );
    }
    #[test]
    fn cancel_never_pastes() {
        let mut c = Control::default();
        assert_eq!(
            [1, 5, 2, 4, 4, 5].map(|e| c.update(e)),
            [Start, Cancel, None, Start, Finish, Cancel]
        );
    }
}
