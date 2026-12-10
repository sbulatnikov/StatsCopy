local source = assert(arg[1], "compiled package Main.lua path required")
local passes = 0
local function fixture(loadedPanel)
    local f = { events = {}, reactions = {}, requests = {}, target = 2, inspect = false,
        combat = false, allowed = true, mine = {[0] = 100}, theirs = {[0] = 200},
        stats = {}, inventory = {[0] = 300, [4] = 301}, names = {}, sent = {}, messages = {} }
    ADDON_STATE_LOADED, ADDON_STATE_UNLOADING, ADDON_STATE_NOT_LOADED = 1, 2, 3
    ADDON_STATE_NOT_INITED, ADDON_STATE_RELOADING = 4, 5
    ENUM_SpecialStatType_Offence, ENUM_SpecialStatType_Defence = 0, 1
    ITEM_CONT_EQUIPMENT, ITEM_CONT_INVENTORY, DRESS_SLOT_UNDRESSABLE = 1, 2, 50
    local function stats(a, d, value)
        return {specStats = {{id=a, type=0, value=value or 20}, {id=d, type=1, value=value or 20}}}
    end
    f.makeStats = stats
    f.stats[100], f.stats[200] = stats(1,3), stats(2,4,100)
    f.buttonVisible = true
    local button = {SetVal = function(_,_,v) f.label=v end, Show=function(_,v) f.buttonVisible=v end}
    mainForm = {GetChildChecked = function(_,name) assert(name=="Copy"); return button end}
    local chat = {PushFrontText=function(_,message) f.messages[#f.messages+1]=message.text end}
    local chatLog = {GetChildUnchecked=function() return chat end}
    stateMainForm = {GetChildUnchecked=function(_,name) if f.noChat then return nil end; return name=="ChatLog" and chatLog or chat end}
    userMods = {ToWString = function(s)
        -- Register the names the actual source provides, independent of text encoding.
        return s
    end}
    common = {IsEqualStats = function(a,b) return a==b end,
        CreateValuedText = function() return {SetFormat=function() end, SetVal=function(self,_,v) self.text=v end} end,
        SendUserModsEvent = function(event,params) assert(event=="AOPANEL_SEND_ADDON"); f.sent[#f.sent+1]=params end,
        GetAddonInfo = function(name) return name==loadedPanel and {state=ADDON_STATE_LOADED} or nil end,
        RegisterReactionHandler = function(fn,event) assert(not f.reactions[event]); f.reactions[event]=fn end,
        RegisterEventHandler = function(fn,event) assert(not f.events[event]); f.events[event]=fn end}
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
    local file=assert(io.open(source,"rb")); local text=file:read("*a"); file:close()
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
    dofile(source)
    f.click = f.reactions.COPY_TARGET_STATS
    f.tick = f.events.EVENT_SECOND_TIMER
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
test("local chat feedback and missing chat do not affect queue", function(f)
    f.target=nil; f.click(); assert(#f.messages==1)
    f.noChat=true; f.target=2; f.click(); assert(#f.requests==1)
end)
print(passes.." tests passed")
