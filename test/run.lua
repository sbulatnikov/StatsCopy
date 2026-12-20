local source = assert(arg[1], "compiled package Main.lua path required")
local passes = 0
local function fixture(loadedPanel, savedConfig)
    local f = { events = {}, reactions = {}, requests = {}, target = 2, inspect = false,
        combat = false, allowed = true, mine = {[0] = 100}, theirs = {[0] = 200},
        stats = {}, inventory = {[0] = 300, [4] = 301}, names = {}, sent = {}, messages = {}, now = 1000, config = savedConfig or {} }
    ADDON_STATE_LOADED, ADDON_STATE_UNLOADING, ADDON_STATE_NOT_LOADED = 1, 2, 3
    ADDON_STATE_NOT_INITED, ADDON_STATE_RELOADING = 4, 5
    ENUM_SpecialStatType_Offence, ENUM_SpecialStatType_Defence = 0, 1
    ITEM_CONT_EQUIPMENT, ITEM_CONT_INVENTORY, DRESS_SLOT_UNDRESSABLE = 1, 2, 50
    local function stats(a, d, value)
        return {specStats = {{id=a, type=0, value=value or 20}, {id=d, type=1, value=value or 20}}}
    end
    f.makeStats = stats
    f.stats[100], f.stats[200] = stats(1,3), stats(2,4,100)
    WIDGET_ALIGN_LOW, WIDGET_ALIGN_HIGH, WIDGET_ALIGN_CENTER, WIDGET_ALIGN_BOTH, WIDGET_ALIGN_LOW_ABS = 0, 1, 2, 3, 4
    KBF_NONE = 0
    Global = function(name,value) _G[name]=value end
    f.buttonVisible = true
    f.position = {posX=30,posY=220,highPosX=0,highPosY=0,sizeX=32,sizeY=32,alignX=0,alignY=0}
    local function clone(t) local n={} for k,v in pairs(t) do n[k]=v end return n end
    local button=newproxy(true)
    local methods={
        SetVal=function(_,_,v) f.label=v end,
        Show=function(_,v) f.buttonVisible=v end,
        GetName=function() return "Copy" end,
        GetInstanceId=function() return 10 end,
        GetParent=function() return mainForm end,
        GetPlacementPlain=function() return clone(f.position) end,
        SetPlacementPlain=function(_,v) f.position=clone(v) end,
        DNDRegisterGeneric=function() f.registered=true; return 10 end,
        DNDEnable=function(_,v) f.dragEnabled=v end,
        DNDConfirmPickAttempt=function() end,
        DNDConfirmDropAttempt=function() end
    }
    getmetatable(button).__index=methods
    mainForm = {
        GetChildChecked=function(_,name) assert(name=="Copy"); return button end,
        GetName=function() return "StatsCopy" end, GetParent=function() return nil end,
        GetRealRect=function() return {x1=0,y1=0,x2=1920,y2=1080} end
    }
    userMods = {
        ToWString=function(s) return s end,
        SendSelfChatMessage=function(s) f.messages[#f.messages+1]=s end,
        GetGlobalConfigSection=function(name) return f.config[name] end,
        SetGlobalConfigSection=function(name,value) f.config[name]=value end
    }
    common = {IsEqualStats = function(a,b) return a==b end,
        GetAddonName=function() return "StatsCopy" end,
        GetLocalDateTime=function() return f.now end,
        GetMsFromDateTime=function(v) return v end,
        GetPosConverterParams=function() return {realSizeX=1920,realSizeY=1080,fullVirtualSizeX=1920,fullVirtualSizeY=1080} end,
        SetCursor=function() end,
        SendUserModsEvent=function(event,params) assert(event=="AOPANEL_SEND_ADDON"); f.sent[#f.sent+1]=params end,
        GetAddonMainForm=function(name) if name==loadedPanel then return f.form end end,
        GetAddonInfo=function(name) return name==loadedPanel and {state=ADDON_STATE_LOADED} or nil end,
        RegisterReactionHandler=function(fn,event) assert(not f.reactions[event]); f.reactions[event]=fn end,
        RegisterEventHandler=function(fn,event) assert(not f.events[event]); f.events[event]=fn end,
        UnRegisterEventHandler=function(fn,event) assert(f.events[event]==fn); f.events[event]=nil end
    }
    avatar = {IsExist=function() return true end, GetId=function() return 1 end,
        GetTarget=function() return f.target end, IsInspectAllowed=function() return f.allowed end,
        StartInspect=function(id) f.inspect = id end,
        GetInspectInfo=function() return {playerId=f.inspect} end,
        UseItemOnItemAndTakeActions=function(src,dst) f.requests[#f.requests+1]={src,dst} end}
    object = {IsInCombat=function() return f.combat end}
    unit = {IsPlayer=function(id) return id==2 end,
        GetEquipmentItemIds=function(id) return id==1 and f.mine or f.theirs end}
    containerLib = {GetItems=function() return f.inventory end}
    -- Use the literal names from the runtime source so the test also checks cp1251 output.
    local file=assert(io.open(source:gsub("Main.lua$", "Engine.lua"),"rb")); local text=file:read("*a"); file:close()
    local literals={}
    for name in text:gmatch('"([^"\n]+)"') do
        if name:find(" ") and not name:find("[A-Za-z]") then literals[#literals+1]=name end
    end
    f.names[300], f.names[301] = literals[1], literals[4]
    itemLib = {GetBonus=function(id) return f.stats[id] end,
        GetItemInfo=function(id) return {name=f.names[id]} end,
        IsUseOnItemAndTakeActions=function() return true end,
        CanUseOnItem=function() return true end,
        GetBindingInfo=function() return {isBound=true} end}
    for _,name in ipairs({"LibDnD", "Util", "Engine", "UI", "Main"}) do
        dofile(source:gsub("Main.lua$", name..".lua"))
    end
    f.click = f.reactions.COPY_TARGET_STATS
    f.tick = function() f.now=f.now+1000; f.events.EVENT_SECOND_TIMER() end
    f.pick = function() f.events.EVENT_DND_PICK_ATTEMPT({srcId=10,posX=f.position.posX,posY=f.position.posY,kbFlags=0}) end
    f.move = function(x,y) f.events.EVENT_DND_DRAG_TO({posX=x,posY=y}) end
    f.drop = function() f.events.EVENT_DND_DROP_ATTEMPT({}) end
    return f
end
local function test(name, fn)
    fn(fixture()); passes=passes+1; print("PASS "..name)
end
test("copies assignments sequentially ignoring numerical values", function(f)
    f.click(); f.tick(); assert(#f.requests==1 and f.requests[1][1]==300 and f.requests[1][2]==100)
    f.tick(); assert(#f.requests==1)
    f.stats[100]=f.makeStats(2,3,5); f.tick(); assert(#f.requests==2 and f.requests[2][1]==301)
    f.stats[100]=f.makeStats(2,4,5); f.tick(); f.tick(); assert(#f.requests==2)
end)
test("equal assignments with different totals require no items", function(f)
    f.stats[100]=f.makeStats(2,4,1); f.inventory={}; f.click(); f.tick(); assert(#f.requests==0)
end)
test("missing target", function(f) f.target=nil; f.click(); f.tick(); assert(#f.requests==0) end)
test("inspection prohibited", function(f) f.allowed=false; f.click(); f.tick(); assert(#f.requests==0) end)
test("missing own slot prevents all changes", function(f) f.mine={}; f.click(); f.tick(); assert(#f.requests==0) end)
test("missing defence insignia prevents partial start", function(f) f.inventory[4]=nil; f.click(); f.tick(); assert(#f.requests==0) end)
test("ambiguous assignments prevent all changes", function(f)
    table.insert(f.stats[200].specStats,{id=9,type=0,value=1}); f.click(); f.tick(); assert(#f.requests==0)
end)
test("target change stops queue", function(f)
    f.click(); f.tick(); f.target=3; f.stats[100]=f.makeStats(2,3); f.tick(); assert(#f.requests==1)
end)
test("combat stops queue", function(f)
    f.click(); f.tick(); f.combat=true; f.stats[100]=f.makeStats(2,3); f.tick(); assert(#f.requests==1)
end)
test("equipment swap stops before reading stale item", function(f)
    f.click(); f.tick(); f.mine[0]=999; f.stats[100]=nil; f.tick(); assert(#f.requests==1)
end)
test("timeout never resends an unconfirmed request", function(f)
    f.click(); for i=1,30 do f.tick() end; assert(#f.requests==1)
end)
test("cancel and immediate restart do not duplicate pending request", function(f)
    f.click(); f.tick(); f.click(); f.click(); f.tick(); assert(#f.requests==1)
end)
test("ten attempt bound", function(f)
    f.click(); f.tick()
    for i=1,20 do f.stats[100]=f.makeStats(i%2==0 and 1 or 8,3); f.tick() end
    assert(#f.requests==10)
end)
test("sparse equipment slot numbering", function(f)
    f.mine={[17]=100}; f.theirs={[17]=200}; f.click(); f.tick(); assert(#f.requests==1)
end)
test("compact standalone button and hidden idle status", function(f)
    assert(f.label=="SC" and f.buttonVisible and not f.statusVisible and #f.sent==0)
end)
for _, name in ipairs({"UserAddon/AOPanel", "UserAddon/AOPanelMod", "UserAddon/AOPanelModFetish"}) do
    test("panel already loaded: "..name, function()
        local f=fixture(name)
        if name=="UserAddon/AOPanelModFetish" then
            assert(f.buttonVisible)
            f.form={GetChildUnchecked=function() return {GetChildUnchecked=function() return f.slot end} end}
            f.tick()
            assert(f.buttonVisible)
            local function create(id)
                f.slot={visible=true, refs=0, IsValid=function(w) return not w.dead end,
                    GetInstanceId=function() return id end, IsVisible=function(w) return w.visible end,
                    SetOnShowNotification=function(w,on) w.refs=w.refs+(on and 1 or -1) end}
                f.tick()
                assert(not f.buttonVisible and not f.dragEnabled and f.slot.refs==1)
            end
            create(1)
            f.slot.visible=false
            f.events.EVENT_WIDGET_SHOW_CHANGED({widget=f.slot})
            assert(f.buttonVisible and f.dragEnabled)
            f.slot.dead=true
            create(2)
            f.events.AOPANEL_START({})
            assert(f.slot.refs==1 and #f.sent==2)
            f.events.EVENT_ADDON_LOAD_STATE_CHANGED({name=name,state=ADDON_STATE_UNLOADING})
            assert(f.buttonVisible and f.dragEnabled and f.slot.refs==0)
            return
        end
        assert(not f.buttonVisible and #f.sent==1)
        local p=f.sent[1]; assert(p.sysName=="StatsCopy" and p.param.header.val=="SC" and p.param.size==32)
    end)
    test("late panel, restart and unload: "..name, function(f)
        f.events.EVENT_ADDON_LOAD_STATE_CHANGED({name=name,state=ADDON_STATE_LOADED})
        assert(not f.buttonVisible and #f.sent==1)
        f.events.AOPANEL_START({}); assert(#f.sent==2)
        f.events.EVENT_ADDON_LOAD_STATE_CHANGED({name=name,state=ADDON_STATE_RELOADING})
        assert(f.buttonVisible)
        f.events.AOPANEL_START({}); assert(not f.buttonVisible and #f.sent==3)
        f.events.EVENT_ADDON_LOAD_STATE_CHANGED({name=name,state=ADDON_STATE_NOT_LOADED})
        assert(f.buttonVisible)
    end)
end
test("panel click filters sender and starts/stops same queue", function(f)
    f.events.AOPANEL_START({})
    f.events.AOPANEL_BUTTON_LEFT_CLICK({sender="AnotherAddon"}); f.tick(); assert(#f.requests==0)
    f.events.AOPANEL_BUTTON_LEFT_CLICK({sender="StatsCopy"}); f.tick(); assert(#f.requests==1)
    f.events.AOPANEL_BUTTON_LEFT_CLICK({sender="StatsCopy"}); f.tick(); assert(#f.requests==1 and f.label=="SC")
end)
test("event confirmation proceeds without timer and without progress spam", function(f)
    f.click(); assert(#f.requests==1 and #f.messages==1)
    f.stats[100]=f.makeStats(2,3)
    f.events.EVENT_GAME_ITEM_CHANGED({itemId=100})
    assert(#f.requests==2 and #f.messages==1)
    f.events.EVENT_GAME_ITEM_CHANGED({itemId=100})
    assert(#f.requests==2)
    f.stats[100]=f.makeStats(2,4)
    f.events.EVENT_GAME_ITEM_CHANGED({itemId=100})
    assert(#f.requests==2 and #f.messages==2)
end)
test("unrelated item and stale notifications do not advance", function(f)
    f.click()
    f.events.EVENT_GAME_ITEM_CHANGED({itemId=301})
    f.events.EVENT_GAME_ITEM_CHANGED({itemId=100})
    assert(#f.requests==1)
end)
test("equipment notification confirms stat without timer", function(f)
    f.click(); f.stats[100]=f.makeStats(2,3)
    f.events.EVENT_UNIT_EQUIPMENT_CHANGED({unitId=1,slotType=ITEM_CONT_EQUIPMENT})
    assert(#f.requests==2)
end)
test("delayed inspection starts through event", function(f)
    avatar.StartInspect=function() end
    f.click(); assert(#f.requests==0)
    f.inspect=2; f.events.EVENT_INSPECT_STARTED({}); assert(#f.requests==1)
end)
test("local chat feedback", function(f)
    f.target=nil; f.click(); assert(#f.messages==1)
end)
test("real DnD moves and persists without copying", function(f)
    assert(f.registered)
    f.pick(); f.move(400,500); f.click(); assert(#f.requests==0)
    f.drop(); f.click(); assert(#f.requests==0)
    assert(f.position.posX==400 and f.position.posY==500)
    local saved=f.config.StatsCopy["DnD:StatsCopy.Copy"]
    assert(saved.posX==400 and saved.posY==500)
    local restored=fixture(nil,f.config)
    assert(restored.position.posX==400 and restored.position.posY==500)
end)
test("real DnD cancelled move restores position", function(f)
    f.pick(); f.move(400,500); f.events.EVENT_DND_DRAG_CANCELLED({})
    assert(f.position.posX==30 and f.position.posY==220 and not f.config.StatsCopy)
    f.click(); assert(#f.requests==0)
end)
test("ordinary click after drag works once for both phases", function(f)
    f.pick(); f.move(400,500); f.drop()
    f.click({active=true}); f.click({active=false}); assert(#f.requests==0)
    f.now=f.now+300
    f.click({active=true}); f.click({active=false}); assert(#f.requests==1)
end)
test("real DnD clamps button to screen", function(f)
    f.pick(); f.move(-100,2000); f.drop()
    assert(f.position.posX==0 and f.position.posY==1048)
end)
test("AOPanel disables standalone dragging and restores saved position", function(f)
    f.pick(); f.move(400,500); f.drop()
    f.events.AOPANEL_START({}); assert(not f.dragEnabled and not f.buttonVisible)
    f.events.EVENT_ADDON_LOAD_STATE_CHANGED({name="UserAddon/AOPanel",state=ADDON_STATE_NOT_LOADED})
    assert(f.dragEnabled and f.buttonVisible and f.position.posX==400)
end)
test("panel appearing during drag cancels pending move", function(f)
    f.pick(); f.move(400,500); f.events.AOPANEL_START({})
    assert(not DnD.IsDragging() and f.position.posX==30 and #f.requests==0)
end)
print(passes.." tests passed")
