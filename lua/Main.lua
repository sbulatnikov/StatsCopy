-- Одна точка запуска; интерфейс передаёт действие в логику копирования.
SC.UI.onClick = SC.Engine.Click
SC.UI.Init()
common.RegisterEventHandler(SC.Engine.Tick, "EVENT_SECOND_TIMER")
common.RegisterEventHandler(SC.Engine.ItemChanged, "EVENT_GAME_ITEM_CHANGED")
common.RegisterEventHandler(SC.Engine.EquipmentChanged, "EVENT_UNIT_EQUIPMENT_CHANGED")
common.RegisterEventHandler(SC.Engine.Capture, "EVENT_INSPECT_STARTED")
