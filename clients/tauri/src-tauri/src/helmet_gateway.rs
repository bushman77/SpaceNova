//! Explicitly started, time-limited HTTPS headset gateway and local pairing.
//! Local pairing grants read-only filtered world telemetry, never pilot authority.
use crate::sbs_relay_probe::{gateway_tls, parse_request, private_lan, random_token, tokens_match};
use std::{net::{Ipv4Addr, IpAddr, SocketAddr}, sync::{Arc, Mutex, OnceLock}, time::{Duration, Instant}};
use tauri::{AppHandle, WebviewWindow};
use tokio::{io::{AsyncReadExt, AsyncWriteExt, AsyncWrite}, net::{TcpListener, TcpStream}, sync::{Semaphore, Notify}, time::timeout};
use tokio_rustls::TlsAcceptor;

const PAGE: &str = include_str!("../../ui/helmet-gateway.html");
const BUNDLE: &str = "helmet_gateway.js";
// Separate from Phoenix's legacy HTTPS headset (4443) and telemetry (4455).
const GATEWAY_PORT: u16 = 4460;
const LIFETIME: Duration = Duration::from_secs(600);
const REQUEST_TIMEOUT: Duration = Duration::from_secs(12);
const MAX_HEADERS: usize = 8192;
const MAX_WORLD_BYTES: usize = 256 * 1024;

#[derive(Clone)]
struct WorldFrame {
    seq: u64,
    body: Arc<Vec<u8>>,
}

#[derive(Default)]
struct WorldStream {
    latest: Mutex<Option<WorldFrame>>,
    updated: Notify,
    frames_served: std::sync::atomic::AtomicU64,
}

use std::sync::atomic::Ordering;
struct Pairing {
    invitation: Option<String>,
    session: Option<String>,
    expires: Instant,
}
impl Pairing {
    fn redeem(&mut self, candidate: &str) -> Result<Option<String>, String> {
        if Instant::now() >= self.expires ||
            !self.invitation.as_deref().is_some_and(|expected| tokens_match(expected, candidate)) {
            return Ok(None);
        }
        let session = random_token()?;
        self.invitation = None;
        self.session = Some(session.clone());
        Ok(Some(session))
    }
    fn authorized(&self, candidate: &str) -> bool {
        Instant::now() < self.expires &&
            self.session.as_deref().is_some_and(|expected| tokens_match(expected, candidate))
    }
}
struct ActiveGateway {
    task: tauri::async_runtime::JoinHandle<()>,
    pairing: Arc<Mutex<Pairing>>,
    world: Arc<WorldStream>,
}
static GATEWAY: OnceLock<Mutex<Option<ActiveGateway>>> = OnceLock::new();

fn active() -> &'static Mutex<Option<ActiveGateway>> {
    GATEWAY.get_or_init(|| Mutex::new(None))
}

#[derive(serde::Serialize)]
pub struct GatewayStatus {
    running: bool,
    paired: bool,
    frames_served: u64,
}

#[tauri::command]
pub fn helmet_gateway_status(window: WebviewWindow) -> Result<GatewayStatus, String> {
    crate::network::require_local(&window)?;
    let state = active().lock().map_err(|_| "Gateway state locked.")?;
    if let Some(gateway) = state.as_ref() {
        let pair = gateway.pairing.lock().map_err(|_| "Pairing state locked.")?;
        let running = Instant::now() < pair.expires;
        Ok(GatewayStatus {running, paired: running && pair.session.is_some(),
            frames_served: gateway.world.frames_served.load(Ordering::Relaxed)})
    } else {
        Ok(GatewayStatus {running: false, paired: false, frames_served: 0})
    }
}

fn bind_address(value: &str) -> Result<SocketAddr, String> {
    let ip: Ipv4Addr = value.parse().map_err(|_| "Enter a private IPv4 address.")?;
    if !private_lan(ip) || ip.to_string() != value {
        return Err("The gateway requires an explicit private IPv4 address.".into());
    }
    Ok(SocketAddr::from((ip, GATEWAY_PORT)))
}

#[derive(Debug, PartialEq, Eq)]
enum Route { Page, Bundle, Pair, Session, World(u64) }

fn route(method: &str, path: &str) -> Option<Route> {
    match (method, path) {
        ("GET", "/helmet") => Some(Route::Page),
        ("GET", "/helmet_gateway.js") => Some(Route::Bundle),
        ("POST", "/helmet/pair") => Some(Route::Pair),
        ("GET", "/helmet/session") => Some(Route::Session),
        ("GET", path) => {
            let raw = path.strip_prefix("/helmet/world?since=")?;
            if raw.is_empty() || raw.len() > 16 || !raw.bytes().all(|c| c.is_ascii_digit()) {
                return None;
            }
            let since = raw.parse::<u64>().ok()?;
            (since <= 9_007_199_254_740_991).then_some(Route::World(since))
        }
        _ => None,
    }
}

fn bundled_renderer(app: &AppHandle) -> Result<Vec<u8>, String> {
    let resolver = app.asset_resolver();
    // The Tauri CLI may serve frontendDist from its dev server rather than
    // embed it. In debug builds, read ONLY the fixed staged bundle in that
    // case. Never accept an IPC/request-supplied filesystem path.
    let bytes = if let Some(key) = resolver.iter().find_map(|(key, _)| {
        (key.trim_start_matches('/') == BUNDLE).then(|| key.to_string())
    }) {
        resolver.get(key).ok_or("Cannot load packaged headset bundle.")?.bytes
    } else {
        #[cfg(debug_assertions)]
        {
            let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("../dist/ui").join(BUNDLE);
            std::fs::read(path).map_err(|error| format!(
                "Staged headset bundle missing: {error}. Run npm run dev from clients/tauri."
            ))?
        }
        #[cfg(not(debug_assertions))]
        {
            return Err("Packaged headset bundle missing. Rebuild native assets.".into());
        }
    };
    if bytes.is_empty() {
        return Err("Headset bundle is empty.".into());
    }
    // No index.html fallback or arbitrary file serving.
    if bytes.iter().copied().find(|byte| !byte.is_ascii_whitespace()) == Some(b'<') {
        return Err("Headset bundle resolved to HTML instead of JavaScript.".into());
    }
    Ok(bytes)
}

#[tauri::command]
pub async fn start_helmet_gateway(app: AppHandle, window: WebviewWindow, address: String) -> Result<String, String> {
    crate::network::require_local(&window)?;
    let address = bind_address(&address)?;
    let tls = TlsAcceptor::from(gateway_tls(&app)?);
    let bundle = Arc::new(bundled_renderer(&app)?);
    let listener = TcpListener::bind(address).await.map_err(|e| format!("Cannot bind headset gateway: {e}"))?;
    let mut state = active().lock().map_err(|_| "Gateway state locked.")?;
    if state.is_some() {
        return Err("Stop the previous gateway first.".into());
    }
    let invitation = random_token()?;
    let pairing = Arc::new(Mutex::new(Pairing {
        invitation: Some(invitation.clone()),
        session: None,
        expires: Instant::now() + LIFETIME,
    }));
    let shared = Arc::clone(&pairing);
    let world = Arc::new(WorldStream::default());
    let task_world = Arc::clone(&world);
    let task = tauri::async_runtime::spawn(async move {
        let _ = timeout(LIFETIME, serve(listener, tls, bundle, address, shared, task_world)).await;
    });
    *state = Some(ActiveGateway {task, pairing, world});
    // Fragment-only secret. Do not put it in a query, status label or logs.
    Ok(format!("https://{address}/helmet#{invitation}"))
}

#[tauri::command]
pub async fn stop_helmet_gateway(window: WebviewWindow) -> Result<(), String> {
    crate::network::require_local(&window)?;
    let gateway = active().lock().map_err(|_| "Gateway state locked.")?.take();
    if let Some(gateway) = gateway {
        {
            let mut pair = gateway.pairing.lock().map_err(|_| "Pairing state locked.")?;
            pair.invitation = None;
            pair.session = None;
            pair.expires = Instant::now();
        }
        gateway.task.abort();
        let _ = gateway.task.await;
    }
    Ok(())
}

// Called only by the existing local-only desktop publishing command, with
// the native allowlisted projection. No new network subscription or IPC.
pub(crate) fn world_active() -> bool {
    active().lock().ok().and_then(|state| {
        state.as_ref().and_then(|gateway| gateway.pairing.lock().ok()
            .map(|pair| Instant::now() < pair.expires))
    }).unwrap_or(false)
}

pub(crate) fn publish_filtered_world(map: &serde_json::Value, view: Option<&serde_json::Value>) -> Result<(), String> {
    let state = active().lock().map_err(|_| "Gateway state locked.")?;
    let Some(gateway) = state.as_ref() else { return Ok(()) };
    let pair = gateway.pairing.lock().map_err(|_| "Pairing unavailable.")?;
    if Instant::now() >= pair.expires { return Ok(()) }
    let mut latest = gateway.world.latest.lock().map_err(|_| "World state locked.")?;
    let seq = latest.as_ref().map_or(1, |frame| frame.seq.saturating_add(1));
    let mut view = visual_context(view);
    // Only relay dialogue for the authenticated desktop pilot while berthed.
    let berthed = view.get("self_id").filter(|id| !id.is_null()).is_some_and(|id| {
        map.get("docked_pilots").and_then(serde_json::Value::as_array)
            .is_some_and(|pilots| pilots.iter().any(|pilot| pilot == id ||
                pilot.as_str().is_some_and(|s| id.as_u64().is_some_and(|n| s == n.to_string())) ||
                id.as_str().is_some_and(|s| pilot.as_u64().is_some_and(|n| s == n.to_string()))))
    });
    if !berthed { view["station_dialogue"] = serde_json::Value::Null; }
    let body = serde_json::to_vec(&serde_json::json!({"seq":seq,"map":map,"view":view}))
        .map_err(|_| "Cannot encode gateway world.")?;
    if body.len() > MAX_WORLD_BYTES { return Err("Gateway world exceeds maximum LAN payload.".into()) }
    *latest = Some(WorldFrame {seq, body: Arc::new(body)});
    drop(latest);
    gateway.world.updated.notify_waiters();
    Ok(())
}

// Explicit desktop identity, never infer the own ship from a contact.
fn visual_context(view: Option<&serde_json::Value>) -> serde_json::Value {
    let self_id = view.and_then(|v| v.get("self_id")).and_then(|v| {
        if v.is_number() || v.as_str().is_some_and(|s| !s.is_empty() && s.len() <= 96) {
            Some(v.clone())
        } else { None }
    });
    let combat = self_id.is_some() &&
        view.and_then(|v| v.get("mode")).and_then(serde_json::Value::as_str) == Some("combat");
    let navigation = visual_navigation(view.and_then(|v| v.get("navigation")));
    let effects = visual_combat_effects(if combat { view.and_then(|v| v.get("combat_effects")) } else { None });
    let dialogue = visual_station_dialogue(if combat { view.and_then(|v| v.get("station_dialogue")) } else { None });
    serde_json::json!({"self_id":self_id,"mode":if combat {"combat"} else {"standby"},"navigation":navigation,"combat_effects":effects,"station_dialogue":dialogue})
}

// Only visible text and a selection index, not NPC IDs, topic IDs, payments,
// raw server replies, credentials, or any command that the phone can execute.
fn visual_station_dialogue(input: Option<&serde_json::Value>) -> serde_json::Value {
    use serde_json::{json, Value};
    let Some(v) = input else { return Value::Null };
    if v.get("open").and_then(Value::as_bool) != Some(true) { return Value::Null }
    let text = |value: Option<&Value>, limit: usize| -> String {
        value.and_then(Value::as_str).unwrap_or("").chars().take(limit).collect()
    };
    let options: Vec<String> = v.get("options").and_then(Value::as_array)
        .map(|rows| rows.iter().take(64).map(|row| text(Some(row), 240)).collect())
        .unwrap_or_default();
    let selected = v.get("selected").and_then(Value::as_i64)
        .filter(|n| *n >= 0 && (*n as usize) < options.len()).unwrap_or(-1);
    json!({"open":true,"name":text(v.get("name"),96),"role":text(v.get("role"),96),
        "message":text(v.get("message"),4000),"options":options,"selected":selected,
        "busy":v.get("busy").and_then(Value::as_bool)==Some(true)})
}

// Visual-only laser data: bounded arrays, numeric coordinates and durations.
// No raw combat events, damage claims, dialogue, or control commands.
fn visual_combat_effects(input: Option<&serde_json::Value>) -> serde_json::Value {
    use serde_json::{json, Value};
    fn id(v: &Value) -> Option<u64> {
        v.as_u64().filter(|n| *n > 0 && *n <= 9_007_199_254_740_991)
    }
    fn positive(v: &Value, max: f64) -> Option<f64> {
        v.as_f64().filter(|n| n.is_finite() && *n > 0.0 && *n <= max)
    }
    fn point(v: &Value) -> Option<Value> {
        let n = |k: &str| v.get(k)?.as_f64().filter(|n| n.is_finite() && n.abs() <= 1e12);
        Some(json!({"x":n("x")?,"y":n("y")?,"z":n("z")?}))
    }
    fn beam(v: &Value) -> Option<Value> {
        let shooter = v.get("shooter_id")?.as_str()
            .filter(|s| !s.is_empty() && s.len() <= 96)?;
        let duration = positive(v.get("duration_ms")?, 550.0)?;
        let remaining = positive(v.get("remaining_ms")?, duration)?;
        let side = v.get("side").and_then(Value::as_str)
            .filter(|s| matches!(*s, "left" | "right"));
        Some(json!({"id":id(v.get("id")?)?,"shooter_id":shooter,
            "from":point(v.get("from")?)?,"to":point(v.get("to")?)?,
            "side":side,"hit":v.get("hit")?.as_bool()?,
            "hostile":v.get("hostile")?.as_bool()?,
            "duration_ms":duration,"remaining_ms":remaining}))
    }
    fn feedback(v: &Value) -> Option<Value> {
        Some(json!({"id":id(v.get("id")?)?,"hit":v.get("hit")?.as_bool()?,
            "remaining_ms":positive(v.get("remaining_ms")?, 1600.0)?}))
    }
    let Some(v) = input else { return Value::Null };
    let Some(map_id) = v.get("map_id").and_then(Value::as_str)
        .filter(|s| !s.is_empty() && s.len() <= 96) else { return Value::Null };
    let beams: Vec<Value> = v.get("beams").and_then(Value::as_array)
        .map(|rows| rows.iter().take(32).filter_map(beam).collect()).unwrap_or_default();
    json!({"map_id":map_id,"beams":beams,"feedback":v.get("feedback").and_then(feedback)})
}

// Second allowlist at the native boundary. Never relay raw navigation,
// encounter records, route plans, inventory or arbitrary nested data.
fn visual_navigation(input: Option<&serde_json::Value>) -> serde_json::Value {
    use serde_json::{json, Value};
    fn number(v: &Value) -> Option<f64> {
        v.as_f64().filter(|n| n.is_finite() && n.abs() <= 1e15)
    }
    fn point(v: &Value) -> Option<Value> {
        Some(json!({"x":number(v.get("x")?)?,"y":number(v.get("y")?)?,"z":number(v.get("z")?)?}))
    }
    let Some(v) = input else { return json!({"planetary_view":null,"tactical_active":false}) };
    let mut result = json!({"planetary_view":null,"tactical_active":v.get("tactical_active").and_then(Value::as_bool)==Some(true)});
    if let Some(p) = v.get("planetary_view") {
        if let (Some(id), Some(stage), Some(radius), Some(distance), Some(angle)) = (
            p.get("body_id").and_then(Value::as_str), p.get("stage").and_then(Value::as_str),
            p.get("radius_km").and_then(number), p.get("visual_distance_km").and_then(number),
            p.get("angular_diameter_deg").and_then(number)) {
            let valid_id = !id.is_empty() && id.len() <= 40 &&
                id.as_bytes()[0].is_ascii_lowercase() &&
                id.bytes().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == b'_' || c == b'-');
            let ratio = radius / distance;
            if valid_id && matches!(stage, "approach_preview" | "orbital_preview") &&
                p.get("visual_only").and_then(Value::as_bool)==Some(true) &&
                radius > 0.0 && distance > 0.0 && angle > 0.0 && ratio > 0.0 && ratio < 0.92 &&
                (2.0 * ratio.asin().to_degrees() - angle).abs() <= 0.15 {
                let mut planet = json!({"body_id":id,"stage":stage,"radius_km":radius,
                    "visual_distance_km":distance,"angular_diameter_deg":angle,"visual_only":true});
                if let Some(center) = p.get("planet_center").and_then(point) {
                    planet["planet_center"] = center;
                }
                result["planetary_view"] = planet;
            }
        }
    }
    if let Some(p) = v.get("space_environment") {
        if let (Some(id), Some(kind), Some(intensity)) = (p.get("region_id").and_then(Value::as_str),
            p.get("kind").and_then(Value::as_str), p.get("intensity").and_then(number)) {
            if !id.is_empty() && id.len() <= 96 &&
                matches!(kind, "open_space" | "asteroid_belt" | "orbital_debris" | "ion_storm") &&
                (0.0..=1.0).contains(&intensity) && p.get("visual_only").and_then(Value::as_bool)==Some(true) {
                result["space_environment"] = json!({"region_id":id,"kind":kind,"intensity":intensity,"visual_only":true});
            }
        }
    }
    if v.get("status").and_then(Value::as_str)==Some("idle") &&
        v.get("location_id").is_some_and(Value::is_null) &&
        v.get("green_starbase_nearby").and_then(Value::as_bool)==Some(true) {
        if let Some(site) = v.get("starbases").and_then(Value::as_array).and_then(|bases| {
            bases.iter().find_map(|b| {
                if b.get("id").and_then(Value::as_str)==Some("sol:starbase:green") &&
                    b.get("model").and_then(Value::as_str)==Some("green_pyramid_starbase_v1") {
                    b.get("site_3d").and_then(point)
                } else { None }
            })
        }) {
            result["status"] = json!("idle");
            result["location_id"] = Value::Null;
            result["green_starbase_nearby"] = json!(true);
            result["starbases"] = json!([{"id":"sol:starbase:green","model":"green_pyramid_starbase_v1","site_3d":site}]);
        }
    }
    result
}

fn session_authorized(pairing: &Mutex<Pairing>, token: &str) -> bool {
    pairing.lock().map(|state| state.authorized(token)).unwrap_or(false)
}

async fn serve(listener: TcpListener, tls: TlsAcceptor, bundle: Arc<Vec<u8>>, address: SocketAddr, pairing: Arc<Mutex<Pairing>>, world: Arc<WorldStream>) {
    let permits = Arc::new(Semaphore::new(8));
    // Keep accepted tasks owned by this listener so stop/expiry aborts them.
    let mut tasks = tokio::task::JoinSet::new();
    while let Ok((socket, peer)) = listener.accept().await {
        // Drain completed tasks before accepting another request. The semaphore
        // bounds live tasks; dropping the JoinSet aborts them on stop/expiry.
        // No tokio macros feature or new lockfile dependency is required.
        while tasks.try_join_next().is_some() {}
        if !matches!(peer.ip(), IpAddr::V4(ip) if private_lan(ip)) { continue }
        let Ok(permit) = Arc::clone(&permits).try_acquire_owned() else { continue };
        let tls = tls.clone();
        let bundle = Arc::clone(&bundle);
        let pairing = Arc::clone(&pairing);
        let world = Arc::clone(&world);
        tasks.spawn(async move {
            let _permit = permit;
            let _ = timeout(REQUEST_TIMEOUT, serve_one(socket, tls, bundle, address, pairing, world)).await;
        });
    }
}

async fn serve_one(socket: TcpStream, tls: TlsAcceptor, bundle: Arc<Vec<u8>>, address: SocketAddr, pairing: Arc<Mutex<Pairing>>, world: Arc<WorldStream>) -> std::io::Result<()> {
    let mut stream = tls.accept(socket).await?;
    let mut data = Vec::new();
    let mut buffer = [0u8; 1024];
    while !data.windows(4).any(|w| w == b"\r\n\r\n") {
        let n = stream.read(&mut buffer).await?;
        if n == 0 { return Ok(()) }
        data.extend_from_slice(&buffer[..n]);
        if data.len() > MAX_HEADERS {
            return respond(&mut stream, "431 Request Header Fields Too Large", "text/plain", b"Request too large.").await;
        }
    }
    let request = std::str::from_utf8(&data).ok().and_then(|s| parse_request(s, address));
    match request {
        Some((method, path, bearer)) => match (route(method, path), bearer) {
            (Some(Route::Page), None) => respond(&mut stream, "200 OK", "text/html; charset=utf-8", PAGE.as_bytes()).await,
            (Some(Route::Bundle), None) => respond(&mut stream, "200 OK", "text/javascript; charset=utf-8", bundle.as_slice()).await,
            (Some(Route::Pair), Some(token)) => {
                let result = {
                    let mut state = pairing.lock().map_err(|_| std::io::Error::other("Pairing unavailable"))?;
                    state.redeem(token)
                };
                match result {
                    Ok(Some(session)) => {
                        let body = serde_json::json!({"session": session}).to_string();
                        respond(&mut stream, "200 OK", "application/json", body.as_bytes()).await
                    }
                    Ok(None) => respond(&mut stream, "401 Unauthorized", "text/plain", b"Invitation invalid, expired or used.").await,
                    Err(_) => respond(&mut stream, "503 Service Unavailable", "text/plain", b"Pairing unavailable.").await,
                }
            }
            (Some(Route::Session), Some(token)) => {
                let authorized = pairing.lock().map_err(|_| std::io::Error::other("Pairing unavailable"))?.authorized(token);
                if authorized {
                    respond(&mut stream, "200 OK", "application/json", b"{\"paired\":true}").await
                } else {
                    respond(&mut stream, "401 Unauthorized", "text/plain", b"Session invalid or expired.").await
                }
            }
            (Some(Route::World(since)), Some(token)) => {
                // Register before reading the latest frame, avoiding a lost
                // wake between the snapshot check and the long poll.
                let started = Instant::now();
                loop {
                    if !session_authorized(&pairing, token) {
                        return respond(&mut stream, "401 Unauthorized", "text/plain", b"Session invalid or expired.").await;
                    }
                    let notified = world.updated.notified();
                    tokio::pin!(notified);
                    notified.as_mut().enable();
                    let frame = world.latest.lock()
                        .map_err(|_| std::io::Error::other("World unavailable"))?
                        .as_ref().filter(|frame| frame.seq > since).cloned();
                    if let Some(frame) = frame {
                        if !session_authorized(&pairing, token) {
                            return respond(&mut stream, "401 Unauthorized", "text/plain", b"Session invalid or expired.").await;
                        }
                        let outcome = respond(&mut stream, "200 OK", "application/json", frame.body.as_slice()).await;
                        if outcome.is_ok() { world.frames_served.fetch_add(1, Ordering::Relaxed); }
                        return outcome;
                    }
                    let remaining = Duration::from_secs(4).saturating_sub(started.elapsed());
                    if remaining.is_zero() || timeout(remaining, &mut notified).await.is_err() {
                        if !session_authorized(&pairing, token) {
                            return respond(&mut stream, "401 Unauthorized", "text/plain", b"Session invalid or expired.").await;
                        }
                        return respond(&mut stream, "204 No Content", "text/plain", b"").await;
                    }
                }
            }
            (Some(Route::Pair | Route::Session | Route::World(_)), _) => respond(&mut stream, "401 Unauthorized", "text/plain", b"Authorization required.").await,
            _ => respond(&mut stream, "404 Not Found", "text/plain", b"Not found.").await,
        },
        _ => respond(&mut stream, "400 Bad Request", "text/plain", b"Invalid request.").await,
    }
}

async fn respond<S: AsyncWrite + Unpin>(stream: &mut S, status: &str, content_type: &str, body: &[u8]) -> std::io::Result<()> {
    let header = format!(
        "HTTP/1.1 {status}\r\nContent-Type: {content_type}\r\nContent-Length: {}\r\n\
         Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\n\
         Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'\r\n\
         Connection: close\r\n\r\n", body.len());
    stream.write_all(header.as_bytes()).await?;
    stream.write_all(body).await?;
    stream.shutdown().await
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn private_explicit_bind_only() {
        assert_eq!(bind_address("192.168.0.48").unwrap().to_string(), "192.168.0.48:4460");
        for ip in ["0.0.0.0", "127.0.0.1", "8.8.8.8", "192.168.0.48:4443", "192.168.0.255", "https://192.168.0.48"] {
            assert!(bind_address(ip).is_err(), "{ip}");
        }
    }
    #[test]
    fn exact_read_only_assets_no_fallback() {
        assert_eq!(route("GET", "/helmet"), Some(Route::Page));
        assert_eq!(route("GET", "/helmet_gateway.js"), Some(Route::Bundle));
        for path in ["/", "/index.html", "/game.html", "/helmet?pair=x", "/api/native/login", "/relay/state", "/../helmet", "/%2e%2e/helmet_gateway.js"] {
            assert_eq!(route("GET", path), None, "{path}");
        }
        assert_eq!(route("POST", "/helmet"), None);
        assert_eq!(route("POST", "/helmet/pair"), Some(Route::Pair));
        assert_eq!(route("GET", "/helmet/session"), Some(Route::Session));
        assert_eq!(route("GET", "/helmet/pair"), None);
        assert_eq!(route("POST", "/helmet/session"), None);
        assert_eq!(route("GET", "/helmet/world?since=0"), Some(Route::World(0)));
        assert_eq!(route("GET", "/helmet/world?since=42"), Some(Route::World(42)));
        for path in ["/helmet/world", "/helmet/world?since=-1", "/helmet/world?since=1&token=x",
            "/helmet/world?since=9007199254740992", "/helmet/world?since="] {
            assert_eq!(route("GET", path), None);
        }
        assert_eq!(route("POST", "/helmet/world?since=0"), None);
    }
    #[test]
    fn gateway_combat_projection_bounds_and_strips_nonvisual_fields() {
        use serde_json::json;
        let beam = json!({"id":1,"shooter_id":"12","side":"left","hit":true,"hostile":false,
            "from":{"x":1,"y":2,"z":3,"secret":"no"},"to":{"x":4,"y":5,"z":6},
            "duration_ms":550,"remaining_ms":400,"damage":900,"secret":"no"});
        let mut invalid = beam.clone();
        invalid["remaining_ms"] = json!(551);
        let mut bad_point = beam.clone();
        bad_point["to"]["x"] = json!(1e13);
        let input = json!({"self_id":"12","mode":"combat","combat_effects":{
            "map_id":"sol:free_earth","beams":[beam,invalid,bad_point],
            "feedback":{"id":2,"hit":true,"remaining_ms":1500,"secret":"no"},
            "secret":"no"}});
        let result = visual_context(Some(&input));
        let effects = &result["combat_effects"];
        assert_eq!(effects["beams"].as_array().unwrap().len(), 1);
        assert_eq!(effects["beams"][0]["hit"], true);
        assert_eq!(effects["beams"][0]["side"], "left");
        assert_eq!(effects["feedback"]["hit"], true);
        assert!(!effects.to_string().contains("secret"));
        assert!(!effects.to_string().contains("damage"));
        let mut standby = input;
        standby["mode"] = json!("standby");
        assert!(visual_context(Some(&standby))["combat_effects"].is_null());
    }
    #[test]
    fn visual_dialogue_is_bounded_and_read_only() {
        let input = serde_json::json!({"self_id":"12","mode":"combat","station_dialogue":{
            "open":true,"name":"Transit","message":"Welcome","options":["First","Second"],
            "selected":1,"topic_id":"private","currency":42}});
        let v = visual_context(Some(&input));
        assert_eq!(v["station_dialogue"]["selected"], 1);
        assert_eq!(v["station_dialogue"]["options"][1], "Second");
        assert!(v["station_dialogue"].get("topic_id").is_none());
        assert!(v["station_dialogue"].get("currency").is_none());
        let mut standby = input;
        standby["mode"] = serde_json::json!("standby");
        assert!(visual_context(Some(&standby))["station_dialogue"].is_null());
    }
    #[test]
    fn visual_navigation_keeps_real_earth_orbital_preview() {
        let radius = 6371.0_f64;
        let distance = radius / (65.0_f64.to_radians() / 2.0).sin();
        let input = serde_json::json!({"planetary_view":{"body_id":"earth",
            "stage":"orbital_preview","radius_km":radius,"visual_distance_km":distance,
            "angular_diameter_deg":65.0,"visual_only":true,
            "planet_center":{"x":200000,"y":200000,"z":0,"secret":"not visual"}}});
        let result = visual_navigation(Some(&input));
        assert_eq!(result["planetary_view"]["body_id"], "earth");
        assert_eq!(result["planetary_view"]["planet_center"]["x"], 200000.0);
        assert!(result["planetary_view"]["planet_center"].get("secret").is_none());
    }
    #[test]
    fn visual_navigation_retains_starbase_and_strips_private_fields() {
        let input = serde_json::json!({"status":"idle","location_id":null,"green_starbase_nearby":true,
            "starbases":[{"id":"sol:starbase:green","model":"green_pyramid_starbase_v1",
                "site_3d":{"x":12,"y":15,"z":0,"secret":"ignored"},"secret":"ignored"}],
            "contacts":[{"cargo":"private"}]});
        let result = visual_navigation(Some(&input));
        assert_eq!(result["starbases"][0]["site_3d"], serde_json::json!({"x":12.0,"y":15.0,"z":0.0}));
        assert!(result.get("contacts").is_none());
        assert!(result["starbases"][0].get("secret").is_none());
        let mut departed = input;
        departed["green_starbase_nearby"] = serde_json::json!(false);
        assert!(visual_navigation(Some(&departed)).get("starbases").is_none());
        assert!(visual_navigation(None).get("starbases").is_none());
    }
    #[test]
    fn invitation_is_single_use_and_session_is_separate_and_expires() {
        let invitation = random_token().unwrap();
        let mut state = Pairing { invitation: Some(invitation.clone()), session: None,
            expires: Instant::now() + LIFETIME };
        assert!(!state.authorized(&invitation));
        assert!(state.redeem("wrong").unwrap().is_none());
        let session = state.redeem(&invitation).unwrap().unwrap();
        assert_ne!(session, invitation);
        assert_eq!(session.len(), 48);
        assert!(state.redeem(&invitation).unwrap().is_none());
        assert!(state.authorized(&session));
        assert!(!state.authorized(&invitation));
        state.expires = Instant::now();
        assert!(!state.authorized(&session));
        let mut expired = Pairing { invitation: Some(invitation.clone()), session: None,
            expires: Instant::now() };
        assert!(expired.redeem(&invitation).unwrap().is_none());
    }
}
