use argon2::{
    password_hash::{
        Error as PasswordError, PasswordHash, PasswordHasher, PasswordVerifier, SaltString,
    },
    Argon2,
};
use axum::{
    extract::State,
    http::{header, HeaderMap, HeaderValue, StatusCode},
    routing::post,
    Json, Router,
};
use rand_core::{OsRng, RngCore};
use rusqlite::{params, Connection, OptionalExtension, TransactionBehavior};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    sync::{Arc, Mutex, MutexGuard},
    time::{Duration, Instant},
};
use tokio::sync::Semaphore;
use tower_http::services::ServeDir;

const SESSION_COOKIE: &str = "vector_valley_session";
const SESSION_TTL: Duration = Duration::from_secs(8 * 60 * 60);

type ApiError = (StatusCode, Json<ErrRes>);

struct AppState {
    db: Mutex<Connection>,
    sessions: Mutex<HashMap<String, Session>>,
    auth_slots: Semaphore,
}

struct Session {
    user_id: i64,
    slot: u8,
    expires_at: Instant,
}

#[derive(Deserialize)]
struct AuthReq {
    username: String,
    password: String,
    #[serde(default = "first_slot")]
    slot: u8,
}

fn first_slot() -> u8 {
    1
}

#[derive(Serialize)]
struct AuthRes {
    user_id: i64,
    slot: u8,
    // Slot berisi progres sungguhan (bukan sekadar baris bawaan yang dibuat
    // saat login). Klien memakainya untuk memperingatkan sebelum Game Baru
    // menimpa progres.
    slot_has_save: bool,
    pos_x: f32,
    pos_y: f32,
    spotted_count: i64,
    map_id: String,
    stage_state: String,
}

// Nilai bawaan baris simpanan baru; harus sama dengan migrations/01_init.sql
// dan 04_save_slots.sql.
const SAVE_DEFAULT_X: f32 = 32.0;
const SAVE_DEFAULT_Y: f32 = 112.0;
const SAVE_DEFAULT_MAP: &str = "vector_valley";

fn slot_has_save(pos_x: f32, pos_y: f32, spotted_count: i64, map_id: &str, stage_state: &str) -> bool {
    !stage_state.is_empty()
        || spotted_count != 0
        || map_id != SAVE_DEFAULT_MAP
        || pos_x != SAVE_DEFAULT_X
        || pos_y != SAVE_DEFAULT_Y
}

#[derive(Serialize)]
struct ErrRes {
    error: String,
}

#[derive(Deserialize)]
struct SaveReq {
    #[serde(default = "first_slot")]
    slot: u8,
    pos_x: f32,
    pos_y: f32,
    spotted_count: i64,
    map_id: String,
    #[serde(default)]
    stage_state: String,
}

fn api_error(status: StatusCode, message: &str) -> ApiError {
    (
        status,
        Json(ErrRes {
            error: message.to_string(),
        }),
    )
}

fn internal_error(error: impl std::fmt::Display) -> ApiError {
    eprintln!("{error}");
    api_error(
        StatusCode::INTERNAL_SERVER_ERROR,
        "Terjadi kesalahan server.",
    )
}

fn lock<T>(mutex: &Mutex<T>) -> Result<MutexGuard<'_, T>, ApiError> {
    mutex.lock().map_err(internal_error)
}

fn hash_password(password: &str) -> Result<String, PasswordError> {
    let salt = SaltString::generate(&mut OsRng);
    Ok(Argon2::default()
        .hash_password(password.as_bytes(), &salt)?
        .to_string())
}

fn migrate_passwords(conn: &mut Connection) -> Result<(), Box<dyn std::error::Error>> {
    conn.pragma_update(None, "secure_delete", true)?;
    let tx = conn.transaction_with_behavior(TransactionBehavior::Immediate)?;
    let legacy = tx.query_row(
        "SELECT EXISTS(SELECT 1 FROM pragma_table_info('users') WHERE name = 'password')",
        [],
        |row| row.get::<_, bool>(0),
    )?;
    if legacy {
        tx.execute_batch("ALTER TABLE users RENAME COLUMN password TO password_hash;")?;
        let accounts = {
            let mut stmt = tx.prepare("SELECT id, password_hash FROM users")?;
            let rows = stmt.query_map([], |row| {
                Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?))
            })?;
            rows.collect::<Result<Vec<_>, _>>()?
        };
        for (id, password) in accounts {
            let hash = hash_password(&password).map_err(|error| error.to_string())?;
            tx.execute(
                "UPDATE users SET password_hash = ?1 WHERE id = ?2",
                params![hash, id],
            )?;
        }
    }
    tx.commit()?;
    Ok(())
}

fn migrate_stats(conn: &mut Connection) -> Result<(), Box<dyn std::error::Error>> {
    let has_column: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM pragma_table_info('player_saves') WHERE name = 'spotted_count')",
        [],
        |row| row.get(0),
    )?;
    if !has_column {
        let tx = conn.transaction_with_behavior(TransactionBehavior::Immediate)?;
        tx.execute_batch(include_str!("../../migrations/02_add_stats.sql"))?;
        tx.commit()?;
    }
    Ok(())
}

fn migrate_stage_state(conn: &mut Connection) -> Result<(), Box<dyn std::error::Error>> {
    let has_column: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM pragma_table_info('player_saves') WHERE name = 'stage_state')",
        [],
        |row| row.get(0),
    )?;
    if !has_column {
        let tx = conn.transaction_with_behavior(TransactionBehavior::Immediate)?;
        tx.execute_batch(include_str!("../../migrations/03_add_stage_state.sql"))?;
        tx.commit()?;
    }
    Ok(())
}

fn resolve_paths() -> (PathBuf, PathBuf) {
    if Path::new("../public").is_dir() {
        (PathBuf::from("game.db"), PathBuf::from("../public"))
    } else {
        let manifest_dir = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        (manifest_dir.join("game.db"), manifest_dir.join("../public"))
    }
}

#[tokio::main]
async fn main() {
    let (db_path, public_dir) = resolve_paths();
    let mut conn = Connection::open(&db_path).expect("Gagal membuka game.db");
    let init_sql = include_str!("../../migrations/01_init.sql");
    conn.execute_batch(init_sql).expect("Gagal menjalankan migrasi SQLite");
    migrate_stats(&mut conn).expect("Gagal menjalankan migrasi statistik");
    migrate_stage_state(&mut conn).expect("Gagal menjalankan migrasi progres panggung");
    conn.execute_batch(include_str!("../../migrations/04_save_slots.sql"))
        .expect("Gagal menyiapkan slot simpan");
    migrate_passwords(&mut conn).expect("Gagal menjalankan migrasi kata sandi");

    let state = Arc::new(AppState {
        db: Mutex::new(conn),
        sessions: Mutex::new(HashMap::new()),
        auth_slots: Semaphore::new(2),
    });
    let app = Router::new()
        .route("/api/login", post(login_or_register))
        .route("/api/save", post(save_progress))
        .nest_service("/", ServeDir::new(&public_dir))
        // Aset game berubah saat pengembangan; tanpa header ini peramban
        // memakai cache heuristik dan bisa memuat modul lama.
        .layer(axum::middleware::map_response(|mut response: axum::response::Response| async move {
            response
                .headers_mut()
                .insert(header::CACHE_CONTROL, HeaderValue::from_static("no-cache"));
            response
        }))
        .with_state(state);

    let listen_addr = std::env::var("VECTOR_VALLEY_LISTEN")
        .unwrap_or_else(|_| "0.0.0.0:3000".into());
    let listener = tokio::net::TcpListener::bind(&listen_addr).await.unwrap();
    println!("Database SQLite: {}", db_path.display());
    println!("Folder statis: {}", public_dir.display());
    println!("Server berjalan di http://{}", listener.local_addr().unwrap());
    axum::serve(listener, app).await.unwrap();
}

fn session_token(headers: &HeaderMap) -> Option<&str> {
    headers
        .get_all(header::COOKIE)
        .iter()
        .filter_map(|value| value.to_str().ok())
        .flat_map(|cookies| cookies.split(';'))
        .filter_map(|cookie| cookie.trim().split_once('='))
        .find_map(|(name, value)| (name == SESSION_COOKIE).then_some(value))
}

fn find_user(conn: &Connection, username: &str) -> rusqlite::Result<Option<(i64, String)>> {
    conn.query_row(
        "SELECT id, password_hash FROM users WHERE username = ?1",
        [username],
        |row| Ok((row.get(0)?, row.get(1)?)),
    )
    .optional()
}

fn authenticate(db: &Mutex<Connection>, req: AuthReq) -> Result<AuthRes, ApiError> {
    let username = req.username.trim();
    let existing = {
        let conn = lock(db)?;
        find_user(&conn, username).map_err(internal_error)?
    };
    let (user_id, stored_hash) = match existing {
        Some(user) => user,
        None => {
            let hash = hash_password(&req.password).map_err(internal_error)?;
            let conn = lock(db)?;
            conn.execute(
                "INSERT INTO users (username, password_hash) VALUES (?1, ?2) ON CONFLICT(username) DO NOTHING",
                params![username, hash],
            ).map_err(internal_error)?;
            find_user(&conn, username)
                .map_err(internal_error)?
                .ok_or_else(|| internal_error("Akun tidak ditemukan setelah registrasi"))?
        }
    };
    let parsed_hash = PasswordHash::new(&stored_hash).map_err(internal_error)?;
    match Argon2::default().verify_password(req.password.as_bytes(), &parsed_hash) {
        Ok(()) => (),
        Err(PasswordError::Password) => {
            return Err(api_error(
                StatusCode::UNAUTHORIZED,
                "Kata sandi untuk akun ini salah.",
            ))
        }
        Err(error) => return Err(internal_error(error)),
    }

    let conn = lock(db)?;
    let read_save = |row: &rusqlite::Row<'_>| -> rusqlite::Result<(f32, f32, i64, String, String)> {
        Ok((row.get(0)?, row.get(1)?, row.get(2)?, row.get(3)?, row.get(4)?))
    };
    let (pos_x, pos_y, spotted_count, map_id, stage_state) = if req.slot == 1 {
        conn.execute("INSERT OR IGNORE INTO player_saves (user_id) VALUES (?1)", [user_id])
            .map_err(internal_error)?;
        conn.query_row(
            "SELECT pos_x, pos_y, spotted_count, map_id, stage_state FROM player_saves WHERE user_id = ?1",
            [user_id], read_save,
        ).map_err(internal_error)?
    } else {
        conn.execute(
            "INSERT OR IGNORE INTO extra_player_saves (user_id, slot) VALUES (?1, ?2)",
            params![user_id, req.slot],
        ).map_err(internal_error)?;
        conn.query_row(
            "SELECT pos_x, pos_y, spotted_count, map_id, stage_state FROM extra_player_saves WHERE user_id = ?1 AND slot = ?2",
            params![user_id, req.slot], read_save,
        ).map_err(internal_error)?
    };
    let slot_has_save = slot_has_save(pos_x, pos_y, spotted_count, &map_id, &stage_state);
    Ok(AuthRes {
        user_id,
        slot: req.slot,
        slot_has_save,
        pos_x,
        pos_y,
        spotted_count,
        map_id,
        stage_state,
    })
}

async fn login_or_register(
    State(state): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(req): Json<AuthReq>,
) -> Result<(HeaderMap, Json<AuthRes>), ApiError> {
    if req.username.trim().is_empty() || req.password.is_empty() {
        return Err(api_error(
            StatusCode::BAD_REQUEST,
            "Nama pengguna dan kata sandi wajib diisi.",
        ));
    }
    if !(1..=3).contains(&req.slot) {
        return Err(api_error(StatusCode::BAD_REQUEST, "Slot simpan tidak valid."));
    }
    let auth_state = Arc::clone(&state);
    let response = tokio::task::spawn_blocking(move || {
        let _permit = auth_state.auth_slots.try_acquire().map_err(|_| {
            api_error(
                StatusCode::SERVICE_UNAVAILABLE,
                "Server sedang sibuk. Coba login lagi.",
            )
        })?;
        authenticate(&auth_state.db, req)
    })
    .await
    .map_err(internal_error)??;

    let mut random = [0; 32];
    OsRng.try_fill_bytes(&mut random).map_err(internal_error)?;
    let token = SaltString::encode_b64(&random)
        .map_err(internal_error)?
        .to_string();
    let mut response_headers = HeaderMap::new();
    let cookie = format!(
        "{SESSION_COOKIE}={token}; Path=/; HttpOnly; SameSite=Strict; Max-Age={}",
        SESSION_TTL.as_secs(),
    );
    response_headers.insert(
        header::SET_COOKIE,
        HeaderValue::from_str(&cookie).map_err(internal_error)?,
    );
    response_headers.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));

    let mut sessions = lock(&state.sessions)?;
    let now = Instant::now();
    sessions.retain(|_, session| session.expires_at > now);
    if let Some(previous) = session_token(&headers) {
        sessions.remove(previous);
    }
    sessions.insert(
        token,
        Session {
            user_id: response.user_id,
            slot: response.slot,
            expires_at: now + SESSION_TTL,
        },
    );
    Ok((response_headers, Json(response)))
}

async fn save_progress(
    State(state): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(req): Json<SaveReq>,
) -> Result<&'static str, ApiError> {
    let user_id = {
        let sessions = lock(&state.sessions)?;
        session_token(&headers)
            .and_then(|token| sessions.get(token))
            .filter(|session| session.expires_at > Instant::now() && session.slot == req.slot)
            .map(|session| session.user_id)
            .ok_or_else(|| {
                api_error(
                    StatusCode::UNAUTHORIZED,
                    "Sesi berakhir. Silakan login kembali.",
                )
            })?
    };
    let conn = lock(&state.db)?;
    let affected = if req.slot == 1 {
        conn.execute(
            "UPDATE player_saves SET pos_x = ?1, pos_y = ?2, spotted_count = ?3, map_id = ?4, stage_state = ?5, updated_at = CURRENT_TIMESTAMP WHERE user_id = ?6",
            params![req.pos_x, req.pos_y, req.spotted_count, req.map_id, req.stage_state, user_id],
        )
    } else {
        conn.execute(
            "UPDATE extra_player_saves SET pos_x = ?1, pos_y = ?2, spotted_count = ?3, map_id = ?4, stage_state = ?5, updated_at = CURRENT_TIMESTAMP WHERE user_id = ?6 AND slot = ?7",
            params![req.pos_x, req.pos_y, req.spotted_count, req.map_id, req.stage_state, user_id, req.slot],
        )
    }.map_err(internal_error)?;
    if affected == 0 {
        return Err(api_error(
            StatusCode::NOT_FOUND,
            "Progres tersimpan untuk akun ini tidak ditemukan.",
        ));
    }
    Ok("OK")
}

#[cfg(test)]
mod tests {
    use super::slot_has_save;

    #[test]
    fn a_fresh_slot_row_is_not_progress() {
        // Baris dibuat oleh login pertama, bukan oleh pemain.
        assert!(!slot_has_save(32.0, 112.0, 0, "vector_valley", ""));
    }

    #[test]
    fn any_saved_state_counts_as_progress() {
        assert!(slot_has_save(32.0, 112.0, 0, "vector_valley", "v1|f=0|coins=10"));
        assert!(slot_has_save(33.0, 112.0, 0, "vector_valley", ""));
        assert!(slot_has_save(32.0, 113.0, 0, "vector_valley", ""));
        assert!(slot_has_save(32.0, 112.0, 1, "vector_valley", ""));
        assert!(slot_has_save(32.0, 112.0, 0, "1", ""));
    }
}
