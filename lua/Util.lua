Global("SC", {})
SC.VERSION = "0.1.4"

function SC.Now()
    return common.GetMsFromDateTime(common.GetLocalDateTime())
end

function SC.Notify(text)
    userMods.SendSelfChatMessage(userMods.ToWString("[SC] " .. text), "notice")
end
