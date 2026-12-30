-- Old and unlisted rooms have no entry. A room is listed only at creation.
CREATE TABLE IF NOT EXISTS public_room (
 room TEXT PRIMARY KEY NOT NULL REFERENCES camp(code) ON DELETE CASCADE
);
