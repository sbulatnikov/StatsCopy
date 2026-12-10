SC.UI = {}
local UI = SC.UI
local button = mainForm:GetChildChecked("Copy", false)
local panelNames = { "UserAddon/AOPanel", "UserAddon/AOPanelMod", "UserAddon/AOPanelModFetish" }
local panelRegistered = false
local ignoreUntil = 0
local pressed = false

local function DragMoved()
    local id = DnD.Dragging
    local data = id and DnD.Widgets and DnD.Widgets[id]
    if not data or data.wtMovable ~= button then return false end
    local place, initial = DnD.Place, DnD.Reset
    return place and initial and (place.posX ~= initial.posX or place.posY ~= initial.posY)
end

local function StandaloneClick(params)
    params = params or {}
    -- Некоторые кнопки присылают обе фазы щелчка — исполняем действие один раз.
    if params.active == true then
        pressed = true
    elseif params.active == false and pressed then
        pressed = false
        return
    end
    -- Ожидаем: отпускание после переноса выглядит как щелчок — пропускаем его.
    if DragMoved() or SC.Now() < ignoreUntil then return end
    UI.onClick()
end

local function PanelRegister()
    -- Ожидаем: панель включили во время переноса — отменяем незавершённый перенос.
    if DnD.IsDragging() then DnD.StopDragging(false) end
    common.SendUserModsEvent("AOPANEL_SEND_ADDON", {
        name = "StatsCopy", sysName = "StatsCopy",
        param = { ptype = "button", size = 32, header = { val = userMods.ToWString("SC") } }
    })
    panelRegistered = true
    DnD.Enable(button, false)
    button:Show(false)
end

local function PanelState(params)
    local known = false
    for _, name in ipairs(panelNames) do
        if params.name == name then known = true end
    end
    if not known then return end
    if params.state == ADDON_STATE_LOADED then
        if not panelRegistered then PanelRegister() end
    elseif params.state == ADDON_STATE_UNLOADING or params.state == ADDON_STATE_NOT_LOADED
        or params.state == ADDON_STATE_NOT_INITED or params.state == ADDON_STATE_RELOADING then
        panelRegistered = false
        DnD.Enable(button, true)
        button:Show(true)
    end
end

function UI.Init()
    button:SetVal("button_label", userMods.ToWString("SC"))
    -- Библиотека сохраняет положение в DnD:StatsCopy.Copy и ограничивает кнопкой экран.
    DnD.Init(button, button, true, true)
    local stopDragging = DnD.StopDragging
    DnD.StopDragging = function(success)
        if DragMoved() then ignoreUntil = SC.Now() + 250 end
        return stopDragging(success)
    end
    common.RegisterReactionHandler(StandaloneClick, "COPY_TARGET_STATS")
    common.RegisterEventHandler(PanelRegister, "AOPANEL_START")
    common.RegisterEventHandler(PanelState, "EVENT_ADDON_LOAD_STATE_CHANGED")
    common.RegisterEventHandler(function(params)
        if params.sender == "StatsCopy" then UI.onClick() end
    end, "AOPANEL_BUTTON_LEFT_CLICK")
    for _, name in ipairs(panelNames) do
        local info = common.GetAddonInfo(name)
        -- Ожидаем: панель не установлена или выключена — оставляем отдельную SC.
        if info and info.state == ADDON_STATE_LOADED then PanelRegister() break end
    end
end
