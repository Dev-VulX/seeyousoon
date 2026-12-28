-- See You Soon: shared bits, saved settings and the built-in debug log.
-- The log is saved in WTF\Account\<account>\SavedVariables\SeeYouSoon.lua at every logout or /reload,
-- and the Debug log button in the settings window shows it ready to copy.

local ADDON, S = ...
_G.SeeYouSoon = S

S.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?"
S.LOG_MAX = 500

local DEFAULTS = {
  columns = 6,        -- buttons per row in the drawer
  hover = true,       -- open the drawer on mouse-over (off: open on click)
  angle = 225,        -- where the See You Soon button sits on the minimap's edge (degrees)
  hideClock = false,  -- hide the game's own clock on the minimap
  hideList = false,   -- hide the game's own add-on list button by the minimap
  keepOut = {},       -- button name -> true: leave this one on the minimap
}

local f = CreateFrame("Frame")
S.handlers = {}

function S:On(event, fn)
  if not self.handlers[event] then
    self.handlers[event] = {}
    pcall(f.RegisterEvent, f, event)  -- an event this client doesn't have is just skipped
  end
  table.insert(self.handlers[event], fn)
end

f:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(S.handlers[event] or {}) do
    local ok, err = pcall(fn, event, ...)
    if not ok then S:Log("ERROR in " .. event .. ": " .. tostring(err)) end
  end
end)

local pending = {}
function S:Log(msg)
  if type(msg) == "string" and msg:find("^ERROR") then local R = _G.DevVulxErrors; if R and R.Caught then pcall(R.Caught, "SeeYouSoon", msg) end end
  local line = date("%m-%d %H:%M:%S") .. "  " .. tostring(msg)
  do local R = _G.DevVulxErrors; if R and R.Note then pcall(R.Note, "SeeYouSoon", line) end end
  if SeeYouSoonDB and SeeYouSoonDB.log then
    local log = SeeYouSoonDB.log
    log[#log + 1] = line
    while #log > self.LOG_MAX do table.remove(log, 1) end
  else
    pending[#pending + 1] = line   -- before saved settings load
  end
  if self.OnLogChanged then pcall(self.OnLogChanged) end
end

function S:Say(msg)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff8fd3ffSee You Soon:|r " .. msg) end
end

-- Runs fn safely; anything that breaks goes into the debug log instead of a red error box.
function S:Safe(label, fn, ...)
  local res = { pcall(fn, ...) }
  if not res[1] then
    self:Log("ERROR in " .. label .. ": " .. tostring(res[2]))
    return nil
  end
  return unpack(res, 2)
end

function S:After(sec, label, fn)
  C_Timer.After(sec, function() S:Safe(label, fn) end)
end

S.OnLoaded = {}
function S:AfterLoad(fn) table.insert(self.OnLoaded, fn) end

S:On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  SeeYouSoonDB = SeeYouSoonDB or {}
  local db = SeeYouSoonDB
  for k, v in pairs(DEFAULTS) do
    if db[k] == nil then db[k] = (type(v) == "table") and {} or v end
  end
  db.log = db.log or {}
  for _, line in ipairs(pending) do db.log[#db.log + 1] = line end
  wipe(pending)
  local build = GetBuildInfo and table.concat({ GetBuildInfo() }, " ") or "?"
  S:Log(("--- See You Soon %s loaded (game %s)"):format(S.VERSION, build))
  for _, fn in ipairs(S.OnLoaded) do S:Safe("load", fn) end
end)

-- The game's own clock and add-on list button on the minimap. The game makes them around login, so this is asked again as
-- things load. Never touched unless somebody wants them gone.
S.GAME = {
  { key = "hideClock", frame = "TimeManagerClockButton", what = "Minimap clock" },
  { key = "hideList", frame = "AddonCompartmentFrame", what = "Add-on list button" },
}
function S:ApplyGame()
  local db = SeeYouSoonDB
  if not db then return end
  for _, g in ipairs(S.GAME) do
    local c = _G[g.frame]
    if c and (g.hooked or db[g.key]) then
      if not g.hooked then
        g.hooked = true
        c:HookScript("OnShow", function(self) if SeeYouSoonDB[g.key] then self:Hide() end end)
        S:Log(g.what .. ": found it")
      end
      c:SetShown(not db[g.key])
    end
  end
  if S.SyncExtras then S:SyncExtras() end
end
S:AfterLoad(function() S:ApplyGame() end)
S:On("ADDON_LOADED", function(_, name) if name == "Blizzard_TimeManager" then S:ApplyGame() end end)
S:On("PLAYER_LOGIN", function() S:ApplyGame() end)
S:On("PLAYER_ENTERING_WORLD", function() S:ApplyGame() end)

-- Everything worth knowing when something's wrong, as one block of text to copy.
function S:Report()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local db = SeeYouSoonDB or {}
  add("See You Soon " .. S.VERSION .. "  |  game " .. (GetBuildInfo and table.concat({ GetBuildInfo() }, " ") or "?"))
  add(("Settings: %d per row, open on %s, button at %d degrees"):format(db.columns or 0, db.hover and "hover" or "click", math.floor(db.angle or 0)))
  for _, g in ipairs(S.GAME) do
    local c = _G[g.frame]
    add(("%s: %s, %s"):format(g.what, db[g.key] and "set to hidden" or "left alone", not c and "not found" or c:IsShown() and "showing" or "not showing"))
  end
  local mw = Minimap and Minimap:GetWidth() or 0
  add(("Minimap: %dx%d, %d children"):format(mw, Minimap and Minimap:GetHeight() or 0, Minimap and Minimap:GetNumChildren() or 0))
  if S.drawer then
    add(("Drawer: %s %d, %s"):format(S.drawer:GetFrameStrata(), S.drawer:GetFrameLevel(), S.drawer.__dvBox and "blue panel on" or "no blue panel"))
  end
  add("")
  add("Buttons found:")
  local names = {}
  for name in pairs(S.buttons or {}) do names[#names + 1] = name end
  table.sort(names)
  if #names == 0 then add("  (none)") end
  for _, name in ipairs(names) do
    local e = S.buttons[name]
    local state = e.captured and "in the drawer" or (db.keepOut[name] and "left on the minimap" or "not captured")
    add(("  %s  (%s)  %s%s  [%s %d, alpha %.2f]"):format(e.label, name, state, e.frame:IsShown() and "" or ", hidden by its add-on",
      e.frame:GetFrameStrata(), e.frame:GetFrameLevel(), e.frame:GetEffectiveAlpha()))
  end
  add("")
  add("Looked at but skipped:")
  local skipped = {}
  for name, why in pairs(S.rejected or {}) do skipped[#skipped + 1] = name .. ": " .. why end
  table.sort(skipped)
  if #skipped == 0 then add("  (none)") end
  for i = 1, math.min(#skipped, 60) do add("  " .. skipped[i]) end
  if #skipped > 60 then add(("  ...and %d more"):format(#skipped - 60)) end
  add("")
  add("Log:")
  for _, line in ipairs(db.log or {}) do add("  " .. line) end
  return table.concat(out, "\n")
end
