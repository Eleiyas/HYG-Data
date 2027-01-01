local M = G.Class("MuseumChooseLivingthingDialog", G.UIWindow)
local base = G.UIWindow
local option_item_class = "UI/Museum/MuseumChooseLivingthingItem"
local codex_info_page_class = "UI/Codex/ComplexDetailPage/ComplexCodexInfoPage"
local info_unlock_tip_class = "UI/Museum/MuseumCodexInfoPageTipDialog"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Museum/UI_Museum_ChooseLivingthingDialog"
  self.config.type = EUIType.Dialog
  self._items = {}
  self._session_token = 0
  self._unlock_token = 0
  self._selected_creature_id = nil
  self._is_unlocking = false
end

function M:on_create()
  base.on_create(self)
  self._trans_option_parent = self._obj_option_item.transform.parent
  UIUtil.set_active(self._obj_option_item, false)
  self:bind_callback(self._btn_unlock, function()
    self:_on_btn_unlock()
  end)
end

function M:on_enable()
  base.on_enable(self)
  self:_set_selected(nil)
  self:_send_get_info()
end

function M:on_disable()
  base.on_disable(self)
  self._session_token = self._session_token + 1
end

function M:on_close()
  base.on_close(self)
  self._unlock_token = self._unlock_token + 1
  self._is_unlocking = false
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.close_cb then
    local close_cb = extra_data.close_cb
    extra_data.close_cb = nil
    close_cb()
  end
end

function M:_refresh_options(creature_ids)
  for i, creature_id in ipairs(creature_ids) do
    local item = self:_get_or_create_item(i)
    item:refresh({
      creature_id = creature_id,
      on_click = function(clicked_id)
        self:_set_selected(clicked_id)
      end
    })
  end
  for i = #creature_ids + 1, #self._items do
    UIUtil.set_active(self._items[i].trans, false)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_option_parent)
end

function M:_get_or_create_item(index)
  local item = self._items[index]
  if item == nil then
    local go = UIUtil.load_prefab_set_parent(self._obj_option_item, self._trans_option_parent)
    item = self:add_panel(option_item_class, go.transform)
    self._items[index] = item
  end
  UIUtil.set_active(item.trans, true)
  item.trans:SetAsLastSibling()
  return item
end

function M:_set_selected(creature_id)
  self._selected_creature_id = creature_id
  local has_selected = creature_id ~= nil
  for _, item in ipairs(self._items) do
    item:set_select(has_selected and item:get_creature_id() == creature_id)
  end
  UIUtil.set_active(self._trans_txt_choose, not has_selected)
  UIUtil.set_active(self._trans_btn_unlock, has_selected)
end

function M:_send_get_info()
  self._session_token = self._session_token + 1
  local token = self._session_token
  NetHandlerIns.net_handler:Send(CS.Proto.GalleryRiddleGetInfoReq(), function(rsp)
    if token ~= self._session_token then
      return
    end
    if is_null(rsp) or rsp.Retcode ~= 0 or is_null(rsp.Info) then
      return
    end
    local creature_ids = {}
    for _, creature_id in ipairs(list_to_table(rsp.Info.RewardCreatureIdList)) do
      table.insert(creature_ids, creature_id)
    end
    if #creature_ids == 0 then
      self:close_self()
      return
    end
    self:_refresh_options(creature_ids)
  end, typeof(CS.Proto.GalleryRiddleGetInfoRsp), false)
end

function M:_open_codex_info_page(creature_id)
  if creature_id == nil or creature_id == 0 then
    return
  end
  if is_null(codex_module:get_data_by_id(creature_id)) then
    return
  end
  UIManagerInstance:open(codex_info_page_class, {
    item_id = creature_id,
    enter_type = codex_module.codex_page_enter_type.codex_hud_tip,
    navigation_item_ids = {creature_id}
  })
  UIManagerInstance:open(info_unlock_tip_class)
end

function M:_on_btn_unlock()
  if self._selected_creature_id == nil or self._is_unlocking then
    return
  end
  self._is_unlocking = true
  local token = self._unlock_token
  local request_creature_id = self._selected_creature_id
  local req = CS.Proto.GalleryRiddleSelectUnlockReq()
  req.CreatureId = request_creature_id
  NetHandlerIns.net_handler:Send(req, function(rsp)
    if token ~= self._unlock_token then
      return
    end
    self._is_unlocking = false
    if is_null(rsp) or rsp.Retcode ~= 0 then
      return
    end
    local creature_id = rsp.CreatureId
    if creature_id == nil or creature_id == 0 then
      creature_id = request_creature_id
    end
    self:close_self()
    self:_open_codex_info_page(creature_id)
  end, typeof(CS.Proto.GalleryRiddleSelectUnlockRsp), false)
end

return M
