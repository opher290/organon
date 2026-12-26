-- Organon: SavedVariables (OrganonDB). Only Organon's own settings live here.
-- Per-character data, when a feature needs it, is keyed by player GUID (Forever returns no realm name).
local _, ns = ...

local DB_VERSION = 1

local Database = {}
ns.Database = Database

local DEFAULTS = {
    dbVersion = DB_VERSION,
    appearance = {
        flareUILook = true,   -- Organon's window takes FlareUI's look when FlareUI is loaded
    },
    lfg = {               -- Looking for Group: every feature is off until the player turns it on
        gearMenu = false,
        inlineFilter = false,   -- the Filter button under the dropdowns
        playstyleMemory = false,   -- "Remember my choice" in the Create Listing Playstyle dropdown
        rememberPlaystyle = false, -- ...and whether it is ticked
        savedPlaystyle = nil,
        menuTag = nil,    -- learned from Blizzard's gear menu the first time it opens
    },
    convenience = {       -- Quality of Life > Convenience
        editModeNudge = false,  -- the positioning controls (X, Y, Undo, arrow keys) on Blizzard's and FlareUI's Edit Mode frames; Organon's own frames always have them
        nudgeDistance = false,  -- distance badges inside the four edges of the selected frame
        nudgeCenter = false,    -- Center H and Center V buttons
        nudgeMirror = false,    -- the Mirror button
    },
    tooltips = {          -- Tooltips > Content: off until the player turns it on
        waylaidCratesAll = false, -- always list every option, not only on Shift
        craftsmansWrits = false, -- hover a Craftsman's Writ: the Auction price of the item it asks for
        writItems = {},         -- item name -> item ID, learnt the first time the game resolves it
        waylaidCrates = false,  -- hover a Waylaid Crate: the cheapest item to fill it, from Auctionator
    },
    junk = {              -- the Junk window: off until the player turns it on
        enabled = false,
        itemCount = 4,        -- stacks listed, 1..6 (Edit Mode: Stacks Shown)
        scale = 100,          -- Edit Mode > Size: the window's scale, percent
        iconSize = 80,        -- Edit Mode > Size: Icon Size, percent of an action bar button (42)
        spacing = 4,          -- Edit Mode > Size: Icon Padding, the gap between slots
        growth = "right",     -- Edit Mode > Size: "right", "left", "down" or "up"
        showPrices = true,    -- Edit Mode > Text: the price by each slot
        visibility = "low",   -- Edit Mode > Fading: "always", "low" (Bags Nearly Full), "ooc" (Out of Combat) or "mouseover"
        fadedOpacity = 0,     -- Edit Mode > Fading: percent opacity while it is not wanted
        showSpeed = 0.2,      -- seconds to fade in
        hideSpeed = 0.4,      -- seconds to fade out
        fadeDelay = 0,        -- seconds to wait before fading out
        lowSpaceOnly = false, -- (older versions) the old "only when bags are nearly full" switch; see Window.Visibility
        threshold = 4,        -- free slots at or below which Bags Nearly Full shows the window
        includeWhite = false, -- list every white item, not only the ones the player marked
        useAuctionPrice = false, -- value stacks at Auctionator's price when it beats the vendor's (needs Auctionator)
        oneClickQuality = 0,  -- items up to this quality (0 grey, 1 white) delete on one Ctrl + Left Click
        showFreeSlots = true,  -- Edit Mode > Text: a "Bag slots free/total" line above the window
        markClick = false,    -- a modifier click marks an item
        markKey = "ctrl-alt", -- which one: "ctrl-alt", "ctrl-shift", "alt-shift" or "ctrl-alt-shift"
        markButton = false,   -- FlareUI's bags only: a coin button under the bag buttons; drop an item on it to mark it
        autoVendor = false,   -- sell the Marked for Vendor items whenever a vendor window opens
        markList = "junk",    -- the list the key click and the coin button add to: "junk", "keep" or "auto"
        marks = {},           -- [itemID] = "junk" | "keep", for every character
        hidden = {},          -- [itemID] = true: never listed again
        incinerator = {       -- the Junk Incinerator: off until the player turns it on
            enabled = false,
            makeRoom = false,   -- with the bags full, a loot click destroys a listed or junk stack first
            placement = "menu", -- "menu" (bag portrait menu) or "sort" (a button beside the sort button)
            list = {},          -- [itemID] = true: destroyed the moment it reaches the bags, for every character
            menuTag = nil,      -- Blizzard's tag for the bag portrait menu, learned the first time it opens
        },
        layouts = {},         -- Edit Mode layout name -> { point, x, y }: where the window sits in each layout
    },
    collapsed = {},     -- "Page/Section" -> true: sections the player folded shut in the settings window
    window = nil,       -- { point, relPoint, x, y } of the settings window; nil means centred
}

-- Fills only what is missing, so a player's saved values are never overwritten.
local function copyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            copyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function Database:Initialize()
    OrganonDB = OrganonDB or {}
    copyDefaults(OrganonDB, DEFAULTS)
    ns.db = OrganonDB
end
