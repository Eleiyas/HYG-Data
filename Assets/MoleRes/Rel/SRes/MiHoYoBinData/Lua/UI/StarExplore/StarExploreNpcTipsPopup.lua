local M = G.Class("StarExploreNpcTipsPopup", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExplore/NpcTipsConfirmPopup"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self._txt_title = UIUtil.find_text(self.trans, "Popup_Common_M_Icon/ani_panel/content/margin/title_node/txt_title")
  self._coin_item_objs = {
    self._obj_coin_item1,
    self._obj_coin_item2
  }
  self._coin_views = {}
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self._no_callback = data.no_callback
  self._yes_callback = data.yes_callback
  if not is_null(self._txt_title) then
    UIUtil.set_text(self._txt_title, string.is_valid(data.title) and data.title or UIUtil.get_text_by_id("Common_Information_Tip"))
  end
  if data.yes_text then
    UIUtil.set_text(self._txt_btn_yes or self._btn_yes, data.yes_text)
  end
  if data.no_text then
    UIUtil.set_text(self._txt_btn_no or self._btn_no, data.no_text)
  end
  if data.btn_close == false or data.show_close_btn == false then
    UIUtil.set_active(self._btn_close, false)
  else
    UIUtil.set_active(self._btn_close, true)
  end
  self:bind_callback(self._btn_no, function()
    self:close_self()
    if self._no_callback then
      self._no_callback()
    end
  end)
  self:bind_callback(self._btn_yes, function()
    self:close_self()
    if self._yes_callback then
      self._yes_callback()
    end
  end)
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_bg, function()
    self:close_self()
  end)
  local npc_head = data.npc_head or data.icon
  if npc_head then
    UIUtil.set_active(self._img_npc, true)
    UIUtil.set_image(self._img_npc, npc_head, self:get_load_proxy())
  else
    UIUtil.set_active(self._img_npc, false)
  end
  local info = data.info or data.content
  if info then
    UIUtil.set_active(self._trans_info2, false)
    UIUtil.set_text(self._txt_info1, info)
  else
    UIUtil.set_active(self._trans_info2, true)
    if data.info1 then
      UIUtil.set_text(self._txt_info1, data.info1)
    end
    if data.info2 then
      UIUtil.set_text(self._txt_info2, data.info2)
    end
  end
  self:_refresh_coin_items(data)
end

function M:_refresh_coin_items(data)
  local ids = data.coin_ids
  if type(ids) == "number" then
    ids = {ids}
  elseif type(ids) ~= "table" then
    ids = {}
  end
  for i = 1, #self._coin_item_objs do
    local obj = self._coin_item_objs[i]
    if not is_null(obj) then
      local id = ids[i]
      local show = type(id) == "number" and 0 < id
      UIUtil.set_active(obj, show)
      if show then
        local view = self._coin_views[i]
        if view == nil then
          self._coin_views[i] = self:add_panel(coin_item_view_cls, obj, {
            coin_id = id,
            auto_update = true,
            show_detail = false
          })
        else
          view:set_coin_id(id)
        end
      end
    end
  end
end

return M
