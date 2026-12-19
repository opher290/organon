local _, ns = ...

--------------------------------------------------
-- LOCALIZATION
-- ns.L["English text"]: English for now. Upstream, these phrases move into FlareUI's
-- Locales/enUS.lua and Settings/Copy.lua, where its translators pick them up.
--------------------------------------------------
ns.L = setmetatable({}, { __index = function(_, key) return key end })
