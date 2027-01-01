local M = G.Class("RecipeGroupPage", G.UIWindow)
local base = G.UIWindow
local diy_recipe_item_cls_name = "UI/Recipe/DIYRecipeItem"
local group_obtain_tips_panel = "UI/Recipe/RecipeObtainTipsPanel"
local recipe_group_item_cls_name = "UI/Recipe/RecipeGroupItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/RecipeGroupPageTest"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self._is_close = false
  self._is_recipe_item_click_locked = false
  self._is_change = false
  self._all_recipe_items = nil
  self._cur_recipe_cls = nil
  self._all_ids = nil
  self._group_id = 0
  self._obj_bg = nil
  self._all_recipe_group = nil
  self._sort_group_id = nil
  self._all_group_item = nil
  self._cur_group_item = nil
  self._cur_group_id = nil
  self._obtain_tips_panel = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_recipe_item_click_locked = false
  recipe_module:_init_all_recipe_data()
  self._is_close = false
  self._cur_group_item = nil
  self:_refresh_group()
  
  function self._expend_anim_func()
    if self._first_group_item ~= nil then
      self._first_group_item:set_select(true)
    end
  end
  
  if self._first_group_item ~= nil then
    self._first_group_item:set_select(false)
    self:_on_btn_group_click(self._first_group_item, true)
  end
  self._curve_scroller:SetAudioInfo(true, UEvent.DIYHandbookGroup_CardSlide, WType.RTPC.RTPC_UI_DIYHandbook_CardFlipSpeed, WType.RTPC.RTPC_UI_DIYHandbook_CardFlipDirection)
end

function M:on_disable()
  base.on_disable(self)
  if self._first_group_item ~= nil then
    self:_on_btn_group_click(self._first_group_item, true)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_fun(ActionType.Act.DPad_Left, M._on_curve_horizontal_release, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.DPad_Right, M._on_curve_horizontal_release, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.LeftStickLeft, M._on_curve_horizontal_release, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.LeftStickRight, M._on_curve_horizontal_release, ActionType.EType.ButtonReleased)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_recipe_show, "SwitchRecipe", {type = "handbook"})
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_refresh_recipe()
  self:_refresh_recipe_data()
  self:_refresh_recipe_ui()
end

function M:_refresh_recipe_data()
  self._all_ids = {}
  local datas = recipe_module:get_recipe_cfg_ids_by_group_id(self._group_id)
  for i, v in ipairs(datas) do
    self._all_ids[i] = v
  end
end

function M:_refresh_recipe_ui()
  local cfg = recipe_module:get_group_cfg_by_id(self._group_id)
  if self._is_change then
    if not is_null(self._obj_bg) then
      UIUtil.destroy_go(self._obj_bg)
    end
    self:load_prefab_async(cfg.bgpath, function(obj)
      self._obj_bg = obj
      UIUtil.reset_trans_pos(obj.transform)
      UIUtil.set_text(self._txt_title, cfg.name)
      self:_refresh_recipe_grid_scroller()
    end, self._trans_bg, true)
  else
    self:_refresh_recipe_grid_scroller()
  end
end

function M:_refresh_recipe_grid_scroller()
  if self._all_recipe_items == nil then
    self._all_recipe_items = {}
  end
  self._curve_scroller:Init(pack(self, M._refresh_recipe_item), #self._all_ids)
  if self._expend_anim_func ~= nil then
    self._expend_anim_func()
    self._expend_anim_func = nil
  end
end

function M:_refresh_recipe_item(trans, index)
  index = index + 1
  local trans_id = trans:GetInstanceID()
  local recipe_id = self._all_ids[index]
  local cls = self._all_recipe_items[trans_id]
  if cls == nil then
    self._all_recipe_items[trans_id] = {
      is_loading = true,
      recipe_id = recipe_id,
      index = index
    }
    self:load_prefab_async(item_module.item_prefab_path.path_recipe, function(obj)
      local extra_data = {}
      extra_data.on_recipe_item_click = pack(self, M._on_recipe_item_click)
      obj.transform:SetRotation(0, 0, 0)
      cls = self:add_panel(diy_recipe_item_cls_name, obj, extra_data)
      cls:set_data(self._all_recipe_items[trans_id].recipe_id)
      self._all_recipe_items[trans_id] = cls
    end, trans, true)
  elseif cls.is_loading then
    cls.recipe_id = recipe_id
    cls.index = index
  else
    cls:set_data(recipe_id)
  end
end

function M:_play_audio(direction, speed)
  AudioManagerIns:post_event_by_cfg(UEvent.DIYHandbookGroup_CardSlide, self._obj_content, nil, function(asset)
    if asset then
      local playing_id = asset.playingID
      if playing_id ~= nil then
        AudioManagerIns:set_rtpc(WType.RTPC.RTPC_UI_DIYHandbook_CardFlipDirection, direction, playing_id)
        AudioManagerIns:set_rtpc(WType.RTPC.RTPC_UI_DIYHandbook_CardFlipSpeed, speed, playing_id)
      end
    end
  end)
end

function M:_on_recipe_item_click(cls)
  if self._is_recipe_item_click_locked then
    return
  end
  if not (cls and cls.recipe_id) or cls.recipe_id <= 0 then
    Logger.LogError("RecipeGroupPage:_on_recipe_item_click cls invalid or recipe_id<=0")
    return
  end
  self._is_recipe_item_click_locked = true
  local click_recipe_id = cls.recipe_id
  local show_ids = {}
  for i, v in ipairs(self._all_ids) do
    if recipe_module:get_recipe_data_by_id(v) ~= nil then
      table.insert(show_ids, v)
    end
  end
  self._cur_recipe_cls = cls
  recipe_module:open_diy_recipe_info_page(click_recipe_id, show_ids, self)
end

function M:_refresh_group()
  self:_refresh_group_data()
  self:_refresh_group_ui()
end

function M:_refresh_group_data()
  self._sort_group_id = {}
  self._all_recipe_group = recipe_module:get_all_has_recipe_group()
  for id, _ in pairs(self._all_recipe_group) do
    table.insert(self._sort_group_id, id)
  end
  table.sort(self._sort_group_id, function(a, b)
    return a < b
  end)
end

function M:_refresh_group_ui()
  if self._all_group_item == nil then
    self._all_group_item = {}
  end
  self:_refresh_group_grid_scroller()
end

function M:_refresh_group_grid_scroller()
  self._group_grid_scroller:Init(pack(self, M._refresh_group_item), #self._sort_group_id)
end

function M:_refresh_group_item(trans, index)
  index = index + 1
  local trans_id = trans:GetInstanceID()
  local group_id = self._sort_group_id[index]
  local cls = self._all_group_item[trans_id]
  if cls == nil then
    local extra_data = {
      on_click = pack(self, M._on_btn_group_click),
      on_tips_click = pack(self, M._on_btn_tips_click)
    }
    cls = self:add_panel(recipe_group_item_cls_name, trans.gameObject, extra_data)
    self._all_group_item[trans_id] = cls
  end
  cls:reset_state()
  cls:set_data(group_id, self._all_recipe_group)
  if index == 1 and self._first_group_item == nil then
    self._first_group_item = cls
    cls:set_select(true)
  end
  if self._cur_group_id ~= nil and cls.id == self._cur_group_id then
    cls:set_select(true)
    self._first_group_item = cls
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    cls:set_tutorial_key(index)
  end)
end

function M:_on_btn_tips_click(cls)
  if is_null(self._obtain_tips_panel) then
    self._obtain_tips_panel = self:add_panel(group_obtain_tips_panel, self._trans_obtain_tips)
  end
  self._obtain_tips_panel:set_active(true)
  self._obtain_tips_panel:set_obtain(cls.id)
end

function M:_on_btn_group_click(cls, is_first)
  if self._cur_group_item ~= nil and self._cur_group_item ~= cls then
    self._cur_group_item:set_btn_state(0)
  end
  if not is_first then
    cls:delete_red_point_record()
  end
  if self._cur_group_item ~= nil then
    self._cur_group_item:set_select(false)
  end
  self._cur_group_item = cls
  self._is_change = self._group_id ~= cls.id
  if self._is_change then
    self:_change_group_bg(self._group_id, cls.id)
  end
  self._group_id = cls.id
  local cur_num = #(self._all_recipe_group[self._group_id] or {})
  local group_cfg = recipe_module:get_group_cfg_by_id(self._group_id)
  local max_num = #(recipe_module:get_recipe_cfg_ids_by_group_id(self._group_id) or {})
  UIUtil.set_text(self._txt_cur_num, tostring(cur_num))
  UIUtil.set_text(self._txt_title, group_cfg.name)
  UIUtil.set_text(self._txt_max_num, string.format("/%s", max_num))
  if self._cur_group_item ~= nil and not is_first then
    self._cur_group_item:set_select(true)
    self._cur_group_id = self._cur_group_item.id
  end
  self:_refresh_recipe()
  if not is_first then
    recipe_module:open_recipe_group_info_page(self._group_id, self._sort_group_id)
  end
end

function M:_change_group_bg(pre_group_id, cur_group_id)
  if self._group_bgs == nil then
    self._group_bgs = {}
  end
  if self._group_bgs[pre_group_id] then
    self._group_bgs[pre_group_id]:set_active(false)
  end
  if self._group_bgs[cur_group_id] then
    self._group_bgs[cur_group_id]:set_active(true)
    return
  end
  local cur_group_cfg = recipe_module:get_group_cfg_by_id(cur_group_id)
  local cur_group_cls = {
    handle = 0,
    is_active = true,
    obj = nil,
    set_active = function(self, is_active)
      self.is_active = is_active
      if self.obj ~= nil then
        UIUtil.set_active(self.obj, self.is_active)
      end
    end
  }
  self._group_bgs[cur_group_id] = cur_group_cls
  CsUIUtil.LoadPrefabAsync(cur_group_cfg.bgpath, function(go, handle)
    cur_group_cls.handle = handle
    cur_group_cls.obj = go
    cur_group_cls:set_active(cur_group_cls.is_active)
  end, self._bg)
end

function M:_get_navi_scroll()
  if self._navi_scroll ~= nil then
    return not is_null(self._navi_scroll) and self._navi_scroll or nil
  end
  if not self._curve_scroller or is_null(self._curve_scroller) then
    return nil
  end
  self._navi_scroll = self._curve_scroller:GetComponent(typeof(UINavigationNormalScroll))
  return not is_null(self._navi_scroll) and self._navi_scroll or nil
end

function M:_on_curve_horizontal_action(action)
  if self._is_close then
    return
  end
  local navi = self:_get_navi_scroll()
  if not navi then
    return
  end
  local is_left = InputManagerIns:is_left(action)
  local is_right = InputManagerIns:is_right(action)
  if not is_left and not is_right then
    return
  end
  local before = navi.curIndex
  if is_left then
    navi:TryMove(NaviDir.Left)
  else
    navi:TryMove(NaviDir.Right)
  end
  if navi.curIndex == before and self._curve_scroller and not is_null(self._curve_scroller) then
    self._curve_scroller:ScrollTo(before)
  end
end

function M:_on_curve_horizontal_release(action)
  if self._is_close then
    return
  end
  if self._curve_scroller and not is_null(self._curve_scroller) then
    self._curve_scroller:ExitOverscrollMode()
  end
end

return M
