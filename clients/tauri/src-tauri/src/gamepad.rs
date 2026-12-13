//! Native read-only controller snapshots, with no remote IPC or OS input injection.
use gilrs::{Axis, Button, Gilrs};
use serde::Serialize;
use std::{
    sync::{Arc, Mutex},
    thread,
    time::{Duration, Instant},
};
use tauri::{State, WebviewWindow};

#[derive(Clone, Default, Serialize)]
pub struct Snapshot {
    connected: bool,
    id: String,
    name: String,
    left_x: f32,
    left_y: f32,
    right_x: f32,
    right_y: f32,
    lb: bool,
    rb: bool,
    l3: bool,
    r3: bool,
    a: bool,
    b: bool,
    dpad_up: bool,
    dpad_down: bool,
    lt: f32,
    rt: f32,
}

#[derive(Clone, Default)]
pub struct GamepadState(Arc<Mutex<Option<(Instant, Snapshot)>>>);

impl GamepadState {
    pub fn start() -> Self {
        let state = Self::default();
        let shared = state.0.clone();
        let result = thread::Builder::new().name("spacenova-gamepad".into()).spawn(move || {
            let mut gilrs = match Gilrs::new() {
                Ok(gilrs) => gilrs,
                Err(error) => {
                    eprintln!("SpaceNova gamepad unavailable: {error}");
                    return;
                }
            };
            loop {
                while gilrs.next_event().is_some() {}
                let sample = gilrs.gamepads().next().map(|(id, pad)| {
                    let trigger = |button| pad.button_data(button)
                        .map(|data| data.value()).unwrap_or(0.0).clamp(0.0, 1.0);
                    Snapshot {
                        connected: true,
                        id: format!("{id:?}"),
                        name: pad.name().to_owned(),
                        left_x: pad.value(Axis::LeftStickX),
                        left_y: pad.value(Axis::LeftStickY),
                        right_x: pad.value(Axis::RightStickX),
                        right_y: pad.value(Axis::RightStickY),
                        lb: pad.is_pressed(Button::LeftTrigger),
                        rb: pad.is_pressed(Button::RightTrigger),
                        l3: pad.is_pressed(Button::LeftThumb),
                        r3: pad.is_pressed(Button::RightThumb),
                        a: pad.is_pressed(Button::South),
                        b: pad.is_pressed(Button::East),
                        dpad_up: pad.is_pressed(Button::DPadUp),
                        dpad_down: pad.is_pressed(Button::DPadDown),
                        lt: trigger(Button::LeftTrigger2),
                        rt: trigger(Button::RightTrigger2),
                    }
                }).unwrap_or_default();
                if let Ok(mut latest) = shared.lock() {
                    *latest = Some((Instant::now(), sample));
                }
                thread::sleep(Duration::from_millis(8));
            }
        });
        if let Err(error) = result {
            eprintln!("SpaceNova gamepad worker unavailable: {error}");
        }
        state
    }
}

#[tauri::command]
pub fn gamepad_snapshot(window: WebviewWindow, state: State<'_, GamepadState>) -> Result<Snapshot, String> {
    crate::network::require_local(&window)?;
    let url = window.url().map_err(|error| error.to_string())?;
    if !crate::network::bundled_url(&url) || url.path() != "/game.html" {
        return Err("Gamepad snapshots are restricted to the bundled game".into());
    }
    if !window.is_focused().unwrap_or(false) {
        return Ok(Snapshot::default());
    }
    let latest = state.0.lock().map_err(|_| "Gamepad snapshot unavailable".to_string())?;
    Ok(latest.as_ref()
        .filter(|(at, _)| at.elapsed() < Duration::from_millis(150))
        .map(|(_, snapshot)| snapshot.clone()).unwrap_or_default())
}
