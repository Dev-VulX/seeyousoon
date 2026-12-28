-- See You Soon: finding add-on minimap buttons and tucking them into the drawer.
--
-- A frame counts as an add-on's minimap button when it sits on the minimap, has a name, isn't
-- Blizzard's, is button-sized, and either comes from LibDBIcon (most add-ons) or wears the usual
-- round minimap-button border. Map pins (HandyNotes, gathering nodes, quest markers) have neither,
-- so they're left alone. Every skip and its reason goes in the debug report.
--
-- While a button is in the drawer, its add-on can't move it (its SetPoint/ClearAllPoints/SetParent
-- do nothing) and dragging it is off. Taking it back out puts everything back exactly as it was.

local _, S = ...

S.buttons = {}    -- name -> { frame, name, label, captured, saved... }
S.rejected = {}   -- name -> why it was skipped (for the debug report)

local function noop() end

-- Blizzard's own minimap pieces stay where they are.
local BLIZZARD = {
  "^Minimap", "^MiniMap", "^GameTimeFrame", "^TimeManager", "^QueueStatus", "^GarrisonLandingPage",
  "^ExpansionLandingPage", "^AddonCompartment", "^HybridMinimap", "^Blizzard", "^GameTime",
  "^MinimapCluster", "^LFG", "^Battlefield", "^WorldMap", "^Calendar", "^Tracking",
}

local BORDERS = {
  [136430] = true,                                         -- Interface\Minimap\MiniMap-TrackingBorder
  ["interface\\minimap\\minimap-trackingborder"] = true,
  ["interface/minimap/minimap-trackingborder"] = true,
}

local function IsBlizzard(name)
  for _, p in ipairs(BLIZZARD) do if name:find(p) then return true end end
  return false
end

local function HasButtonBorder(frame)
  for _, r in ipairs({ frame:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "Texture" then
      local t = r:GetTexture()
      if type(t) == "number" and BORDERS[t] then return true end
      if type(t) == "string" and BORDERS[t:lower()] then return true end
    end
  end
  return false
end

-- "LibDBIcon10_Details" -> "Details", "TendwellMinimapButton" -> "Tendwell"
function S:Friendly(name)
  local n = name:gsub("^LibDBIcon10_", "")
  n = n:gsub("[_ ]?[Mm]ini[Mm]ap[_ ]?[Bb]utton.*$", ""):gsub("[_ ]?[Mm]ini[Mm]ap$", ""):gsub("[_ ]?[Bb]utton$", "")
  n = n:gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
  if n == "" then n = name end
  return n
end

-- The picture to show for a button in the settings list.
function S:IconOf(b)
  local direct = b.icon or b.Icon
  if direct and direct.GetTexture and direct:GetTexture() then return direct:GetTexture() end
  for _, r in ipairs({ b:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() then
      local t = r:GetTexture()
      local low = type(t) == "string" and t:lower() or ""
      if t and not BORDERS[t] and not BORDERS[low] and not low:find("background") and not low:find("highlight") then
        local layer = r:GetDrawLayer()
        if layer == "ARTWORK" or layer == "BACKGROUND" then return t end
      end
    end
  end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function Check(frame)
  local name = frame.GetName and frame:GetName()
  if not name then return false, "no name" end
  if frame == S.main or name:find("^SeeYouSoon") then return false, "ours" end
  if frame.IsForbidden and frame:IsForbidden() then return false, "locked by the game" end
  if frame.IsProtected and frame:IsProtected() then return false, "protected" end
  if IsBlizzard(name) then return false, "Blizzard" end
  local w, h = frame:GetSize()
  w, h = w or 0, h or 0
  if w < 14 or w > 60 or h < 14 or h > 60 then return false, ("size %dx%d"):format(w, h) end
  if name:find("^LibDBIcon10_") then return true end
  if HasButtonBorder(frame) then return true end
  if name:lower():find("minimapbutton") then return true end
  return false, "doesn't look like a minimap button"
end

-- Hook a button's show/hide once, so the drawer re-arranges when its add-on hides or shows it.
local function WatchShown(e)
  if e.watching then return end
  e.watching = true
  e.lastShown = e.frame:IsShown()
  local function changed()
    local now = e.frame:IsShown()
    if now ~= e.lastShown then
      e.lastShown = now
      if e.captured then S:QueueLayout() end
    end
  end
  e.frame:HookScript("OnShow", changed)
  e.frame:HookScript("OnHide", changed)
end

-- Bring a button to the front of the drawer. Buttons made by LibDBIcon (Layer Swap, Dungeon Journal)
-- lock their strata and level, so they have to be unlocked first or they stay behind the drawer.
function S:Lift(e)
  local b = e.frame
  if b.SetFixedFrameStrata then b:SetFixedFrameStrata(false) end
  if b.SetFixedFrameLevel then b:SetFixedFrameLevel(false) end
  b:SetFrameStrata(S.drawer:GetFrameStrata())
  b:SetFrameLevel(S.drawer:GetFrameLevel() + 5)
end

function S:Capture(e)
  if e.captured or not S.drawer then return end
  if InCombatLockdown() then S.afterCombat = true; return end
  local b = e.frame
  local saved = { parent = b:GetParent(), strata = b:GetFrameStrata(), level = b:GetFrameLevel(), scale = b:GetScale(), points = {} }
  saved.fixedStrata = b.HasFixedFrameStrata and b:HasFixedFrameStrata() or false
  saved.fixedLevel = b.HasFixedFrameLevel and b:HasFixedFrameLevel() or false
  for i = 1, b:GetNumPoints() do saved.points[i] = { b:GetPoint(i) } end
  e.saved = saved
  -- the add-on's own versions (nil when the game's normal ones are in use)
  e.ownSetPoint, e.ownClear, e.ownParent = rawget(b, "SetPoint"), rawget(b, "ClearAllPoints"), rawget(b, "SetParent")
  e.SetPoint, e.ClearAllPoints, e.SetParent = b.SetPoint, b.ClearAllPoints, b.SetParent
  e.dragStart, e.dragStop = b:GetScript("OnDragStart"), b:GetScript("OnDragStop")

  e.SetParent(b, S.drawer)
  S:Lift(e)
  b:SetScale(1)
  b.SetPoint, b.ClearAllPoints, b.SetParent = noop, noop, noop
  b:SetScript("OnDragStart", nil)
  b:SetScript("OnDragStop", nil)
  WatchShown(e)
  e.captured = true
  S:Log("tucked in: " .. e.name)
end

function S:Release(e)
  if not e.captured then return end
  if InCombatLockdown() then S.afterCombat = true; return end
  local b, s = e.frame, e.saved
  b.SetPoint, b.ClearAllPoints, b.SetParent = e.ownSetPoint, e.ownClear, e.ownParent
  b:SetParent(s.parent)
  b:ClearAllPoints()
  for _, p in ipairs(s.points) do b:SetPoint(unpack(p)) end
  b:SetFrameStrata(s.strata)
  b:SetFrameLevel(s.level)
  if b.SetFixedFrameStrata then b:SetFixedFrameStrata(s.fixedStrata) end
  if b.SetFixedFrameLevel then b:SetFixedFrameLevel(s.fixedLevel) end
  b:SetScale(s.scale)
  b:SetScript("OnDragStart", e.dragStart)
  b:SetScript("OnDragStop", e.dragStop)
  e.captured = false
  S:Log("put back on the minimap: " .. e.name)
end

-- Places a captured button inside the drawer (the add-on's own SetPoint is switched off, so use ours).
function S:PlaceInDrawer(e, x, y)
  e.ClearAllPoints(e.frame)
  e.SetPoint(e.frame, "CENTER", S.drawer, "TOPLEFT", x, y)
end

local function Adopt(frame)
  local name = frame:GetName()
  local e = { frame = frame, name = name, label = S:Friendly(name) }
  S.buttons[name] = e
  S.rejected[name] = nil
  if SeeYouSoonDB.keepOut[name] then
    S:Log("found " .. name .. " (left on the minimap, as you set)")
  else
    S:Capture(e)
  end
end

local function LookIn(parent, found)
  if not parent or not parent.GetChildren then return end
  for _, c in ipairs({ parent:GetChildren() }) do
    local name = c.GetName and c:GetName()
    if name and not S.buttons[name] then
      local ok, why = Check(c)
      if ok then Adopt(c); found[#found + 1] = name else S.rejected[name] = why end
    end
  end
end

local lastCount
function S:Scan(why)
  if not SeeYouSoonDB or not S.drawer then return end
  if InCombatLockdown() then S.afterCombat = true; return end
  local found = {}
  LookIn(Minimap, found)
  LookIn(MinimapBackdrop, found)
  LookIn(MinimapCluster, found)
  local DBI = LibStub and LibStub("LibDBIcon-1.0", true)
  if DBI and DBI.objects then
    for _, b in pairs(DBI.objects) do
      local name = b.GetName and b:GetName()
      if name and not S.buttons[name] then
        local ok, reason = Check(b)
        if ok then Adopt(b); found[#found + 1] = name else S.rejected[name] = reason end
      end
    end
  end
  if #found > 0 then
    S:Log(("scan (%s): found %d new: %s"):format(why or "?", #found, table.concat(found, ", ")))
    S:QueueLayout()
    if S.RefreshOptions then S:RefreshOptions() end
  end
  S.scanned = true
  S:SyncExtras()
end

---------------------------------------------------------------------------
-- Add-ons that are only on the game's own list. With that list hidden there'd be no way to open them, so each gets a button
-- of its own in the drawer. It goes away again when the list comes back, or when the add-on turns out to have a button.
---------------------------------------------------------------------------
local extras = {}
local function Bare(s) return ((s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower():gsub("[^%w]", "")) end

local function HasButton(folder)
  local a = Bare(folder)
  for _, e in pairs(S.buttons) do
    if not e.extra then
      local b = Bare(S:Friendly(e.name))
      if b ~= "" and (a:sub(1, #b) == b or b:sub(1, #a) == a) then return true end
    end
  end
  return false
end

local function MakeExtra(folder, fn, title, icon)
  local b = CreateFrame("Button", "SeeYouSoonExtra_" .. folder:gsub("[^%w]", "_"), S.drawer)
  b:SetSize(31, 31)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(20, 20)
  b.icon:SetPoint("TOPLEFT", 7, -5)
  b.icon:SetTexture(tonumber(icon) or icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(title); GameTooltip:Show() end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button) S:Safe("open " .. folder, _G[fn], folder, button, self) end)
  return { frame = b, name = b:GetName(), label = title, extra = true, captured = true, SetPoint = b.SetPoint, ClearAllPoints = b.ClearAllPoints }
end

function S:SyncExtras()
  local A = C_AddOns
  if not (S.drawer and SeeYouSoonDB and A and A.GetNumAddOns and A.GetAddOnMetadata) then return end
  if not S.scanned then return end                 -- real buttons first
  if not SeeYouSoonDB.hideList and not next(extras) then return end
  local changed = false
  for i = 1, A.GetNumAddOns() do
    local folder = A.GetAddOnInfo(i)
    local fn = folder and folder ~= "SeeYouSoon" and A.IsAddOnLoaded(folder) and A.GetAddOnMetadata(folder, "AddonCompartmentFunc")
    if fn and type(_G[fn]) == "function" then
      local want = SeeYouSoonDB.hideList and not HasButton(folder) or false
      local e = extras[folder]
      if want and not e then
        e = MakeExtra(folder, fn, A.GetAddOnMetadata(folder, "Title") or folder, A.GetAddOnMetadata(folder, "IconTexture"))
        extras[folder] = e
      end
      if e and want ~= (S.buttons[e.name] ~= nil) then
        S.buttons[e.name] = want and e or nil
        e.frame:SetShown(want)
        S:Log((want and "added to the drawer: " or "taken out of the drawer: ") .. folder)
        changed = true
      end
    end
  end
  if changed then S:QueueLayout() end
end

-- Add-ons make their buttons at different times, so look a few times after logging in,
-- then only when something new has been added to the minimap.
local function ChildCount()
  local n = (Minimap and Minimap:GetNumChildren() or 0) + (MinimapBackdrop and MinimapBackdrop:GetNumChildren() or 0)
  local DBI = LibStub and LibStub("LibDBIcon-1.0", true)
  if DBI and DBI.objects then for _ in pairs(DBI.objects) do n = n + 1 end end
  return n
end

S:On("PLAYER_ENTERING_WORLD", function()
  for _, t in ipairs({ 0.5, 2, 5, 10, 20 }) do S:After(t, "scan", function() S:Scan(t .. "s after loading") end) end
end)

S:AfterLoad(function()
  C_Timer.NewTicker(5, function()
    S:Safe("watch", function()
      local n = ChildCount()
      if n ~= lastCount then lastCount = n; S:Scan("minimap changed") end
    end)
  end)
end)

S:On("PLAYER_REGEN_ENABLED", function()
  if not S.afterCombat then return end
  S.afterCombat = false
  for _, e in pairs(S.buttons) do
    if SeeYouSoonDB.keepOut[e.name] then S:Release(e) else S:Capture(e) end
  end
  S:Scan("after combat")
  S:QueueLayout()
end)

-- From the settings window: in the drawer, or back on the minimap.
function S:SetKeepOut(name, out)
  SeeYouSoonDB.keepOut[name] = out and true or nil
  local e = S.buttons[name]
  if not e then return end
  if out then S:Release(e) else S:Capture(e) end
  S:QueueLayout()
end
