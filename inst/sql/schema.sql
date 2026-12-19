-- jellyqda :: inst/sql/schema.sql -- CREATE statements of the project database
-- Read by create_schema() (R/schema.R), block by block, in this order:
--   core     tables of the first version (sources, codes, codings, memos)
--   (then R/schema.R adds newer columns to older project files)
--   later    tables added in later versions
--   indexes  indexes (after the new columns exist)
-- Every statement ends with ";" at the end of a line. "IF NOT EXISTS":
-- safe to run on every open. SQLite stores the text of each CREATE TABLE
-- as written here (from CREATE on), so the indentation is kept as it was.

-- block: core
    CREATE TABLE IF NOT EXISTS sources (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      format TEXT NOT NULL,
      frozen_text TEXT NOT NULL,
      meta_json TEXT NOT NULL DEFAULT '{}'
    );
    CREATE TABLE IF NOT EXISTS codes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      label TEXT NOT NULL,
      parent_id INTEGER REFERENCES codes(id) ON DELETE CASCADE,
      color TEXT NOT NULL DEFAULT '#E69F00',
      description TEXT NOT NULL DEFAULT ''
    );
    CREATE UNIQUE INDEX IF NOT EXISTS idx_codes_label_parent
    ON codes(label, IFNULL(parent_id, 0));
    CREATE TABLE IF NOT EXISTS codings (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      source_id INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
      code_id INTEGER NOT NULL REFERENCES codes(id) ON DELETE CASCADE,
      start INTEGER NOT NULL,
      end INTEGER NOT NULL,
      memo TEXT NOT NULL DEFAULT '',
      CHECK (start >= 1 AND end >= start)
    );
    CREATE TABLE IF NOT EXISTS memos (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      text_ TEXT NOT NULL,
      created_at TEXT NOT NULL
    );

-- block: later
    CREATE TABLE IF NOT EXISTS events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      action TEXT NOT NULL,
      details TEXT NOT NULL DEFAULT '{}',
      created_at TEXT NOT NULL
    );
    -- V2: one summary text per (code, source) cell of the summary grid
    CREATE TABLE IF NOT EXISTS summaries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      code_id INTEGER NOT NULL REFERENCES codes(id) ON DELETE CASCADE,
      source_id INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
      text_ TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL,
      UNIQUE (code_id, source_id)
    );
    -- V3: stored segments per source (speaker turns, own segments). A source
    -- without rows here uses the automatic blank-line segmentation (segments.R).
    CREATE TABLE IF NOT EXISTS segments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      source_id INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
      start INTEGER NOT NULL,
      end INTEGER NOT NULL,
      CHECK (start >= 1 AND end >= start)
    );
    -- V6 (0.10.0): cases independent of documents (cases.R). A case is a
    -- person, group, organisation ... with its own variables (meta_json). It
    -- consists of whole documents (start/end NULL) and/or passages of documents
    -- (start/end, e.g. the speaker turns of one person in a group interview).
    CREATE TABLE IF NOT EXISTS cases (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      description TEXT DEFAULT '',
      meta_json TEXT DEFAULT '{}'
    );
    CREATE TABLE IF NOT EXISTS case_members (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      case_id INTEGER NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
      source_id INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
      start INTEGER,
      end INTEGER,
      CHECK ((start IS NULL AND end IS NULL) OR (start >= 1 AND end >= start))
    );

-- block: indexes
    CREATE INDEX IF NOT EXISTS idx_case_members_case ON case_members(case_id);
    CREATE INDEX IF NOT EXISTS idx_segments_source ON segments(source_id);
    CREATE INDEX IF NOT EXISTS idx_memos_source ON memos(source_id);
    CREATE INDEX IF NOT EXISTS idx_memos_code ON memos(code_id);
    CREATE INDEX IF NOT EXISTS idx_codings_source ON codings(source_id);
    CREATE INDEX IF NOT EXISTS idx_codings_code ON codings(code_id);
    CREATE INDEX IF NOT EXISTS idx_events_action ON events(action);
