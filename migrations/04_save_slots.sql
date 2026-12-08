CREATE TABLE IF NOT EXISTS extra_player_saves (
    user_id INTEGER NOT NULL REFERENCES users(id),
    slot INTEGER NOT NULL CHECK (slot BETWEEN 2 AND 3),
    pos_x REAL NOT NULL DEFAULT 32.0,
    pos_y REAL NOT NULL DEFAULT 112.0,
    spotted_count INTEGER NOT NULL DEFAULT 0,
    map_id TEXT NOT NULL DEFAULT 'vector_valley',
    stage_state TEXT NOT NULL DEFAULT '',
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, slot)
);
