local FocusMachine = require("UI/UINavigation/FocusMachine")
local M = G.WorldEditorPage
local ADDR_FURNITURE = 0
local ADDR_FURNITURE_MENU = 1
local ADDR_RIGHT_LAYOUT = 2
local NAVI_GROUP_DUMMY = 3
local ADDR_NPC_ORDER = 7
local ROAD_VIEW_TO_ADDR = {
  [0] = 4,
  [1] = 5,
  [2] = 6
}

local function main_ui_visible(S)
  return S.main_ui_visible
end

local function main_list_showing(S)
  return not S.cursor and S.mode_list_shown
end

local CFG = {
  initial = "list",
  states = {
    list = {
      parents = {},
      can_show = main_list_showing,
      locate = function(S)
        if S.is_entity then
          return ADDR_FURNITURE
        end
        if S.is_road then
          return ROAD_VIEW_TO_ADDR[S.road_view]
        end
        return nil
      end,
      prepare = function(host)
        if host._entity_panel and host._entity_panel.apply_navi_focus_group then
          host._entity_panel:apply_navi_focus_group()
        end
      end
    },
    menu = {
      parents = {"list"},
      can_hold = function(S)
        return S.is_entity
      end,
      can_show = main_list_showing,
      locate = ADDR_FURNITURE_MENU
    },
    setting_area = {
      parents = {"list"},
      can_show = main_ui_visible,
      locate = ADDR_RIGHT_LAYOUT
    },
    npc_order = {
      parents = {"list"},
      sub = "_npc_dream_house_panel",
      segment = ADDR_NPC_ORDER
    }
  },
  edges = {
    {
      action = "focus_menu",
      from = "list",
      to = "menu",
      history = "descend"
    },
    {
      action = "focus_order",
      from = "list",
      to = "npc_order",
      history = "descend"
    },
    {
      action = "focus_setting",
      from = "list",
      to = "setting_area",
      history = "descend"
    }
  }
}

function M:_init_focus_machine()
  self._focus_sm = G.New(FocusMachine)
  self._focus_sm:init(CFG, self, M._collect_ui_group_state, self._navi_router)
end

function M:_collect_ui_group_state()
  local edit_type = self.edit_type
  local main_ui_visible_now = not is_null(self._trans_bottom) and self._trans_bottom.gameObject.activeInHierarchy
  local is_entity = edit_type == world_editor_module.edit_type.entity
  local is_road = edit_type == world_editor_module.edit_type.road
  local S = {
    is_entity = is_entity,
    is_road = is_road,
    road_view = self._road_panel and self._road_panel:get_cur_list_view() or nil,
    cursor = self._cursor_active and true or false,
    main_ui_visible = main_ui_visible_now,
    mode_list_shown = (is_entity or is_road) and main_ui_visible_now
  }
  return S
end

function M:_commit_focus(path)
  if not InputManagerIns:is_joystick() then
    return true
  end
  if not self._navi_router then
    return true
  end
  local index = path and path[1] or NAVI_GROUP_DUMMY
  return self._navi_router:FocusGroup(index)
end

function M:refresh_ui_group()
  if not self._focus_sm:fire("back") then
    self._focus_sm:refresh()
  end
end

return M
