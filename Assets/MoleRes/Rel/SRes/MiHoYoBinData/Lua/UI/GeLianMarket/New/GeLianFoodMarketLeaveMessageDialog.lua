local M = G.Class("GeLianFoodMarketLeaveMessageDialog", G.UIWindow)
local base = G.UIWindow
local gelian_market_view_model = require("UI/GeLianMarket/New/GeLianMarketViewModel")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GeLianFoodMarket/GeLianFoodMarketLeaveMessageDialog"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self._types = {}
  self._food_icon_item_cls = {}
  self._message_item_cls = {}
  self._selected_message = ""
  self._selected_message_type = 0
  self._selected_type = ""
  self._message_cfgs = {}
  self._messages = {}
  self._daily_leave_message_cfg = nil
  self._last_selected_cls = nil
end

function M:on_create()
  base.on_create(self)
  self:_init_cfgs()
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
  if self._last_selected_cls then
    self._last_selected_cls.btn_select:SetSelect(false)
    self._last_selected_cls = nil
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_todo, pack(self, M._on_btn_todo))
end

function M:_on_btn_todo()
  if gelian_market_module:try_block_crop_market_with_tip() then
    return
  end
  if self._selected_message == "" then
    return
  end
  if self._daily_leave_message_count >= self._daily_leave_message_cfg.value then
    UIUtil.show_tips_by_text_id("Market_Message_SendFail_Tip")
    return
  end
  CsGeLianMarketModuleUtil.LeaveMessage(player_module:get_player_uid(), self._selected_message_type, self._selected_type, self._selected_message, function(success)
    if success then
      UIUtil.show_tips_by_text_id("Market_Message_SendSuccess_Tip")
      lua_event_module:send_event(lua_event_module.event_type.on_gelian_market_leave_message_success)
      self:close_self()
    end
  end)
  self._selected_message = ""
  self._selected_message_type = nil
  self._btn_todo.interactable = false
end

function M:_init_cfgs()
  self._daily_leave_message_cfg = ExcelDataUtil.get_value(typeof(BCropTradingNumCfg), 5)
end

function M:_refresh_ui()
  local market_cache = gelian_market_view_model.get_market_cache(true)
  self._entries = market_cache.entries or {}
  self._types = {}
  for _, entry in ipairs(self._entries) do
    table.insert(self._types, entry.Tag)
  end
  self:_refresh_food_icons()
  self:_refresh_messages()
  self:_refresh_leave_message_count()
  self._btn_todo.interactable = false
  if #self._food_icon_item_cls > 0 then
    self._food_icon_item_cls[1].tog.isOn = true
  end
end

function M:_refresh_food_icons()
  for i = 1, #self._types do
    local cls = self._food_icon_item_cls[i]
    local entry = self._entries[i]
    if not cls then
      local go = i == 1 and self._trans_food_icon or UIUtil.load_prefab_set_parent(self._trans_food_icon, self._trans_food_choose)
      cls = self:_init_food_icon_cls(go, i)
      self._food_icon_item_cls[i] = cls
    end
    if entry then
      UIUtil.set_active(cls.trans, true)
      item_module:set_item_icon(cls.select_food_icon, entry.DisplayConfigId, nil, nil, self:get_load_proxy())
      item_module:set_item_icon(cls.unselect_food_icon, entry.DisplayConfigId, nil, nil, self:get_load_proxy())
    end
  end
end

function M:_init_food_icon_cls(trans, index)
  local cls = {
    trans = trans,
    select_food_icon = UIUtil.find_image(trans, "Select/Img_FoodIcon"),
    unselect_food_icon = UIUtil.find_image(trans, "UnSelect/Img_FoodIcon"),
    tog = UIUtil.find_toggle_ex(trans, "")
  }
  self:bind_callback(cls.tog, function(is_on)
    self:_on_tog_food_icon(index, is_on)
  end)
  return cls
end

function M:_on_tog_food_icon(index, is_on)
  if not is_on then
    return
  end
  local selected_type = self._types[index]
  self._selected_type = selected_type
  if not selected_type then
    return
  end
  local tag_name = TagUtil.get_tag_name_in_game_by_string(selected_type)
  table.clear(self._messages)
  local message_cfgs = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BMarketMessage)) or {}
  for id, cfg in pairs(message_cfgs) do
    local cls = self._message_item_cls[id]
    if cls then
      local message = string.gsub(cfg.messagecontent, "{cropName}", tag_name)
      message = TextMapTagUtil.HandleTextMapTag(message)
      self._messages[id] = message
      UIUtil.set_text(cls.txt_message, message)
    end
  end
end

function M:_refresh_messages()
  self._message_cfgs = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BMarketMessage)) or {}
  table.clear(self._messages)
  local index = 1
  for id, cfg in pairs(self._message_cfgs) do
    local cls = self._message_item_cls[id]
    if not cls then
      local parent = cfg.messagetype == 0 and self._trans_group2 or self._trans_group1
      local go = UIUtil.load_prefab_set_parent(self._trans_message, parent)
      UIUtil.set_active(go, true)
      cls = self:_init_message_cls(go, id)
      self._message_item_cls[id] = cls
    end
    local tag_name = TagUtil.get_tag_name_in_game_by_string(self._types[1])
    local message = string.gsub(cfg.messagecontent, "{cropName}", tag_name or "")
    message = TextMapTagUtil.HandleTextMapTag(message)
    self._messages[id] = message
    UIUtil.set_text(cls.txt_message, message)
    index = index + 1
  end
end

function M:_refresh_leave_message_count()
  self._daily_leave_message_count = CsGeLianMarketModuleUtil.DailyLeaveMessageCount
  local count_text = math.floor(self._daily_leave_message_count) .. "/" .. math.floor(self._daily_leave_message_cfg.value)
  UIUtil.set_text_by_id(self._txt_message, "Market_Message_Times", count_text)
end

function M:_init_message_cls(trans, i)
  local cls = {
    trans = trans,
    txt_message = UIUtil.find_text(trans, "Txt_Message"),
    btn_select = UIUtil.find_button_ex(trans, nil)
  }
  self:bind_callback(cls.btn_select, function()
    self:_on_message_select(i)
  end)
  self.binder:AddPointerChangeCallback(cls.btn_select, function(is_down)
    if is_down then
      self:_clear_message_button_selected_gameobject(cls)
      return
    end
    self:_reset_message_button_state(cls)
  end)
  return cls
end

function M:_clear_message_button_selected_gameobject(cls)
  if cls == nil or is_null(cls.btn_select) then
    return
  end
  local event_system = CS.UnityEngine.EventSystems.EventSystem.current
  if event_system ~= nil and event_system.currentSelectedGameObject == cls.btn_select.gameObject then
    event_system:SetSelectedGameObject(nil)
  end
end

function M:_reset_message_button_state(cls)
  if cls == nil or is_null(cls.btn_select) then
    return
  end
  if self._last_selected_cls == cls then
    return
  end
  self:_clear_message_button_selected_gameobject(cls)
  cls.btn_select:SetSelect(false)
  cls.btn_select:ResetState()
end

function M:_on_message_select(i)
  if self._last_selected_cls then
    self:_clear_message_button_selected_gameobject(self._last_selected_cls)
    self._last_selected_cls.btn_select:SetSelect(false)
    self._last_selected_cls.btn_select:ResetState()
  end
  self._selected_message = self._messages[i]
  local cfg = self._message_cfgs[i]
  if cfg then
    self._selected_message_type = cfg.messagetype
    self._btn_todo.interactable = true
  end
  local cls = self._message_item_cls[i]
  if cls then
    cls.btn_select:SetSelect(true)
    self._last_selected_cls = cls
  end
end

return M
