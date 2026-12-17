-- See You Soon: the one button on the minimap's edge, and the drawer that opens from it.
--   Hover (or click, if you set it that way): the drawer opens with every tucked-away button.
--   Click: keeps the drawer open until you click again (when opening on hover).
--   Right-click: settings.   Drag: slide the button around the minimap's edge.

local _, S = ...

local SLOT = 36       -- space for each button in the drawer
local PAD = 10        -- inside edge of the drawer
local HEAD = 22       -- room for the title
local CLOSE_DELAY = 0.45

---------------------------------------------------------------------------
-- The drawer
---------------------------------------------------------------------------
local drawer = CreateFrame("Frame", "SeeYouSoonDrawer", UIParent, "BackdropTemplate")
S.drawer = drawer
drawer:SetFrameStrata("HIGH")
drawer:SetFrameLevel(20)
drawer:SetClampedToScreen(true)
drawer:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
drawer:SetBackdropColor(0.04, 0.05, 0.09, 0.94)
drawer:SetBackdropBorderColor(0.78, 0.63, 0.32, 1)
drawer:Hide()

drawer.title = drawer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
drawer.title:SetPoint("TOPLEFT", PAD, -8)
drawer.title:SetText("See You Soon")

-- Shows "kept open" in the corner while a click is holding the drawer open (no lock picture: it read as "locked").
drawer.pin = drawer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
drawer.pin:SetPoint("TOPRIGHT", -10, -8)
drawer.pin:SetText("kept open")
drawer.pin:Hide()

drawer.empty = drawer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
drawer.empty:SetPoint("TOPLEFT", PAD, -HEAD - 4)
drawer.empty:SetWidth(200)
drawer.empty:SetJustifyH("LEFT")
drawer.empty:SetText("No add-on buttons here yet. They're picked up as your add-ons load.")

local function Shown()
  local list = {}
  for _, e in pairs(S.buttons) do
    if e.captured and e.frame:IsShown() then list[#list + 1] = e end
  end
  table.sort(list, function(a, b) return a.label:lower() < b.label:lower() end)
  return list
end

function S:Layout()
  local list = Shown()
  local cols = math.max(2, math.min(SeeYouSoonDB.columns or 6, 12))
  if #list > 0 and #list < cols then cols = #list end
  local rows = math.max(1, math.ceil(#list / cols))
  if #list == 0 then
    drawer:SetSize(220, HEAD + 44)
    drawer.empty:Show()
  else
    drawer:SetSize(math.max(cols * SLOT + PAD * 2, 110), rows * SLOT + PAD * 2 + HEAD - 4)
    drawer.empty:Hide()
  end
  for i, e in ipairs(list) do
    local c = (i - 1) % cols
    local r = math.floor((i - 1) / cols)
    S:PlaceInDrawer(e, PAD + c * SLOT + SLOT / 2, -(HEAD + PAD - 4) - r * SLOT - SLOT / 2)
  end
  if S.main then S.main.UpdateCount(#list) end
end

local queued
function S:QueueLayout()
  if queued then return end
  queued = true
  C_Timer.After(0, function() queued = false; S:Safe("layout", S.Layout, S) end)
end

---------------------------------------------------------------------------
-- The button on the minimap's edge
---------------------------------------------------------------------------
local main = CreateFrame("Button", "SeeYouSoonMinimapButton", Minimap)
S.main = main
main:SetSize(31, 31)
main:SetFrameStrata("MEDIUM")
main:SetFrameLevel(9)
main:RegisterForClicks("LeftButtonUp", "RightButtonUp")
main:RegisterForDrag("LeftButton")
main:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icon = main:CreateTexture(nil, "BACKGROUND")
icon:SetSize(20, 20)
icon:SetPoint("TOPLEFT", 7, -5)
icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
local border = main:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local badge = main:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
badge:SetPoint("BOTTOMRIGHT", -2, 3)
function main.UpdateCount(n) badge:SetText(n > 0 and n or "") end

-- Sit on the minimap's edge like the other buttons, whatever size the minimap is.
local function Place()
  local a = math.rad(SeeYouSoonDB and SeeYouSoonDB.angle or 225)
  local w = Minimap:GetWidth() or 0
  if w < 100 then w = 140 end
  local r = (w / 2) + 14
  main:ClearAllPoints()
  main:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
S.PlaceMain = Place
Minimap:HookScript("OnSizeChanged", function() S:Safe("place", Place) end)

-- Open the drawer on the side of the button with the most room.
local function Anchor()
  drawer:ClearAllPoints()
  local x, y = main:GetCenter()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  if not x then drawer:SetPoint("CENTER"); return end
  local right = x > sw / 2
  local top = y > sh / 2
  local v = top and "TOP" or "BOTTOM"
  if right then
    drawer:SetPoint(v .. "RIGHT", main, v .. "LEFT", -2, top and 6 or -6)
  else
    drawer:SetPoint(v .. "LEFT", main, v .. "RIGHT", 2, top and 6 or -6)
  end
end

local pinned = false
local away = 0

local function Open()
  S:Layout()
  Anchor()
  drawer:Show()
  away = 0
end

local function Close()
  pinned = false
  drawer.pin:Hide()
  drawer:Hide()
end
S.CloseDrawer = Close

drawer:SetScript("OnUpdate", function(self, elapsed)
  if pinned or not SeeYouSoonDB.hover then return end
  if main:IsMouseOver() or self:IsMouseOver(4, -4, -4, 4) then away = 0; return end
  away = away + elapsed
  if away > CLOSE_DELAY then Close() end
end)

main:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("See You Soon")
  local n = #Shown()
  GameTooltip:AddLine(n == 1 and "1 add-on button tucked away." or (n .. " add-on buttons tucked away."), 1, 1, 1)
  if SeeYouSoonDB.hover then
    GameTooltip:AddLine("Click to keep it open. Right-click for settings. Drag to move.", 0.7, 0.7, 0.7, true)
  else
    GameTooltip:AddLine("Click to open. Right-click for settings. Drag to move.", 0.7, 0.7, 0.7, true)
  end
  GameTooltip:Show()
  if SeeYouSoonDB.hover and not drawer:IsShown() then S:Safe("open", Open) end
end)
main:SetScript("OnLeave", function() GameTooltip:Hide() end)

main:SetScript("OnClick", function(_, button)
  GameTooltip:Hide()
  if button == "RightButton" then
    Close()
    S:ToggleOptions()
    return
  end
  if SeeYouSoonDB.hover then
    if pinned then Close() else
      if not drawer:IsShown() then S:Safe("open", Open) end
      pinned = true
      drawer.pin:Show()
    end
  else
    if drawer:IsShown() then Close() else S:Safe("open", Open) end
  end
end)

main:SetScript("OnDragStart", function(self)
  Close()
  GameTooltip:Hide()
  self:SetScript("OnUpdate", function()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local sc = Minimap:GetEffectiveScale()
    SeeYouSoonDB.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
    Place()
  end)
end)
main:SetScript("OnDragStop", function(self)
  self:SetScript("OnUpdate", nil)
  S:Log(("moved the button to %d degrees"):format(math.floor(SeeYouSoonDB.angle)))
end)

-- Clicking anywhere else on the screen closes a drawer kept open with a click.
drawer:RegisterEvent("GLOBAL_MOUSE_DOWN")
drawer:SetScript("OnEvent", function(self)
  if self:IsShown() and not self:IsMouseOver() and not main:IsMouseOver() then
    if pinned or not SeeYouSoonDB.hover then Close() end
  end
end)

S:AfterLoad(function()
  Place()
  C_Timer.After(1, function() S:Safe("place", Place) end)  -- the minimap can settle its size a moment later
end)

function SeeYouSoon_OnCompartmentClick() S:ToggleOptions() end
