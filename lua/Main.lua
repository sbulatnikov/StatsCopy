-- StatsCopy: copy equipment stat assignments, never stat point totals.
local button = mainForm:GetChildChecked("Copy", false)
local job = nil
local clock = 0
local blockedUntil = 0
local types = { ENUM_SpecialStatType_Offence, ENUM_SpecialStatType_Defence }
local names = {
    [ENUM_SpecialStatType_Offence] = {
        "Пылающая Инсигния Атаки", "Премиальная Инсигния Атаки", "Инсигния Атаки"
    },
    [ENUM_SpecialStatType_Defence] = {
        "Пылающая Инсигния Защиты", "Премиальная Инсигния Защиты", "Инсигния Защиты"
    }
}

local function Say(text)
    -- Local chat display only: no message is sent to other players.
    local chatLog = stateMainForm:GetChildUnchecked("ChatLog", false)
    local chat = chatLog and chatLog:GetChildUnchecked("Container", true)
        or stateMainForm:GetChildUnchecked("Chat", true)
    if not chat then return end
    local message = common.CreateValuedText()
    message:SetFormat(userMods.ToWString("<body alignx='left' fontsize='14' shadow='1'><r name='text'/></body>"))
    message:SetVal("text", userMods.ToWString("[SC] " .. text))
    chat:PushFrontText(message)
end

local function Stop(text)
    -- An already submitted request cannot be recalled. Prevent immediate restart.
    if job and job.pending then blockedUntil = clock + 12 end
    job = nil
    Say(text)
end

local function Same(a, b)
    return a ~= nil and b ~= nil and common.IsEqualStats(a, b)
end

local function Read(item)
    local bonus = itemLib.GetBonus(item)
    if not bonus or not bonus.specStats then return nil end
    local result, count = {}, 0
    for _, stat in pairs(bonus.specStats) do
        count = count + 1
        if stat.type == types[1] or stat.type == types[2] then
            -- Multiple stats of one category do not unambiguously expose assignments.
            if result[stat.type] then return nil end
            result[stat.type] = stat.id
        end
    end
    if count == 0 then return {} end
    return result
end

local function FindInsignia(kind, targetItem)
    local inventory = containerLib.GetItems(ITEM_CONT_INVENTORY) or {}
    for _, name in ipairs(names[kind]) do
        local best, bestSlot, bestBound = nil, nil, false
        for slot, item in pairs(inventory) do
            local info = itemLib.GetItemInfo(item)
            if info and info.name and info.name == userMods.ToWString(name)
                and itemLib.IsUseOnItemAndTakeActions(item)
                and itemLib.CanUseOnItem(item, targetItem) == true then
                local binding = itemLib.GetBindingInfo(item)
                local bound = binding and binding.isBound or false
                if best == nil or (bound and not bestBound)
                    or (bound == bestBound and slot < bestSlot) then
                    best, bestSlot, bestBound = item, slot, bound
                end
            end
        end
        if best then return best end
    end
end

local function CheckContext()
    if not job then return false end
    if not avatar.IsExist() or avatar.GetId() ~= job.selfId then
        Stop("Персонаж сменился. Остановлено.") return false
    end
    if object.IsInCombat(job.selfId) then
        Stop("В бою копирование остановлено.") return false
    end
    if avatar.GetTarget() ~= job.target then
        Stop("Цель сменилась. Остановлено.") return false
    end
    if job.cells then
        local equipped = unit.GetEquipmentItemIds(job.selfId, ITEM_CONT_EQUIPMENT) or {}
        for _, cell in ipairs(job.cells) do
            if equipped[cell.slot] ~= cell.item then
                Stop("Экипировка изменилась. Копирование остановлено.") return false
            end
        end
    end
    return true
end

local function Advance()
    if not CheckContext() or job.phase ~= "apply" or job.pending then return end
    local equipped = unit.GetEquipmentItemIds(job.selfId, ITEM_CONT_EQUIPMENT) or {}
    -- Validate every slot before issuing another request, including completed slots.
    for _, cell in ipairs(job.cells) do
        if equipped[cell.slot] ~= cell.item then
            Stop("Экипировка изменилась. Нажмите кнопку заново.") return
        end
    end
    for _, cell in ipairs(job.cells) do
        local actual = Read(cell.item)
        if not actual then Stop("Не удалось прочитать характеристики своей вещи.") return end
        for _, kind in ipairs(types) do
            local wanted = cell.stats[kind]
            if wanted and not Same(wanted, actual[kind]) then
                if not actual[kind] then Stop("На своей вещи нет нужного типа характеристики.") return end
                if (cell.tries[kind] or 0) >= 10 then
                    Stop("Лимит 10 попыток для стата в слоте " .. cell.slot .. ". Расстановка скопирована частично.") return
                end
                local insignia = FindInsignia(kind, cell.item)
                if not insignia then
                    Stop("Нет подходящей инсигнии " .. (kind == types[1] and "атаки" or "защиты") .. ". Слот " .. cell.slot) return
                end
                cell.tries[kind] = (cell.tries[kind] or 0) + 1
                job.pending = { item = cell.item, kind = kind, before = actual[kind], deadline = clock + 12 }
                avatar.UseItemOnItemAndTakeActions(insignia, cell.item)
                return
            end
        end
    end
    Stop("Расстановка скопирована: " .. #job.cells .. " слотов. Значения статов зависят от ваших вещей.")
end

local function Capture()
    if not CheckContext() or job.phase ~= "inspect" then return end
    local info = avatar.GetInspectInfo()
    if not info or info.playerId ~= job.target then return end
    local source = unit.GetEquipmentItemIds(job.target, ITEM_CONT_EQUIPMENT)
    local own = unit.GetEquipmentItemIds(job.selfId, ITEM_CONT_EQUIPMENT)
    if not source or not own then return end
    local cells = {}
    for slot = 0, DRESS_SLOT_UNDRESSABLE - 1 do
        local item = source[slot]
        if item then
            local stats = Read(item)
            if not stats then
                Stop("Неоднозначные или недоступные статы цели, слот " .. slot .. ". Изменений нет.") return
            end
            if next(stats) then
                if not own[slot] then Stop("У вас пустой слот " .. slot .. ". Изменений нет.") return end
                local actual = Read(own[slot])
                if not actual then Stop("Неоднозначные статы своей вещи, слот " .. slot .. ". Изменений нет.") return end
                for _, kind in ipairs(types) do
                    if stats[kind] and not actual[kind] then
                        Stop("Несовместимая вещь в слоте " .. slot .. ". Изменений нет.") return
                    end
                    if stats[kind] and not Same(stats[kind], actual[kind]) and not FindInsignia(kind, own[slot]) then
                        Stop("Нет подходящих инсигний для слота " .. slot .. ". Изменений нет.") return
                    end
                end
                cells[#cells + 1] = { slot = slot, item = own[slot], stats = stats, tries = {} }
            end
        end
    end
    if #cells == 0 then return end
    job.cells, job.phase = cells, "apply"
    Advance()
end

local function Click()
    if job then Stop("Остановлено. Уже отправленная смена характеристики может завершиться.") return end
    if clock < blockedUntil then Say("Ожидайте завершения предыдущего запроса несколько секунд.") return end
    if not avatar.IsExist() then Say("Персонаж не загружен.") return end
    local selfId, target = avatar.GetId(), avatar.GetTarget()
    if not target or target == selfId or not unit.IsPlayer(target) then Say("Выберите другого игрока.") return end
    if object.IsInCombat(selfId) then Say("Выйдите из боя.") return end
    if not avatar.IsInspectAllowed() then Say("Осмотр здесь недоступен.") return end
    job = { selfId = selfId, target = target, phase = "inspect", deadline = clock + 12 }
    Say("Читаю расстановку цели. При применении расходуются инсигнии.")
    avatar.StartInspect(target)
    Capture()
end

local function Continue()
    if not CheckContext() then return end
    if job.phase == "inspect" then
        if clock >= job.deadline then Stop("Не удалось получить экипировку цели.") else Capture() end
        return
    end
    if job.pending then
        local pending = job.pending
        local actual = Read(pending.item)
        if actual and actual[pending.kind] and not Same(actual[pending.kind], pending.before) then
            job.pending = nil
            Advance()
        elseif clock >= pending.deadline then
            Stop("Нет подтверждения смены стата. Остановлено, повторный запрос не отправлен.")
        end
    else
        Advance()
    end
end

local function Tick()
    clock = clock + 1
    Continue() -- Fallback for missed notifications and the response timeout.
end

local function ItemChanged(params)
    if job and job.pending and params.itemId == job.pending.item then
        Continue() -- Advance only when GetBonus confirms the requested category changed.
    end
end

local function EquipmentChanged(params)
    if job and params.slotType == ITEM_CONT_EQUIPMENT
        and (params.unitId == job.target or params.unitId == job.selfId) then
        Continue()
    end
end

-- AOPanel and its maintained variants use the same registration/click protocol.
local panelNames = { "UserAddon/AOPanel", "UserAddon/AOPanelMod", "UserAddon/AOPanelModFetish" }
local panelRegistered = false

local function PanelRegister()
    common.SendUserModsEvent("AOPANEL_SEND_ADDON", {
        name = "StatsCopy", sysName = "StatsCopy",
        param = { ptype = "button", size = 32, header = { val = userMods.ToWString("SC") } }
    })
    panelRegistered = true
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
        button:Show(true)
    end
end

button:SetVal("button_label", userMods.ToWString("SC"))
common.RegisterReactionHandler(Click, "COPY_TARGET_STATS")
common.RegisterEventHandler(Tick, "EVENT_SECOND_TIMER")
common.RegisterEventHandler(ItemChanged, "EVENT_GAME_ITEM_CHANGED")
common.RegisterEventHandler(EquipmentChanged, "EVENT_UNIT_EQUIPMENT_CHANGED")
common.RegisterEventHandler(Capture, "EVENT_INSPECT_STARTED")
common.RegisterEventHandler(PanelRegister, "AOPANEL_START")
common.RegisterEventHandler(PanelState, "EVENT_ADDON_LOAD_STATE_CHANGED")
common.RegisterEventHandler(function(params)
    if params.sender == "StatsCopy" then Click() end
end, "AOPANEL_BUTTON_LEFT_CLICK")
for _, name in ipairs(panelNames) do
    local info = common.GetAddonInfo(name)
    if info and info.state == ADDON_STATE_LOADED then PanelRegister() break end
end
