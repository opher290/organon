std = "lua51"
quiet = 1
codes = true

-- The same correctness checks as FlareUI's lint (no WoW API global list needed)
only = {
    "121", "122",         -- Writes to read-only Lua globals or fields.
    "221", "321", "341",  -- Reads or mutations of uninitialized locals.
    "314",                -- Duplicate table keys.
    "511", "512",         -- Unreachable code and loops that can run only once.
    "531", "532",         -- Mismatched assignment lengths.
    "571", "582",         -- Missing negative loop steps and ambiguous negation.
}
