-- See You Soon: the settings window (right-click the button, or the add-on button by the minimap),
-- and the debug log window.

local _, S = ...

local ROW = 28
local ROWS = 10
local win, rows, scroll, dbg

local function Text(parent, template, r, g, b)
  local t = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  if r then t:SetTextColor(r, g, b) end
  return t
end

local function Sorted()
  local list = {}
  for _, e in pairs(S.buttons) do if not e.extra then list[#list + 1] = e end end
  table.sort(list, function(a, b) return a.label:lower() < b.label:lower() end)
  return list
end

function S:RefreshOptions()
  if not win or not win:IsShown() then return end
  local list = Sorted()
  FauxScrollFrame_Update(scroll, #list, ROWS, ROW)
  local offset = FauxScrollFrame_GetOffset(scroll)
  for i = 1, ROWS do
    local r = rows[i]
    local e = list[i + offset]
    if e then
      r.entry = e
      r.icon:SetTexture(S:IconOf(e.frame))
      r.name:SetText(e.label)
      r.check:SetChecked(not SeeYouSoonDB.keepOut[e.name])
      r.note:SetText(e.frame:IsShown() and "" or "hidden by its add-on")
      r:Show()
    else
      r.entry = nil
      r:Hide()
    end
  end
  win.none:SetShown(#list == 0)
  win.count:SetText(#list == 1 and "1 button found" or (#list .. " buttons found"))
end

local function MakeWindow()
  win = CreateFrame("Frame", "SeeYouSoonOptions", UIParent, "BasicFrameTemplateWithInset")
  win:SetSize(380, 560)
  win:SetPoint("CENTER")
  win:SetFrameStrata("DIALOG")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:SetScript("OnShow", function() S:RefreshOptions() end)
  tinsert(UISpecialFrames, "SeeYouSoonOptions")   -- Escape closes it
  win.TitleText = win.TitleText or Text(win, "GameFontHighlight")
  win.TitleText:SetText("See You Soon")

  local head = Text(win, "GameFontNormal")
  head:SetPoint("TOPLEFT", 16, -34)
  head:SetText("Buttons in the drawer")
  local sub = Text(win, "GameFontHighlightSmall", 0.8, 0.8, 0.8)
  sub:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
  sub:SetWidth(340)
  sub:SetJustifyH("LEFT")
  sub:SetText("Ticked buttons are tucked into the drawer. Untick one to put it back on the minimap's edge.")
  win.count = Text(win, "GameFontHighlightSmall", 0.6, 0.6, 0.6)
  win.count:SetPoint("TOPRIGHT", -18, -36)

  scroll = CreateFrame("ScrollFrame", "SeeYouSoonOptionsScroll", win, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -78)
  scroll:SetSize(330, ROW * ROWS)
  scroll:SetScript("OnVerticalScroll", function(self, offset)
    FauxScrollFrame_OnVerticalScroll(self, offset, ROW, function() S:RefreshOptions() end)
  end)

  rows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Button", nil, win)
    r:SetSize(330, ROW)
    r:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -(i - 1) * ROW)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0.4, 0.08)
    r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.check:SetSize(24, 24)
    r.check:SetPoint("LEFT", 2, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", r.check, "RIGHT", 4, 0)
    r.name = Text(r)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.note = Text(r, "GameFontHighlightSmall", 0.6, 0.6, 0.6)
    r.note:SetPoint("RIGHT", -6, 0)
    local function toggle()
      if not r.entry then return end
      local inDrawer = r.check:GetChecked()
      S:SetKeepOut(r.entry.name, not inDrawer)
      S:RefreshOptions()
    end
    r.check:SetScript("OnClick", toggle)
    r:SetScript("OnClick", function() r.check:SetChecked(not r.check:GetChecked()); toggle() end)
    rows[i] = r
  end

  win.none = Text(win, "GameFontHighlightSmall", 0.8, 0.8, 0.8)
  win.none:SetPoint("TOPLEFT", scroll, "TOPLEFT", 6, -8)
  win.none:SetWidth(320)
  win.none:SetJustifyH("LEFT")
  win.none:SetText("No add-on buttons found yet. They're picked up as your add-ons load; click Look again if one is missing.")

  -- Settings under the list
  local y = -78 - ROW * ROWS - 12

  local hover = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
  hover:SetSize(26, 26)
  hover:SetPoint("TOPLEFT", 12, y)
  local hoverText = Text(hover)
  hoverText:SetPoint("LEFT", hover, "RIGHT", 2, 0)
  hoverText:SetText("Open the drawer when I hover over the button")
  hover:SetScript("OnShow", function(self) self:SetChecked(SeeYouSoonDB.hover) end)
  hover:SetScript("OnClick", function(self)
    SeeYouSoonDB.hover = self:GetChecked() and true or false
    S:Log("open on " .. (SeeYouSoonDB.hover and "hover" or "click"))
  end)

  for _, o in ipairs({ { "hideClock", "Hide the clock on the minimap" }, { "hideList", "Hide the game's add-on list by the minimap" } }) do
    local key, words = o[1], o[2]
    local box = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
    box:SetSize(26, 26)
    box:SetPoint("TOPLEFT", 12, y - 26)
    local t = Text(box)
    t:SetPoint("LEFT", box, "RIGHT", 2, 0)
    t:SetText(words)
    box:SetScript("OnShow", function(self) self:SetChecked(SeeYouSoonDB[key]) end)
    box:SetScript("OnClick", function(self)
      SeeYouSoonDB[key] = self:GetChecked() and true or false
      S:Log(key .. " " .. (SeeYouSoonDB[key] and "on" or "off"))
      S:ApplyGame()
    end)
    y = y - 28
  end

  if DevVulxErrors and DevVulxErrors.ShareSwitch then
    local share = DevVulxErrors.ShareSwitch(win, "SeeYouSoon")
    share:SetSize(26, 26)
    share:SetPoint("TOPLEFT", 12, y - 26)
    y = y - 30
  end

  local ok, slider = pcall(CreateFrame, "Slider", "SeeYouSoonColumns", win, "OptionsSliderTemplate")
  if not ok then slider = CreateFrame("Slider", "SeeYouSoonColumns", win, "UISliderTemplate"); S:Log("no OptionsSliderTemplate; using a plain slider") end
  -- The game's slider template brings its own "value changed" script, which calls something it doesn't have here and stops this window
  -- halfway through being built. It goes before anything below can set it off; ours is set further down.
  slider:SetScript("OnValueChanged", nil)
  slider:SetPoint("TOPLEFT", 22, y - 46)
  slider:SetWidth(200)
  slider:SetMinMaxValues(3, 10)
  slider:SetValueStep(1)
  slider:SetObeyStepMode(true)
  local low = slider.Low or _G["SeeYouSoonColumnsLow"]
  local high = slider.High or _G["SeeYouSoonColumnsHigh"]
  local label = slider.Text or _G["SeeYouSoonColumnsText"]
  if not label then label = Text(win, "GameFontHighlightSmall"); label:SetPoint("BOTTOM", slider, "TOP", 0, 2) end
  if low then low:SetText("3") end
  if high then high:SetText("10") end
  slider:SetScript("OnShow", function(self) self:SetValue(SeeYouSoonDB.columns or 6) end)
  slider:SetScript("OnValueChanged", function(self, v)
    v = math.floor(v + 0.5)
    SeeYouSoonDB.columns = v
    if label then label:SetText("Buttons per row: " .. v) end
    S:QueueLayout()
  end)

  local again = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  again:SetSize(110, 24)
  again:SetPoint("BOTTOMLEFT", 14, 12)
  again:SetText("Look again")
  again:SetScript("OnClick", function() S:Scan("Look again button"); S:RefreshOptions() end)
  again:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Searches the minimap for add-on buttons again.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  again:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local debug = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  debug:SetSize(110, 24)
  debug:SetPoint("BOTTOMRIGHT", -14, 12)
  debug:SetText("Debug log")
  debug:SetScript("OnClick", function() S:ToggleDebug() end)

  win:Hide()
end

function S:ToggleOptions()
  if not win then MakeWindow() end
  if win:IsShown() then win:Hide() else win:Show() end
end

---------------------------------------------------------------------------
-- Debug log: everything in one box, ready to copy (Ctrl+A, Ctrl+C)
---------------------------------------------------------------------------
local function MakeDebug()
  dbg = CreateFrame("Frame", "SeeYouSoonDebug", UIParent, "BasicFrameTemplateWithInset")
  dbg:SetSize(560, 420)
  dbg:SetPoint("CENTER", 40, -20)
  dbg:SetFrameStrata("DIALOG")
  dbg:SetFrameLevel(30)
  dbg:SetClampedToScreen(true)
  dbg:SetMovable(true)
  dbg:EnableMouse(true)
  dbg:RegisterForDrag("LeftButton")
  dbg:SetScript("OnDragStart", dbg.StartMoving)
  dbg:SetScript("OnDragStop", dbg.StopMovingOrSizing)
  tinsert(UISpecialFrames, "SeeYouSoonDebug")
  dbg.TitleText = dbg.TitleText or Text(dbg, "GameFontHighlight")
  dbg.TitleText:SetText("See You Soon: debug log")

  local hint = Text(dbg, "GameFontHighlightSmall", 0.8, 0.8, 0.8)
  hint:SetPoint("TOPLEFT", 14, -32)
  hint:SetText("Click in the box, press Ctrl+A, then Ctrl+C to copy it.")

  local sf = CreateFrame("ScrollFrame", "SeeYouSoonDebugScroll", dbg, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 12, -52)
  sf:SetPoint("BOTTOMRIGHT", -32, 44)
  local box = CreateFrame("EditBox", nil, sf)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetMaxLetters(0)
  box:SetFontObject(ChatFontNormal)
  box:SetWidth(500)
  box:SetScript("OnEscapePressed", function() dbg:Hide() end)
  sf:SetScrollChild(box)
  dbg.box = box


  local refresh = CreateFrame("Button", nil, dbg, "UIPanelButtonTemplate")
  refresh:SetSize(110, 24)
  refresh:SetPoint("BOTTOMLEFT", 14, 12)
  refresh:SetText("Refresh")
  refresh:SetScript("OnClick", function() box:SetText(S:Report()) end)

  local clear = CreateFrame("Button", nil, dbg, "UIPanelButtonTemplate")
  clear:SetSize(110, 24)
  clear:SetPoint("BOTTOMRIGHT", -14, 12)
  clear:SetText("Clear log")
  clear:SetScript("OnClick", function() wipe(SeeYouSoonDB.log); S:Log("log cleared"); box:SetText(S:Report()) end)

  dbg:SetScript("OnShow", function() box:SetText(S:Report()) end)
  dbg:Hide()
end

function S:ToggleDebug()
  if not dbg then MakeDebug() end
  if dbg:IsShown() then dbg:Hide() else dbg:Show() end
end

-- Backup only: everything is in the window, no commands to remember.
SLASH_SEEYOUSOON1 = "/seeyousoon"
SLASH_SEEYOUSOON2 = "/sys"
SlashCmdList.SEEYOUSOON = function() S:ToggleOptions() end
