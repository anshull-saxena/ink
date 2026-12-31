//! Native hosts own the microphone and OS permissions. See ink.h for ownership.
use super::{Dictation, Models, control::Control};
use std::{
    ffi::{CStr, CString, c_char},
    ptr,
    sync::{Mutex, OnceLock},
};
static MODEL: OnceLock<(Models, String)> = OnceLock::new();
static CONTROL: Mutex<Control> = Mutex::new(Control::new());
#[unsafe(no_mangle)]
extern "C" fn ink_event(event: u8) -> u8 {
    CONTROL.lock().unwrap().update(event) as u8
}
#[unsafe(no_mangle)]
unsafe extern "C" fn ink_load(path: *const c_char, lang: *const c_char) -> bool {
    if MODEL.get().is_some() || path.is_null() || lang.is_null() {
        return false;
    }
    let Ok(path) = unsafe { CStr::from_ptr(path) }.to_str() else {
        return false;
    };
    let Ok(lang) = unsafe { CStr::from_ptr(lang) }.to_str() else {
        return false;
    };
    let Ok(mut model) = Models::load_file(path) else {
        return false;
    };
    if !model.langs().contains(&lang) {
        return false;
    }
    model.set_threads(std::thread::available_parallelism().map_or(1, |n| n.get().min(4)));
    MODEL.set((model, lang.to_owned())).is_ok()
}
#[unsafe(no_mangle)]
extern "C" fn ink_mode() -> u8 {
    CONTROL.lock().unwrap().mode()
}
struct Recording {
    speech: Dictation<'static>,
    level: super::bar::Level,
}
#[unsafe(no_mangle)]
extern "C" fn ink_start() -> *mut Recording {
    let Some((model, lang)) = MODEL.get() else {
        return ptr::null_mut();
    };
    Dictation::new(model, lang).map_or(ptr::null_mut(), |d| {
        Box::into_raw(Box::new(Recording {
            speech: d,
            level: Default::default(),
        }))
    })
}
#[unsafe(no_mangle)]
unsafe extern "C" fn ink_level(
    recording: *mut Recording,
    samples: *const f32,
    count: usize,
) -> i32 {
    if recording.is_null() || samples.is_null() {
        return -1;
    }
    // Same serial caller, borrowed samples and lifetime as ink_push.
    unsafe {
        (*recording)
            .level
            .update(std::slice::from_raw_parts(samples, count))
            .map_or(-1, i32::from)
    }
}
#[unsafe(no_mangle)]
unsafe extern "C" fn ink_push(recording: *mut Recording, samples: *const f32, count: usize) {
    if recording.is_null() || samples.is_null() {
        return;
    }
    // Caller provides a live, uniquely owned recording and count initialized samples.
    unsafe {
        (*recording)
            .speech
            .push(std::slice::from_raw_parts(samples, count));
    }
}
#[unsafe(no_mangle)]
unsafe extern "C" fn ink_stop(recording: *mut Recording, cancel: bool) -> *mut c_char {
    if recording.is_null() {
        return ptr::null_mut();
    }
    let session = unsafe { Box::from_raw(recording) };
    if cancel {
        return ptr::null_mut();
    }
    CString::new(session.speech.finish()).map_or(ptr::null_mut(), CString::into_raw)
}
#[unsafe(no_mangle)]
unsafe extern "C" fn ink_free(text: *mut c_char) {
    if !text.is_null() {
        drop(unsafe { CString::from_raw(text) });
    }
}
