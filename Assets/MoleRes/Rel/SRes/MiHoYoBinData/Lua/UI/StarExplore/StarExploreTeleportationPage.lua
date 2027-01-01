local M = G.Class("StarExploreTeleportationPage", G.UIWindow)
local base = G.UIWindow
local ADD_MAX_RATIO = 3
local MINUS_MAX_RATIO = 1
local DEFAULT_RATIO = 2
local STEP_RATIO = 0.1
local MAP_POS_RATIO = 2
local PINCH_STEP_PER_PIXEL = 0.004
local ISLAND_DEFAULT_ICON = "UISprite/Load/MaterialStar/Icon_MaterialStar_StarCoin.png"
local MAP_FADE_TIME = 0.15
local PAGE_ANIM_TRIGGER_IN = "normal"
local PAGE_ANIM_TRIGGER_FIRST = "first"
local PAGE_ANIM_FIRST_SECONDS = 1.85
local ISLAND_ICON_CLS = "UI/StarExplore/StarExploreIslandIcon"
local ISLAND_DETAIL_CLS = "UI/MaterialStarExplore/IslandDetailsMapPanel"

local function _parse_map_center_pos(str)
  if not string.is_valid(str) then
    return 0, 0
  end
  local nums = {}
  for num in string.gmatch(str, "-?%d+%.?%d*") do
    nums[#nums + 1] = tonumber(num) or 0
  end
  return nums[1] or 0, nums[2] or 0
end

local function _get_display_map_path(cfg)
  if cfg == nil then
    return nil
  end
  local ok, path = pcall(function()
    return cfg.seasonaldisplaymap
  end)
  if ok and string.is_valid(path) then
    return path
  end
  return cfg.mapfilepath
end

local function _is_unrevealed_gate(gate)
  return gate ~= nil and gate.IsSpecial == true and gate.IsInspected ~= true
end

local function _is_island_collect_complete(star_id)
  if star_id == nil or star_id == 0 then
    return false
  end
  local star_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaStarCfg), star_id)
  if star_cfg == nil then
    return false
  end
  local has_any = false
  for _, raw in ipairs({
    star_cfg.displaybiologyicon,
    star_cfg.displayspecialtyicon
  }) do
    for id_text in string.gmatch(raw or "", "[^,]+") do
      local item_id = tonumber(id_text)
      if item_id ~= nil and 0 < item_id then
        has_any = true
        if not CsCodexModuleUtil.IsCodexUnlock(item_id) then
          return false
        end
      end
    end
  end
  return has_any
end

local function _station_entity_id(station)
  if station == nil then
    return nil
  end
  if station.Guid ~= nil and station.Guid ~= 0 then
    return station.Guid
  end
  return station.ClientGuid
end

local function _is_valid_entity_id(id)
  return id ~= nil and id ~= 0
end

local function _has_station_data(cs_list)
  return not is_null(cs_list) and cs_list.Count > 0
end

local function _station_match_level(place_data, info)
  if place_data == nil or info == nil or info.iconType ~= 4 then
    return 0
  end
  if _is_valid_entity_id(place_data.entityId) and _is_valid_entity_id(info.entityId) and place_data.entityId == info.entityId then
    return 2
  end
  if place_data.layerCfgId ~= nil and place_data.layerCfgId == info.layerCfgId then
    return 1
  end
  return 0
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MaterialStarExplore/StarExploreTeleportationPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._img_map) then
    self._map_mat_origin = self._img_map.material
  end
  if not is_null(self._trans_ani_right) then
    self._trans_ani_right:SetActive(false)
    self._teleportation_detail_panel = self:add_panel("UI/StarExplore/StarExploreTeleportationDetail", self._trans_ani_right.gameObject)
  end
  self:_create_island_detail_panel()
end

function M:_create_island_detail_panel()
  if is_null(self._trans_detail_parent) then
    return
  end
  self._island_detail_panel = self:add_panel_async(ISLAND_DETAIL_CLS, nil, self._trans_detail_parent, function(panel)
    if self._island_detail_wait_data == nil then
      return
    end
    local data = self._island_detail_wait_data
    self._island_detail_wait_data = nil
    panel:reserve_show(data)
  end)
  self._island_detail_panel:set_close_callback(function()
    self._island_detail_close_pending = false
    self:_set_all_island_icon_toggle_off(nil)
  end)
end

function M:on_open()
  base.on_open(self)
  local data = self:get_extra_data() or {}
  self._light_house_guid = data.light_house_guid
  self._is_outside = data.is_outside_star_sea == true
  self._is_display_only = self._is_outside
  self._galaxy_id = CsStarSeaManagerV2Util.GetGalaxyId()
  self._home_layer = not self._is_outside and self:_get_home_layer_cfg_id() or 0
  self._cur_layer = self._home_layer
  self._current_station_guid = not self._is_outside and self:_get_current_station_guid() or nil
  self._map_hidden = false
  self:_apply_display_only_view()
  self:_close_detail_panel(true)
  self:_attach_player_point_to_map()
  self:_init_slider()
  self:_refresh_place_items()
  local default_layer = self._is_outside and self:_get_first_season_layer() or self._home_layer
  self:_switch_layer(default_layer, true)
  self._pending_default_layer = default_layer
  self._pending_first_anim = data.is_layer_map_unlock == true
end

function M:_close_detail_panel(immediate)
  local panel = self._teleportation_detail_panel
  if panel ~= nil then
    panel:set_active(false, immediate == true)
  end
  if not is_null(self._trans_ani_right) and (panel == nil or not panel.is_active) then
    self._trans_ani_right:SetActive(false)
  end
end

function M:_find_place_item(layer_cfg_id)
  for i = 1, self._place_item_count or 0 do
    local item = self._place_item_entries[i]
    local data = item ~= nil and item._data or nil
    if data ~= nil and data.layerCfgId == layer_cfg_id then
      return item
    end
  end
  return nil
end

function M:_select_place_item(layer_cfg_id)
  local item = self:_find_place_item(layer_cfg_id)
  if item ~= nil and not is_null(item._tog) then
    item._tog.isOn = true
  end
end

function M:_get_active_season_layer_ids()
  local ids = {}
  if not theme_season_module:is_season_active() then
    return ids
  end
  local season_id = theme_season_module:get_cur_season_id()
  if season_id == nil or season_id == 0 then
    return ids
  end
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg ~= nil and cfg.seasonid == season_id then
      ids[#ids + 1] = cfg.id
    end
  end
  table.sort(ids)
  return ids
end

function M:_get_first_season_layer()
  return self:_get_active_season_layer_ids()[1] or 0
end

function M:_get_home_layer_cfg_id()
  local galaxy_id = CsStarSeaManagerV2Util.GetGalaxyId()
  local layer = CsStarSeaManagerV2Util.GetLayerId()
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg.galaxyid == galaxy_id and cfg.layer == layer then
      return cfg.id
    end
  end
  return 0
end

function M:_get_current_station_guid()
  if self._light_house_guid ~= nil and self._light_house_guid ~= 0 then
    return self._light_house_guid
  end
  local home_layer = self._home_layer or self:_get_home_layer_cfg_id()
  if home_layer == nil or home_layer == 0 then
    return nil
  end
  local station_list = CsStarSeaManagerV2Util.GetLayerStationList(home_layer)
  if is_null(station_list) then
    return nil
  end
  for _, st in ipairs(list_to_table(station_list)) do
    if st ~= nil and st.IsUnlocked == true then
      return st.Guid
    end
  end
  return nil
end

function M:_get_layer_cfg(layer_cfg_id)
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg.id == layer_cfg_id then
      return cfg
    end
  end
  return nil
end

function M:_create_map_material()
  if is_null(self._img_map) then
    return nil
  end
  if is_null(self._map_mat_origin) then
    self._map_mat_origin = self._img_map.material
  end
  local old_mat = self._map_mat
  self._map_mat = Material(self._map_mat_origin)
  self._img_map.material = self._map_mat
  if not_null(old_mat) then
    UnityObject.Destroy(old_mat)
  end
  return self._map_mat
end

function M:_get_icon_canvas_group()
  if self._icon_canvas_group == nil and not is_null(self._trans_img_island_icon) then
    self._icon_canvas_group = self._trans_img_island_icon:GetComponent(typeof(CanvasGroup))
  end
  return self._icon_canvas_group
end

function M:_attach_player_point_to_map()
  if self._player_point_attached or is_null(self._trans_player_point) or is_null(self._trans_img_island_icon) then
    return
  end
  self._trans_player_point:SetParent(self._trans_img_island_icon, false)
  self._trans_player_point:SetAsLastSibling()
  self._player_point_attached = true
  self:_update_player_point_scale()
end

function M:_update_player_point_scale()
  if is_null(self._trans_player_point) or not self._player_point_attached then
    return
  end
  local scale = self._map_scale or DEFAULT_RATIO
  local inv = scale ~= 0 and 1 / scale or 1
  self._trans_player_point:SetLocalScale(inv, inv, 1)
end

function M:_set_map_alpha(alpha)
  local icon_group = self:_get_icon_canvas_group()
  if not is_null(icon_group) then
    icon_group.alpha = alpha
  end
  if is_null(self._img_map) then
    return
  end
  local color = self._img_map.color
  self._img_map.color = Color(color.r, color.g, color.b, alpha)
end

function M:_apply_layer_content(layer, cfg)
  self:_reset_map_view()
  self:_set_map_center(cfg)
  if cfg ~= nil and string.is_valid(cfg.sdftexture) then
    local mat = self:_create_map_material()
    if not is_null(mat) then
      local sprite = UIUtil.get_sprite(cfg.sdftexture, self:get_load_proxy())
      if not is_null(sprite) then
        mat:SetTexture("_SDFTex", sprite.texture)
      end
    end
  end
  self:_collect_map_data(layer)
  self:_refresh_map_icons()
  self:_sync_station_icon_toggle(self:_get_selected_place_data())
  local is_home = not self._is_outside and layer == self._home_layer
  if not is_null(self._trans_player_point) then
    self._trans_player_point:SetActive(is_home)
  end
  self:_collect_player_pos()
  self:_update_player_point_pos()
  if not self._is_outside then
    self:_update_player_point_rotation()
  end
end

function M:_refresh_map_image(layer, immediate)
  local cfg = self:_get_layer_cfg(layer)
  
  local function apply_layer_content()
    self:_apply_layer_content(layer, cfg)
  end
  
  if self._map_fade_tween ~= nil then
    self._map_fade_tween:Kill(false)
    self._map_fade_tween = nil
  end
  if immediate or cfg == nil or not string.is_valid(cfg.sdftexture) then
    apply_layer_content()
    self:_set_map_alpha(1)
    return
  end
  self._map_fade_tween = DOTween.Sequence()
  if self._map_hidden then
    self:_set_map_alpha(0)
    apply_layer_content()
  else
    self._map_fade_tween:Append(UIUtil.dt_to_anim(1, 0, MAP_FADE_TIME, function(value)
      self:_set_map_alpha(value)
    end, apply_layer_content))
  end
  self._map_fade_tween:Append(UIUtil.dt_to_anim(0, 1, MAP_FADE_TIME, function(value)
    self:_set_map_alpha(value)
  end, function()
    self._map_fade_tween = nil
  end))
end

function M:_init_slider()
  self._slider.minValue = MINUS_MAX_RATIO
  self._slider.maxValue = ADD_MAX_RATIO
  self:_reset_map_view()
end

function M:_get_map_content()
  if self._trans_map_content == nil and not is_null(self._trans_img_map) then
    self._trans_map_content = self._trans_img_map.parent:GetComponent(typeof(RectTransform))
  end
  return self._trans_map_content
end

function M:_get_map_scroll_rect()
  if self._map_scroll_rect == nil and not is_null(self._trans_img_map) then
    self._map_scroll_rect = self._trans_img_map:GetComponentInParent(typeof(ScrollRect), true)
  end
  return self._map_scroll_rect
end

function M:_set_map_scroll_enabled(enabled)
  local scroll = self:_get_map_scroll_rect()
  if not is_null(scroll) then
    scroll.enabled = enabled
  end
end

function M:_apply_display_only_view()
  local show = not self._is_display_only
  if not_null(self._trans_title) then
    UIUtil.set_active(self._trans_title, show)
  end
  if not_null(self._trans_slider) then
    UIUtil.set_active(self._trans_slider, show)
  end
  self:_set_map_scroll_enabled(show)
  self._is_pinching = false
end

function M:_reset_map_view()
  local content = self:_get_map_content()
  if not is_null(content) then
    if self._map_content_origin_x == nil then
      local pos = content.anchoredPosition
      self._map_content_origin_x, self._map_content_origin_y = pos.x, pos.y
    end
    content:SetAnchoredPos3D(self._map_content_origin_x, self._map_content_origin_y, 0)
  end
  self:_set_slider_value(DEFAULT_RATIO)
end

function M:_set_slider_value(value)
  value = math.max(MINUS_MAX_RATIO, math.min(ADD_MAX_RATIO, value))
  if self._slider.SetValueWithoutNotify ~= nil then
    self._slider:SetValueWithoutNotify(value)
  else
    self._slider.value = value
  end
  self:_apply_map_scale(value)
end

function M:_apply_map_scale(value)
  self._map_scale = value
  self._trans_img_map:SetLocalScale(value, value, 1)
  self:_update_map_center_offset()
  self:_update_player_point_scale()
  self:_update_player_point_pos()
end

function M:_hide_map()
  if self._map_fade_tween ~= nil then
    self._map_fade_tween:Kill(false)
    self._map_fade_tween = nil
  end
  self._map_hidden = true
  if not is_null(self._trans_img_map) then
    self._trans_img_map:SetActive(false)
  end
  self:_set_season_map_active(false)
  self._map_infos = {}
  self:_clear_map_icons()
  if not is_null(self._trans_player_point) then
    self._trans_player_point:SetActive(false)
  end
end

function M:_switch_layer(layer, immediate)
  self._cur_layer = layer
  self._season_btn_layer = layer
  self:_refresh_season_codex_red_point()
  if self._is_display_only then
    self:_refresh_display_map(layer)
    self._map_hidden = false
    return
  end
  self:_set_season_map_active(false)
  if not is_null(self._trans_img_map) then
    self._trans_img_map:SetActive(true)
  end
  self:_refresh_map_image(layer, immediate)
  self._map_hidden = false
end

function M:_set_season_map_active(active)
  if not is_null(self._img_season_map) then
    UIUtil.set_active(self._img_season_map, active)
  end
end

function M:_refresh_display_map(layer)
  self._map_infos = {}
  self:_clear_map_icons()
  if not is_null(self._trans_player_point) then
    self._trans_player_point:SetActive(false)
  end
  if not is_null(self._trans_img_map) then
    self._trans_img_map:SetActive(false)
  end
  self:_set_season_map_active(true)
  if is_null(self._img_season_map) then
    return
  end
  UIUtil.set_image(self._img_season_map, _get_display_map_path(self:_get_layer_cfg(layer)), self:get_load_proxy())
end

function M:_collect_map_data(layer)
  self._map_infos = {}
  if self:_use_season_preview_data(layer) then
    self:_append_star_infos(CsStarSeaManagerV2Util.GetSeasonPreviewStarList(layer), layer)
    self:_append_gate_infos(CsStarSeaManagerV2Util.GetSeasonPreviewGateList(layer))
    self:_append_station_infos(CsStarSeaManagerV2Util.GetSeasonPreviewStationList(layer), layer)
    return
  end
  self:_append_star_infos(CsStarSeaManagerV2Util.GetLayerActiveStarList(layer), layer)
  self:_append_gate_infos(CsStarSeaManagerV2Util.GetLayerGateList(layer))
  self:_append_station_infos(CsStarSeaManagerV2Util.GetLayerStationList(layer), layer)
end

function M:_append_star_infos(cs_list, layer)
  if is_null(cs_list) then
    return
  end
  for _, e in ipairs(list_to_table(cs_list)) do
    if e ~= nil then
      self._map_infos[#self._map_infos + 1] = {
        iconType = 1,
        iconPath = self:_get_island_icon(e),
        lockState = 2,
        position = {
          x = e.Position.x,
          z = e.Position.z
        },
        entityId = e.Guid,
        islandId = e.StarId,
        layerCfgId = layer,
        isClickable = e.IsVisited == true,
        isCollectComplete = _is_island_collect_complete(e.StarId)
      }
    end
  end
end

function M:_append_gate_infos(cs_list)
  if is_null(cs_list) then
    return
  end
  local cfg = CsStarSeaManagerV2Util.Cfg
  for _, e in ipairs(list_to_table(cs_list)) do
    if e ~= nil and not _is_unrevealed_gate(e) then
      self._map_infos[#self._map_infos + 1] = {
        iconType = 3,
        iconPath = cfg.StarDoorIcon,
        lockState = e.IsLocked and 0 or 2,
        position = {
          x = e.Position.x,
          z = e.Position.z
        },
        entityId = e.Guid
      }
    end
  end
end

function M:_append_station_infos(cs_list, layer)
  if is_null(cs_list) then
    return
  end
  local cfg = CsStarSeaManagerV2Util.Cfg
  for _, e in ipairs(list_to_table(cs_list)) do
    if e ~= nil then
      self._map_infos[#self._map_infos + 1] = {
        iconType = 4,
        iconPath = cfg.LightHouseIcon,
        lockState = e.IsUnlocked and 2 or 0,
        position = {
          x = e.Position.x,
          z = e.Position.z
        },
        entityId = _station_entity_id(e),
        layerCfgId = layer
      }
    end
  end
end

function M:_get_island_icon(star)
  if star.IsVisited == false then
    return ISLAND_DEFAULT_ICON
  end
  local star_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaStarCfg), star.StarId)
  if star_cfg ~= nil then
    local icon_cfg = ExcelDataUtil.get_value(typeof(BStarIslandIconCfg), star_cfg.radartrackingtypeid)
    if icon_cfg ~= nil and icon_cfg.icon ~= nil and icon_cfg.icon ~= "" then
      return icon_cfg.icon
    end
  end
  return ISLAND_DEFAULT_ICON
end

function M:_use_season_preview_data(layer_cfg_id)
  if self._is_outside then
    return true
  end
  if not self:_is_season_layer(layer_cfg_id) then
    return false
  end
  return not _has_station_data(CsStarSeaManagerV2Util.GetLayerStationList(layer_cfg_id))
end

function M:_is_season_layer_available(cfg)
  if cfg.seasonid == nil or cfg.seasonid == 0 or self:_is_season_layer(cfg.id) then
    return true
  end
  if _has_station_data(CsStarSeaManagerV2Util.GetLayerStationList(cfg.id)) then
    return true
  end
  return _has_station_data(CsStarSeaManagerV2Util.GetSeasonPreviewStationList(cfg.id))
end

function M:_collect_place_layer_cfgs()
  local layers = {}
  if self._is_outside then
    for _, layer_cfg_id in ipairs(self:_get_active_season_layer_ids()) do
      local cfg = self:_get_layer_cfg(layer_cfg_id)
      if cfg ~= nil then
        layers[#layers + 1] = cfg
      end
    end
    return layers
  end
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg.stationshotcut ~= nil and cfg.stationshotcut ~= "" and self:_is_season_layer_available(cfg) then
      layers[#layers + 1] = cfg
    end
  end
  table.sort(layers, function(a, b)
    if a.galaxyid ~= b.galaxyid then
      return a.galaxyid < b.galaxyid
    end
    return a.layer < b.layer
  end)
  return layers
end

local function _find_unlocked_station_id(station_list)
  if is_null(station_list) then
    return nil
  end
  for _, st in ipairs(list_to_table(station_list)) do
    if st ~= nil and st.IsUnlocked == true then
      return _station_entity_id(st)
    end
  end
  return nil
end

function M:_get_visited_station_id(layer_cfg_id)
  if not self:_use_season_preview_data(layer_cfg_id) then
    return _find_unlocked_station_id(CsStarSeaManagerV2Util.GetLayerStationList(layer_cfg_id))
  end
  local id = _find_unlocked_station_id(CsStarSeaManagerV2Util.GetSeasonPreviewStationList(layer_cfg_id))
  if id ~= nil then
    return id
  end
  id = _find_unlocked_station_id(CsStarSeaManagerV2Util.GetLayerStationList(layer_cfg_id))
  if id ~= nil then
    return id
  end
  local client_data = CsStarSeaManagerV2Util.ClientData
  if client_data ~= nil and client_data:IsStationUnlocked(layer_cfg_id) then
    return layer_cfg_id
  end
  if CsStarSeaManagerV2Util.IsSeasonPreviewLayerVisited(layer_cfg_id) then
    return layer_cfg_id
  end
  return nil
end

function M:_refresh_place_items()
  self._place_item_entries = self._place_item_entries or {}
  for _, item in ipairs(self._place_item_entries) do
    if not is_null(item._tog) then
      item._tog:SetIsOnWithoutNotify(false)
    end
    if item.set_active ~= nil then
      item:set_active(false)
    end
  end
  self._obj_place_item:SetActive(false)
  local parent = not is_null(self._trans_place_item_parent) and self._trans_place_item_parent or self._obj_place_item.transform.parent
  local unlocked_layers, locked_layers = {}, {}
  for _, cfg in ipairs(self:_collect_place_layer_cfgs()) do
    local visited_station_id = self:_get_visited_station_id(cfg.id)
    local list = visited_station_id ~= nil and unlocked_layers or locked_layers
    list[#list + 1] = {cfg = cfg, station_id = visited_station_id}
  end
  for _, v in ipairs(locked_layers) do
    unlocked_layers[#unlocked_layers + 1] = v
  end
  local idx = 0
  for _, entry in ipairs(unlocked_layers) do
    local cfg = entry.cfg
    local visited_station_id = entry.station_id
    local is_unlocked = visited_station_id ~= nil
    idx = idx + 1
    local item = self._place_item_entries[idx]
    if item == nil then
      local go = GameObject.Instantiate(self._obj_place_item, parent)
      item = self:add_panel("UI/StarExplore/StarExploreRiverStationButton", go)
      item:set_toggle_callback(function(is_on, data, station_item)
        self:_on_river_station_toggle_changed(is_on, data, station_item)
      end)
      self._place_item_entries[idx] = item
    end
    item.trans:SetParent(parent, false)
    item.trans:SetAsLastSibling()
    item:set_active(true)
    if not is_null(item._tog) then
      item._tog:SetIsOnWithoutNotify(false)
    end
    item:set_data({
      iconType = 4,
      galaxyid = cfg.galaxyid,
      layer = cfg.layer,
      layerCfgId = cfg.id,
      name = cfg.name,
      mapfilepath = cfg.mapfilepath,
      lockState = is_unlocked and 2 or 0,
      isUnlocked = is_unlocked,
      entityId = visited_station_id,
      currentStationGuid = self._current_station_guid,
      isOutsideStarSea = self._is_outside,
      isSeasonLayer = self:_is_season_layer(cfg.id),
      isPastSeasonLayer = self:_is_past_season_layer(cfg.id)
    })
  end
  self._place_item_count = idx
end

function M:_clear_map_icons()
  for _, go in pairs(self._map_icon_entries or {}) do
    if not is_null(go) then
      UIUtil.destroy_go(go)
    end
  end
  self._map_icon_entries = {}
  for _, item in pairs(self._island_icon_entries or {}) do
    item:set_selected(false)
    item:set_active(false)
  end
  self._island_icon_count = 0
  if not is_null(self._obj_island_icon_new) then
    self._obj_island_icon_new:SetActive(false)
  end
  if not is_null(self._obj_station) then
    self._obj_station:SetActive(false)
  end
end

function M:_create_station_icon(index, info, parent)
  local template = self._obj_station
  parent = not is_null(parent) and parent or template.transform.parent
  local go = GameObject.Instantiate(template, parent)
  self._map_icon_entries[index] = go
  go:SetActive(true)
  local img = go.transform:GetComponentInChildren(typeof(Image))
  UIUtil.set_image(img, info.iconPath, self:get_load_proxy())
  local lock_scg = UIUtil.find_cmpt(go, "ui_lock_change_group", typeof(UIStateChangeGroup))
  if not is_null(lock_scg) then
    lock_scg:SetState(info.lockState or 2)
  end
  local toggle = go.transform:GetComponentInChildren(typeof(Toggle))
  if not is_null(toggle) then
    self:bind_callback(toggle, function(is_on)
      if is_on then
        self:_set_all_station_icon_toggle_off(toggle)
        self:_set_all_island_icon_toggle_off(nil)
      end
      self:_toggle_river_station(info, is_on)
    end)
  end
  return go.transform
end

function M:_acquire_island_icon(info, parent)
  self._island_icon_entries = self._island_icon_entries or {}
  parent = not is_null(parent) and parent or self._obj_island_icon_new.transform.parent
  local idx = (self._island_icon_count or 0) + 1
  self._island_icon_count = idx
  local item = self._island_icon_entries[idx]
  if item == nil then
    local go = GameObject.Instantiate(self._obj_island_icon_new, parent)
    item = self:add_panel(ISLAND_ICON_CLS, go)
    item:set_toggle_callback(function(is_on, data, icon)
      self:_on_island_icon_toggle_changed(is_on, data, icon)
    end)
    self._island_icon_entries[idx] = item
  end
  item.trans:SetParent(parent, false)
  item:set_active(true)
  item:set_data(info)
  return item.trans
end

function M:_refresh_map_icons()
  self:_clear_map_icons()
  local parent = not is_null(self._trans_img_island_icon) and self._trans_img_island_icon or nil
  for i, info in ipairs(self._map_infos) do
    local icon_trans
    if info.iconType == 4 then
      icon_trans = self:_create_station_icon(i, info, parent)
    else
      icon_trans = self:_acquire_island_icon(info, parent)
    end
    local pos = info.position
    if pos ~= nil and not is_null(icon_trans) then
      icon_trans:SetAnchoredPos3D(pos.x * MAP_POS_RATIO, pos.z * MAP_POS_RATIO, 0)
    end
  end
  if not is_null(self._trans_player_point) and self._player_point_attached then
    self._trans_player_point:SetAsLastSibling()
  end
end

function M:_collect_player_pos()
  self._player_pos = nil
  if self._is_outside then
    return
  end
  local cur_car = CsStarSeaManagerV2Util.CurCar
  if is_null(cur_car) or is_null(cur_car.Owner) or not cur_car.Owner.IsValid then
    return
  end
  self._player_pos = cur_car.Owner:GetPosition()
end

function M:_set_map_center(cfg)
  self._map_center_x, self._map_center_y = _parse_map_center_pos(cfg ~= nil and cfg.mapcenterpos or nil)
  self:_update_map_center_offset()
  self:_update_player_point_pos()
end

function M:_update_map_center_offset()
  if is_null(self._trans_img_map) then
    return
  end
  if self._map_origin_x == nil then
    local pos = self._trans_img_map.anchoredPosition
    self._map_origin_x, self._map_origin_y = pos.x, pos.y
  end
  local scale = self._map_scale or DEFAULT_RATIO
  local offset_x = self._map_origin_x - (self._map_center_x or 0) * scale * MAP_POS_RATIO
  local offset_y = self._map_origin_y - (self._map_center_y or 0) * scale * MAP_POS_RATIO
  self._trans_img_map:SetAnchoredPos3D(offset_x, offset_y, 0)
end

function M:_update_player_point_pos()
  self:_attach_player_point_to_map()
  if is_null(self._trans_player_point) or is_null(self._player_pos) then
    return
  end
  self._trans_player_point:SetAnchoredPos3D(self._player_pos.x * MAP_POS_RATIO, self._player_pos.z * MAP_POS_RATIO, 0)
end

function M:_update_player_point_rotation()
  local _, _, _, y = GameplayUtilities_StarSea.GetCarPositionAndRotation()
  if not is_null(self._trans_player_point) then
    self._trans_player_point:SetRotation(0, 0, -y)
  end
end

function M:on_enable()
  base.on_enable(self)
  local is_first_anim = self._pending_first_anim == true
  self._pending_first_anim = nil
  if not is_null(self._anim_page) then
    self._anim_page:SetTrigger(is_first_anim and PAGE_ANIM_TRIGGER_FIRST or PAGE_ANIM_TRIGGER_IN)
  end
  self:_refresh_season_codex_red_point()
  if self._pending_default_layer ~= nil then
    local default_layer = self._pending_default_layer
    self._pending_default_layer = nil
    if is_first_anim then
      self:_close_detail_panel(true)
      self:_delay_select_place_item(default_layer, PAGE_ANIM_FIRST_SECONDS)
    else
      self:_select_place_item(default_layer)
    end
  end
end

function M:_delay_select_place_item(layer_cfg_id, delay)
  self:_stop_default_select_timer()
  self._default_select_timer = CsTimerManagerUtil.StartTimer(delay, function()
    self._default_select_timer = nil
    self:_select_place_item(layer_cfg_id)
  end)
end

function M:_stop_default_select_timer()
  if self._default_select_timer == nil then
    return
  end
  CsTimerManagerUtil.StopTimer(self._default_select_timer)
  self._default_select_timer = nil
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnCodexSeasonNumRewardUpdate, pack(self, M._refresh_season_codex_red_point))
  self:add_evt_listener(EventID.CodexDataUpdate, pack(self, M._on_codex_data_update))
  self:add_evt_listener(EventID.OnStellarSeaLayerDataUpdate, pack(self, M._on_stellar_sea_layer_data_update))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._on_stellar_sea_layer_data_update))
end

function M:_refresh_layer_presentation(layer_cfg_id, select_station)
  local item = self:_find_place_item(layer_cfg_id)
  if item == nil then
    return false
  end
  local data = item._data
  local unlocked = data == nil or data.isUnlocked ~= false
  if unlocked or self._is_display_only then
    self:_switch_layer(layer_cfg_id, true)
  else
    self:_hide_map()
    self._season_btn_layer = layer_cfg_id
    self:_refresh_season_codex_red_point()
  end
  if select_station then
    self:_select_place_item(layer_cfg_id)
  end
  return true
end

function M:_clear_layer_presentation()
  self._cur_layer = 0
  self._season_btn_layer = 0
  self:_refresh_season_codex_red_point()
  self:_hide_map()
  self:_close_island_detail()
  self:_close_detail_panel(true)
end

function M:_on_stellar_sea_layer_data_update()
  local selected = self:_get_selected_place_data()
  local had_selection = selected ~= nil
  local keep_layer = had_selection and selected.layerCfgId or self._cur_layer
  self:_refresh_place_items()
  if not had_selection and self._map_hidden then
    return
  end
  if self:_refresh_layer_presentation(keep_layer, had_selection) then
    return
  end
  self:_close_island_detail()
  self:_close_detail_panel(true)
  local fallback = self._is_outside and self:_get_first_season_layer() or self._home_layer
  if self:_refresh_layer_presentation(fallback, false) then
    return
  end
  self:_clear_layer_presentation()
end

function M:_on_codex_data_update()
  self:_refresh_season_codex_red_point()
end

function M:_is_past_season_layer(layer_cfg_id)
  local cfg = self:_get_layer_cfg(layer_cfg_id)
  local season_id = cfg ~= nil and cfg.seasonid or 0
  return season_id ~= 0 and not self:_is_season_layer(layer_cfg_id)
end

function M:_refresh_season_npc_block(layer_cfg_id)
  local show = not self:_is_past_season_layer(layer_cfg_id)
  if not_null(self._trans_season_text) then
    UIUtil.set_active(self._trans_season_text, show)
  end
  if not_null(self._trans_season_icon) then
    UIUtil.set_active(self._trans_season_icon, show)
  end
end

function M:_is_season_layer(layer_cfg_id)
  if layer_cfg_id == nil or layer_cfg_id == 0 then
    return false
  end
  for _, id in ipairs(self:_get_active_season_layer_ids()) do
    if id == layer_cfg_id then
      return true
    end
  end
  return false
end

function M:_refresh_season_codex_red_point()
  local has_season = theme_season_module:get_cur_season_id() ~= 0 and self:_is_season_layer(self._season_btn_layer)
  if not_null(self._trans_btn_season) then
    UIUtil.set_active(self._trans_btn_season, has_season)
  elseif not_null(self._btn_season_codex) then
    UIUtil.set_active(self._btn_season_codex, has_season)
  end
  if is_null(self._season_codex_rpc) then
    return
  end
  self._season_codex_rpc:ShowRedPoint(theme_season_module:get_season_codex_red_point_type())
end

function M:_on_btn_season_codex_click()
  theme_season_module:open_season_codex_page()
end

function M:_handle_pinch_zoom()
  if self._is_display_only or self._map_hidden or Input.touchCount ~= 2 then
    if self._is_pinching then
      self._is_pinching = false
      self:_set_map_scroll_enabled(true)
    end
    return
  end
  local touch0 = Input.GetTouch(0)
  local touch1 = Input.GetTouch(1)
  local dist = Vector2.Distance(touch0.position, touch1.position)
  if not self._is_pinching then
    self._is_pinching = true
    self._prev_pinch_dist = dist
    self:_set_map_scroll_enabled(false)
    return
  end
  local delta = dist - (self._prev_pinch_dist or dist)
  self._prev_pinch_dist = dist
  if math.abs(delta) > 0.01 then
    self._slider.value = self._slider.value + delta * PINCH_STEP_PER_PIXEL
  end
end

function M:update(delta_time)
  if self._island_detail_close_pending then
    self._island_detail_close_pending = false
    self:_close_island_detail()
  end
  self:_handle_pinch_zoom()
  if self._is_outside or self._cur_layer ~= self._home_layer then
    return
  end
  self:_collect_player_pos()
  self:_update_player_point_pos()
  self:_update_player_point_rotation()
end

function M:on_disable()
  base.on_disable(self)
  self:_sync_close_island_detail()
end

function M:on_close()
  self:_stop_default_select_timer()
  if self._map_fade_tween ~= nil then
    self._map_fade_tween:Kill(false)
    self._map_fade_tween = nil
  end
  base.on_close(self)
  self:_sync_close_island_detail()
end

function M:_sync_close_island_detail()
  self._island_detail_wait_data = nil
  self._island_detail_close_pending = false
  if self._island_detail_panel ~= nil then
    self._island_detail_panel:dismiss_for_holder_close()
  end
  self:_set_all_island_icon_toggle_off(nil)
end

function M:on_destroy()
  if not_null(self._map_mat) then
    if not_null(self._img_map) and not_null(self._map_mat_origin) then
      self._img_map.material = self._map_mat_origin
    end
    UnityObject.Destroy(self._map_mat)
    self._map_mat = nil
    self._map_mat_origin = nil
  end
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._slider, pack(self, M._on_slider_value_changed))
  self:bind_callback(self._btn_slider_add, pack(self, M._on_btn_slider_add_click))
  self:bind_callback(self._btn_slider_minus, pack(self, M._on_btn_slider_minus_click))
  self:bind_input_and_fun(ActionType.Act.CameraZoom, M._on_map_wheel_zoom, ActionType.EType.InProgress)
  if not_null(self._btn_season_codex) then
    self:bind_callback(self._btn_season_codex, pack(self, M._on_btn_season_codex_click))
  end
end

function M:_on_btn_close_click()
  self:close_self()
end

function M:_on_slider_value_changed(value)
  if self._is_display_only then
    return
  end
  self:_apply_map_scale(value)
end

function M:_on_btn_slider_add_click()
  self._slider.value = self._slider.value + STEP_RATIO
end

function M:_on_btn_slider_minus_click()
  self._slider.value = self._slider.value - STEP_RATIO
end

function M:_on_map_wheel_zoom()
  if self._is_display_only or self._map_hidden then
    return
  end
  local wheel_delta = InputManagerIns:get_axis(ActionType.Act.CameraZoom)
  if wheel_delta == 0 then
    return
  end
  wheel_delta = math.max(-1, math.min(1, wheel_delta))
  self._slider.value = self._slider.value + wheel_delta * STEP_RATIO
end

function M:_toggle_river_station(info, is_on)
  local target, best = nil, 0
  for i = 1, self._place_item_count or 0 do
    local item = self._place_item_entries[i]
    local level = _station_match_level(item ~= nil and item._data or nil, info)
    if best < level then
      target, best = item, level
      if level == 2 then
        break
      end
    end
  end
  if target == nil or is_null(target._tog) then
    return
  end
  if target._tog.isOn == is_on then
    self:_sync_station_icon_toggle(is_on and target._data or nil)
  else
    target._tog.isOn = is_on
  end
end

function M:_on_island_icon_toggle_changed(is_on, data, icon)
  if not is_on then
    self._island_detail_close_pending = true
    return
  end
  self._island_detail_close_pending = false
  self:_stop_default_select_timer()
  self:_set_all_island_icon_toggle_off(icon)
  self:_set_all_station_icon_toggle_off(nil)
  self:_set_all_place_item_toggle_off()
  self:_close_detail_panel()
  self:_open_island_detail(data)
end

function M:_set_all_island_icon_toggle_off(except_icon)
  for _, item in pairs(self._island_icon_entries or {}) do
    if item ~= except_icon then
      item:set_selected(false)
    end
  end
end

function M:_set_all_place_item_toggle_off()
  for i = 1, self._place_item_count or 0 do
    local item = self._place_item_entries[i]
    if item ~= nil and not is_null(item._tog) then
      item._tog:SetIsOnWithoutNotify(false)
    end
  end
end

function M:_open_island_detail(data)
  if data == nil then
    return
  end
  local _, cur_collection, total_collection = GameplayUtilities_StarSea.TryGetIslandTokenProgress(data.entityId)
  local detail_data = {
    guid = data.entityId,
    islandId = data.islandId,
    isVisit = true,
    curCollection = cur_collection,
    totalCollection = total_collection,
    isFromMap = true,
    isCurLayer = not self._is_outside and data.layerCfgId == self._home_layer
  }
  if self._island_detail_panel == nil then
    return
  end
  if is_null(self._island_detail_panel.trans) then
    self._island_detail_wait_data = detail_data
    return
  end
  self._island_detail_wait_data = nil
  self._island_detail_panel:show_detail(detail_data)
end

function M:_close_island_detail()
  self._island_detail_wait_data = nil
  if self._island_detail_panel == nil then
    return
  end
  self._island_detail_panel:hide_detail()
end

function M:_set_all_station_icon_toggle_off(except_toggle)
  for i, info in ipairs(self._map_infos or {}) do
    if info.iconType == 4 then
      local go = self._map_icon_entries and self._map_icon_entries[i]
      if not is_null(go) then
        local toggle = go.transform:GetComponentInChildren(typeof(Toggle))
        if not is_null(toggle) and toggle ~= except_toggle then
          toggle:SetIsOnWithoutNotify(false)
        end
      end
    end
  end
end

function M:_find_station_icon_index(data)
  if data == nil then
    return nil
  end
  local target, best = nil, 0
  for i, info in ipairs(self._map_infos or {}) do
    local level = _station_match_level(data, info)
    if best < level then
      target, best = i, level
      if level == 2 then
        break
      end
    end
  end
  return target
end

function M:_get_selected_place_data()
  for i = 1, self._place_item_count or 0 do
    local item = self._place_item_entries[i]
    if item ~= nil and not is_null(item._tog) and item._tog.isOn then
      return item._data
    end
  end
  return nil
end

function M:_sync_station_icon_toggle(data)
  local target_index = self:_find_station_icon_index(data)
  for i, info in ipairs(self._map_infos or {}) do
    if info.iconType == 4 then
      local go = self._map_icon_entries and self._map_icon_entries[i]
      if not is_null(go) then
        local toggle = go.transform:GetComponentInChildren(typeof(Toggle))
        if not is_null(toggle) then
          toggle:SetIsOnWithoutNotify(i == target_index)
        end
      end
    end
  end
end

function M:_on_river_station_toggle_changed(is_on, data, station_item)
  if is_on then
    self:_stop_default_select_timer()
    self:_close_island_detail()
    self:_set_all_island_icon_toggle_off(nil)
    local is_unlocked = data == nil or data.isUnlocked ~= false
    if is_unlocked then
      if not self._is_display_only and not is_null(self._trans_img_map) then
        self._trans_img_map:SetActive(true)
      end
      if not is_null(self._trans_player_point) then
        self._trans_player_point:SetActive(not self._is_outside and self._cur_layer == self._home_layer)
      end
      if data ~= nil and data.layerCfgId ~= nil and (data.layerCfgId ~= self._cur_layer or self._map_hidden) then
        self:_switch_layer(data.layerCfgId)
      end
      self:_sync_station_icon_toggle(data)
    elseif self._is_display_only then
      if data ~= nil and data.layerCfgId ~= nil then
        self:_switch_layer(data.layerCfgId)
      end
    else
      self:_hide_map()
      self:_sync_station_icon_toggle(nil)
      self._season_btn_layer = data ~= nil and data.layerCfgId or 0
      self:_refresh_season_codex_red_point()
    end
    if self._teleportation_detail_panel ~= nil then
      self:_refresh_season_npc_block(data ~= nil and data.layerCfgId or 0)
      self._teleportation_detail_panel:set_data(data)
      self._teleportation_detail_panel:set_active(true)
    elseif not is_null(self._trans_ani_right) then
      self._trans_ani_right:SetActive(true)
    end
  else
    local has_any_on = false
    for i = 1, self._place_item_count or 0 do
      local item = self._place_item_entries[i]
      if item ~= nil and not is_null(item._tog) and item._tog.isOn then
        has_any_on = true
        break
      end
    end
    if has_any_on then
      return
    end
    self:_sync_station_icon_toggle(nil)
    self:_close_detail_panel()
  end
end

return M
