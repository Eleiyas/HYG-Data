local M = G.Class("MiYouZhuFurnitureEditDetailPanel", G.UIPanel)
local base = G.UIPanel
local order_list_panel_cls = "UI/MiYouZhu/MiYouZhuOrderListPanel"
local FocusMachine = require("UI/UINavigation/FocusMachine")

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._order_list = self:add_panel("UI/MiYouZhu/MiYouZhuOrderRequestPanel", self._trans_order_list_panel, {need_filter = true})
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._tab_required, pack(self, M._on_required_clicked))
  self:bind_callback(self._tab_optional, pack(self, M._on_optional_clicked))
  self:bind_callback(self._btn_info, pack(self, M._on_tip_clicked))
end

function M:_on_required_clicked(is_on)
  if is_on then
    self._show_optional = false
    self._order_list:save_scroll_pos(false)
    self._order_list:refresh(self._order_data, false)
  end
end

function M:_on_optional_clicked(is_on)
  if is_on then
    self._show_optional = true
    self._order_list:save_scroll_pos(true)
    self._order_list:refresh(self._order_data, true)
  end
end

function M:_on_tip_clicked()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(4, 9, 1)
end

function M:refresh(order_data)
  if not order_data then
    return
  end
  self._order_data = order_data
  local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order_data.OrderCfgId)
  if not quest_cfg then
    return
  end
  if quest_cfg.npcid then
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), quest_cfg.npcid)
    if npc_cfg then
      if self._img_icon_npc then
        UIUtil.set_image(self._img_icon_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
      end
      if self._img_icon_npc_expand then
        UIUtil.set_image(self._img_icon_npc_expand, npc_cfg.iconnamesmall, self:get_load_proxy())
      end
    end
  end
  if quest_cfg.name then
    UIUtil.set_text(self._txt_title, quest_cfg.name)
  end
  UIUtil.set_toggle_ison(self._tab_required, not self._show_optional)
  self._order_list:refresh(order_data, self._show_optional)
  local favor_tag = ""
  local criteria_cfgs = npc_house_order_module:get_house_order_score_criteria_list(order_data.OrderCfgId, npc_house_order_module.score_category.Style)
  for _, criteria_cfg in ipairs(criteria_cfgs) do
    if criteria_cfg.score_type == npc_house_order_module.score_type.Multiplier then
      local param_pair = lua_str_split(criteria_cfg.paramstr, ":")
      local tag_str = TagUtil.get_tag_name_in_game(tonumber(param_pair[1]))
      if string.is_valid(favor_tag) then
        favor_tag = favor_tag .. UIUtil.get_text_by_id("MiYouZhuOrder_Order_Comma") .. tag_str
      else
        favor_tag = tag_str
      end
    end
  end
  UIUtil.set_text(self._txt_favor, favor_tag)
  self:_refresh_tab_focusability()
end

function M:set_show_optional(show_optional)
  self._show_optional = show_optional
  if self._order_data then
    self:refresh(self._order_data)
  end
end

local REQ_TYPE_BASE = 1
local REQ_TYPE_EXTRA = 3
local NAVI_START_TAB = 0
local NAVI_START_LIST = 1

local function list_expanded(s)
  return s.list_expanded
end

local SUB_CFG = {
  initial = "req_list",
  states = {
    tab_bar = {
      parents = {},
      can_hold = function(s)
        return s.any_count > 0 and s.list_expanded
      end,
      locate = NAVI_START_TAB,
      prepare = function(host)
        if host._navi_router then
          host._navi_router.startIndex = NAVI_START_TAB
        end
      end
    },
    req_list = {
      parents = {"tab_bar"},
      can_hold = function(s)
        return s.cur_tab_count > 0 and s.list_expanded
      end,
      locate = NAVI_START_LIST,
      prepare = function(host)
        if host._navi_router then
          host._navi_router.startIndex = NAVI_START_LIST
        end
      end
    }
  }
}

function M:_count_reqs(optional)
  if not self._order_data then
    return 0
  end
  local req_list = npc_house_order_module:get_house_order_req_list(self._order_data.OrderCfgId)
  if not req_list then
    return 0
  end
  local want = optional and REQ_TYPE_EXTRA or REQ_TYPE_BASE
  local count = 0
  for _, req_cfg in ipairs(req_list) do
    if req_cfg.ordertype == want then
      count = count + 1
    end
  end
  return count
end

function M:_refresh_tab_focusability()
  if is_null(self._tab_optional) then
    return
  end
  if self._navi_cell_tab_optional == nil then
    return
  end
  self._navi_cell_tab_optional.interactable = self:_count_reqs(true) > 0
end

function M:_collect_focus_state()
  local show_optional = self._show_optional and true or false
  return {
    any_count = self:_count_reqs(false) + self:_count_reqs(true),
    cur_tab_count = self:_count_reqs(show_optional),
    list_expanded = not is_null(self.holder) and self.holder:is_order_list_expanded() or false
  }
end

function M:get_focus_machine()
  if not self._focus_sm then
    self._focus_sm = G.New(FocusMachine)
    self._focus_sm:init(SUB_CFG, self, M._collect_focus_state, self._navi_router)
  end
  return self._focus_sm
end

return M
