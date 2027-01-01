local M = G.Class("AvatarPage", G.UIWindow)
local base = G.UIWindow
local SELECT_STATE = {
  selectable = 0,
  locked = 1,
  applied = 2
}
local DEFAULT_AVATAR_ID = 1
local TEXT_ID_AVATAR_SOURCE = "PLAYER_HEAD_SOURCE"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Avatar/AvatarPage"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._avatar_item_cls = "UI/Avatar/AvatarItem"
  self._avatar_item_pool = {
    pool = {},
    active = {}
  }
  self._select_id = -1
  UIUtil.set_text_by_id(self._txt_avatar_source, TEXT_ID_AVATAR_SOURCE)
end

function M:on_enable()
  base.on_enable(self)
  self._select_id = self:_get_applied_avatar_id()
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnUpdatePlayerInfo, function()
    self:_refresh_item_states()
    self:_refresh_detail()
  end)
  self:add_evt_listener(EventID.LuaOnPlayerAvatarNewUnlocked, function()
    self:_refresh_ui()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:close_self()
  lua_event_module:send_event(lua_event_module.event_type.on_player_avatar_change)
  base.close_self(self)
end

function M:_add_btn_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg, true)
  self:bind_callback(self._btn_confirm, function()
    if self:_get_select_state(self._select_id) ~= SELECT_STATE.selectable then
      return
    end
    UIUtil.show_tips_by_text_id("Change_head_portrait")
    CsSocialModuleUtil.PlayerUpdateAvatarReq(self._select_id)
  end)
end

function M:_refresh_ui()
  self._id_to_tog = {}
  self._id_to_item = {}
  self._avatar_cfg_tbl = ExcelDataUtil.get_table(typeof(BPlayerHeadCfg)) or {}
  local visible_cfgs = self:_get_visible_avatar_cfgs()
  local applied_id = self:_get_applied_avatar_id()
  galactic_bazaar_module:generate_and_refreshitems(self, self._avatar_item_pool, visible_cfgs, self._trans_item, self._trans_content, self._avatar_item_cls, function(item, data)
    item:set_data(data, data.id == applied_id)
    self._id_to_item[data.id] = item
    local tog = item:get_toggle()
    self._id_to_tog[data.id] = tog
    self:bind_callback(tog, function(is_on)
      if is_on then
        self:_set_avatar(data.id)
      end
    end)
  end)
  if self._id_to_tog[self._select_id] == nil then
    self._select_id = visible_cfgs[1] and visible_cfgs[1].id or DEFAULT_AVATAR_ID
  end
  local tog = self._id_to_tog[self._select_id]
  if tog == nil then
    return
  end
  if tog.isOn then
    self:_refresh_detail()
  else
    tog.isOn = true
  end
end

function M:_set_avatar(id)
  self._select_id = id
  self:_refresh_detail()
end

function M:_refresh_detail()
  local cfg = self._avatar_cfg_tbl and self._avatar_cfg_tbl[self._select_id]
  if cfg == nil then
    return
  end
  if string.is_valid(cfg.respath) then
    UIUtil.set_image(self._img_avatar, cfg.respath, self:get_load_proxy())
    UIUtil.set_image(self._img_cur_avatar, cfg.respath, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_avatar_name, cfg.playertitlename or "")
  UIUtil.set_text(self._txt_avatar_info, cfg.playertitledes or "")
  self._cur_select_state:SetState(self:_get_select_state(cfg.id))
end

function M:_refresh_item_states()
  local applied_id = self:_get_applied_avatar_id()
  for id, item in pairs(self._id_to_item) do
    item:refresh_state(id == applied_id)
  end
end

function M:_get_visible_avatar_cfgs()
  local list = {}
  local unlocked = {}
  for _, cfg in pairs(self._avatar_cfg_tbl) do
    local is_unlock = CsSocialModuleUtil.IsUnlockAvatarId(cfg.id)
    if is_unlock or cfg.showiflock == 1 then
      table.insert(list, cfg)
      unlocked[cfg.id] = is_unlock
    end
  end
  table.sort(list, function(a, b)
    if unlocked[a.id] ~= unlocked[b.id] then
      return unlocked[a.id]
    end
    return a.id < b.id
  end)
  return list
end

function M:_get_applied_avatar_id()
  local server_data = player_module:get_player_data().playerServerData
  local id = server_data and server_data.AvatarID or 0
  if id == 0 then
    return DEFAULT_AVATAR_ID
  end
  return id
end

function M:_get_select_state(id)
  if id == self:_get_applied_avatar_id() then
    return SELECT_STATE.applied
  end
  if not CsSocialModuleUtil.IsUnlockAvatarId(id) then
    return SELECT_STATE.locked
  end
  return SELECT_STATE.selectable
end

return M
