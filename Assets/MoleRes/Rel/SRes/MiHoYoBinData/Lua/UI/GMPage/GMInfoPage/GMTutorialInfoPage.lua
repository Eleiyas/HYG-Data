local M = G.Class("GMTutorialInfoPage", G.UIWindow)
local base = G.UIWindow
local max_page_enable_list = 5
local item_cls = "UI/GMPage/GMInfoPage/GMInfoItem"

local function internal_pack(self, func, ...)
  assert(self == nil or type(self) == "table")
  assert(func ~= nil and type(func) == "function")
  return function(...)
    return func(self, ...)
  end
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GM/GMInfoPage"
  self.config.type = EUIType.Top
  self._is_close = false
  self._tick_timer = 0
  self.items = {}
  self.item_cache = {}
  self._page_enable_list = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  local item = self:add_panel(item_cls, self._info_item_obj)
  table.insert(self.item_cache, item)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  UIUtil.set_active(self._tip_root, true)
  UIUtil.set_active(self._tip_root2, true)
  CsCoroutineManagerUtil.Invoke(3, function()
    if self.is_active then
      UIUtil.set_active(self._tip_root, false)
      UIUtil.set_active(self._tip_root2, false)
    end
  end)
  self:_add_item("跳过教程的开关", internal_pack(self, M._get_skip_tutorial_switch_state), false)
  self:_add_item("当前触发的教程", internal_pack(self, M._get_current_tutorial_id), true)
  self:_add_item("当前激活的教程", internal_pack(self, M._get_current_active_tutorial_id), false)
  self:_add_item("当前被过滤的教程", internal_pack(self, M._get_current_filter_tutorial_id), false)
  self:_add_item("当前服务器记录的教程", internal_pack(self, M._get_current_saved_tutorial_id), false)
  self:_add_item("界面打开的埋点触发", internal_pack(self, M._get_page_enable_tracking), false)
end

function M:on_disable()
  base.on_disable(self)
  for i, v in ipairs(self.items) do
    table.insert(self.item_cache, v)
    v:set_active(false)
  end
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  base.update(self, deltaTime)
  self:rebuild_layout()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_page_enable, function(page_name, hash_id)
    table.insert(self._page_enable_list, page_name .. "(" .. tostring(hash_id) .. ")")
    if #self._page_enable_list > max_page_enable_list then
      table.remove(self._page_enable_list, 1)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._close_btn, function()
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_add_item(title, get_text_func, refresh_per_frame)
  local item = self:_get_item()
  if item then
    item:init_data(title, get_text_func, refresh_per_frame)
    item:set_active(true)
    table.insert(self.items, item)
  end
end

function M:_get_item()
  if self.item_cache and #self.item_cache > 0 then
    local item = self.item_cache[1]
    table.remove(self.item_cache, 1)
    return item
  end
  local obj = UIUtil.load_prefab_set_parent(self._info_item_obj, self._gm_info_root_trans)
  local item = self:add_panel(item_cls, obj)
  return item
end

function M:_get_skip_tutorial_switch_state()
  return "开关状态：" .. tostring(CsGameManagerUtil.skipTutorial)
end

function M:_get_current_tutorial_id()
  if not CsTutorialManagerUtil.isTutorialRunning then
    return "当前触发的教程：无"
  end
  local tutorial_id = CsTutorialManagerUtil.currentTutorialId
  if self._cached_tutorial_id ~= tutorial_id then
    self._cached_tutorial_id = tutorial_id
    self._cached_tutorial_display = CsTutorialManagerUtil.GetTutorialDisplayName(tutorial_id)
  end
  local node_index = CsTutorialManagerUtil.currentRunNodeIndex
  return "当前触发的教程：" .. self._cached_tutorial_display .. "  节点:" .. tostring(node_index)
end

function M:_get_current_active_tutorial_id()
  local all_active_tutorials = CsTutorialManagerUtil.activeTutorialDic
  local ids_str = ""
  if all_active_tutorials then
    for i, val in pairs(all_active_tutorials) do
      ids_str = ids_str .. "|" .. val.id
    end
  end
  return "当前激活的教程：" .. ids_str
end

function M:_get_current_filter_tutorial_id()
  local all_filter_tutorial = CsTutorialManagerUtil.filterTutorialDic
  local ids_str = ""
  if all_filter_tutorial then
    for i, val in pairs(all_filter_tutorial) do
      ids_str = ids_str .. "|" .. val.id
    end
  end
  return "当前被过滤的教程：" .. ids_str
end

function M:_get_current_saved_tutorial_id()
  if self.saved_ids == nil then
    self.saved_ids = {}
  end
  table.clear(self.saved_ids)
  local tutorialData = CsTutorialModuleUtil.tutorialData
  if tutorialData then
    local enumerator = tutorialData.tutorialSaveData:GetEnumerator()
    while enumerator:MoveNext() do
      table.insert(self.saved_ids, enumerator.Current)
    end
    enumerator:Dispose()
  end
  local str = ""
  for i, v in ipairs(self.saved_ids) do
    str = str .. "" .. tostring(v) .. "|"
  end
  return "当前激活的教程：" .. str
end

function M:_get_page_enable_tracking()
  local str = ""
  for i, v in ipairs(self._page_enable_list) do
    str = str .. tostring(i) .. " " .. v .. "|"
  end
  return str
end

function M:rebuild_layout()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._gm_info_root_trans)
end

return M
