-- Birds API - D1 schema (dynamic small data only; the 11,011-species
-- catalogue stays in the datapack birds.sqlite shipped to the App).
-- Apply:  npm run db:schema:local   /   npm run db:schema:remote

-- Daily bird schedule. One row per date (YYYY-MM-DD, Asia/Shanghai).
-- Dates without a row fall back to a deterministic rotation in the Worker.
CREATE TABLE IF NOT EXISTS daily_bird (
  date       TEXT PRIMARY KEY,
  species_id TEXT NOT NULL,          -- matches species.id in birds.sqlite, e.g. 'Parus_major'
  note       TEXT                    -- editorial note, e.g. tie-in with a Xiaohongshu post
);

-- User feedback / corrections (e.g. a sticker drawn wrong).
CREATE TABLE IF NOT EXISTS feedback (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  created_at  TEXT NOT NULL DEFAULT (datetime('now')),
  type        TEXT NOT NULL,         -- correction | suggestion | bug | other
  species_id  TEXT,
  message     TEXT NOT NULL,
  contact     TEXT,
  app_version TEXT,
  platform    TEXT                   -- e.g. 'iOS 26.1'
);

-- Free-form remote config (feature flags, announcements).
CREATE TABLE IF NOT EXISTS app_config (
  key   TEXT PRIMARY KEY,
  value TEXT
);
