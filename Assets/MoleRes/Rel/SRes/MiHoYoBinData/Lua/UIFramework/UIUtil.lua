local UIUtil = {}
local _main_camera_vfx_handles = {}
local MAIN_CAMERA_SCREEN_VFX_TARGET_Z = 5.501
local MAIN_CAMERA_SCREEN_VFX_LAYER = 9

local function get_child(trans, index)
  assert(not_null(trans))
  local target_trans = trans
  if not trans.GetChild then
    target_trans = trans.transform
  end
  return target_trans:GetChild(index)
end

local function remove_all_child(trans)
  assert(not_null(trans))
  for i = trans.childCount - 1, 0, -1 do
    GameObject.Destroy(trans:GetChild(i).gameObject)
  end
end

local function get_child_cmpt(trans, index, ctype)
  local child = get_child(trans, index)
  return child:GetComponent(ctype)
end

local function find_trans(trans, path)
  assert(not_null(trans))
  local target_trans = trans
  if not trans.Find then
    target_trans = trans.transform
  end
  if path == nil then
    return trans.transform
  end
  return target_trans:Find(path)
end

local function find_cmpt(trans, path, ctype)
  assert(not_null(trans))
  assert(ctype ~= nil)
  local target_trans = trans
  if string.is_valid(path) then
    target_trans = find_trans(trans, path)
  end
  if target_trans == nil then
    return nil
  end
  if target_trans:GetType() == ctype then
    return target_trans
  end
  local cmpt = target_trans:GetComponent(ctype)
  if not is_null(cmpt) then
    return cmpt
  end
  return target_trans:GetComponentInChildren(ctype)
end

local function find_cmpts(trans, path, ctype)
  assert(not_null(trans))
  assert(ctype ~= nil)
  local target_trans = trans
  if string.is_valid(path) then
    target_trans = find_trans(trans, path)
  end
  if target_trans == nil then
    return nil
  end
  if target_trans:GetType() == ctype then
    return target_trans
  end
  local cmpts = {}
  cmpts = target_trans:GetComponents(ctype)
  if not is_null(cmpts) then
    return cmpts
  end
  return target_trans:GetComponentInChildren(ctype)
end

local function find_gameobject(trans, path)
  local target_trans = find_trans(trans, path)
  if target_trans ~= nil then
    return target_trans.gameObject
  end
end

local function find_rect_trans(trans, path)
  return find_cmpt(trans, path, typeof(RectTransform))
end

local function find_text(trans, path)
  local txt = find_cmpt(trans, path, typeof(TextMeshProUGUI))
  if is_null(txt) then
    txt = find_cmpt(trans, path, typeof(TextMesh))
    if is_null(txt) then
      txt = find_cmpt(trans, path, typeof(Text))
      if is_null(txt) then
        txt = find_cmpt(trans, path, typeof(TextEx))
      end
    end
  end
  return txt
end

local function find_localization_text(trans, path)
  local loc_text = find_cmpt(trans, path, typeof(TextEx))
  if is_null(loc_text) then
    return find_cmpt(trans, path, typeof(MonoLocalizedText))
  end
  return loc_text
end

local function find_image(trans, path)
  local img = find_cmpt(trans, path, typeof(Image))
  if is_null(img) then
    img = find_cmpt(trans, path, typeof(HoYoImage))
  end
  return img
end

local function find_localization_image(trans, path)
  local loc_img = find_cmpt(trans, path, typeof(ImageEx))
  if is_null(loc_img) then
    return find_cmpt(trans, path, typeof(MonoLocalizedImage))
  end
  return loc_img
end

local function find_button(trans, path)
  return find_cmpt(trans, path, typeof(Button))
end

local function find_button_ex(trans, path)
  return find_cmpt(trans, path, typeof(ButtonEx))
end

local function find_toggle(trans, path)
  return find_cmpt(trans, path, typeof(Toggle))
end

local function find_toggle_ex(trans, path)
  return find_cmpt(trans, path, typeof(ToggleEx))
end

local function find_input(trans, path)
  return find_cmpt(trans, path, typeof(InputField))
end

local function find_slider(trans, path)
  return find_cmpt(trans, path, typeof(Slider))
end

local function find_scroll_rect(trans, path)
  return find_cmpt(trans, path, typeof(ScrollRect))
end

local function find_drop_down(trans, path)
  return find_cmpt(trans, path, typeof(Dropdown))
end

local function find_ui_state_group(trans, path)
  return find_cmpt(trans, path, typeof(UIStateChangeGroup))
end

local function find_canvas_group(trans, path)
  return find_cmpt(trans, path, typeof(CanvasGroup))
end

local function find_animation(trans, path)
  return find_cmpt(trans, path, typeof(Animation))
end

local function find_animator(trans, path)
  return find_cmpt(trans, path, typeof(Animator))
end

local function find_red_point_container(trans, path)
  return find_cmpt(trans, path, typeof(MonoRedPointContainer))
end

local function play_phrase_point(group_id, item_id, npc_config_id, speaker_go, is_3d, show_log)
  if npc_config_id == nil or npc_config_id == 0 then
    return
  end
  CsGameplayUtilitiesSfxUtil.PlayPhrasePointByConfig(group_id, item_id, npc_config_id, speaker_go, is_3d or false, show_log or false)
end

local function get_mono_binder_field(trans)
  local binder = UIUtil.find_cmpt(trans, nil, typeof(MonoViewBinder))
  if is_null(binder) then
    Logger.LogError("init_mono_binder error!!")
    return {}
  end
  local field = {}
  for _, v in pairs(binder.fields) do
    field[v.name] = v:GetObject()
  end
  return field
end

local function set_child_active(trans, path, active)
  local go_trans = find_trans(trans, path)
  assert(not_null(go_trans), "set_child_active null path=" .. path)
  local go = go_trans.gameObject
  if go ~= nil and go.activeSelf ~= active then
    go:SetActive(active)
  end
end

local function set_active(trans, active)
  assert(not_null(trans), "set_active null")
  local go = trans.gameObject
  if go ~= nil and go.activeSelf ~= active then
    go:SetActive(active)
  end
end

local function set_light_active(trans, active)
  assert(not_null(trans), "set_light_active null")
  local go = trans.gameObject
  if go ~= nil and go.lightWeightActive ~= active then
    go.lightWeightActive = active
  end
end

local function get_text_by_id(text_id, ...)
  if text_id.ToStringExplicit then
    text_id = text_id:ToStringExplicit()
    return text_id
  end
  return LocManagerIns:get_text_by_id(text_id, ...)
end

local function set_text_by_id(trans, text_id, ...)
  local loc_text = find_localization_text(trans, nil)
  if not is_null(loc_text) then
    if text_id.ToStringExplicit then
      text_id = text_id:ToStringExplicit()
    end
    loc_text:SetupText(text_id, ...)
  end
end

local function is_valid_text_id(text_id)
  if string.is_valid(text_id) then
    return TextMapUtils.HasTextMap(text_id)
  elseif type(text_id) == "userdata" and text_id.hash then
    return TextMapUtils.HasTextMap(text_id.hash)
  end
  return false
end

local function handle_text(text, ...)
  return LocManagerIns:handle_text(text, ...)
end

local function set_text(trans, text, color)
  local ui_text = find_text(trans, nil)
  if ui_text ~= nil then
    if type(text) == "number" then
      text = tostring(text)
    end
    if text and text.ToStringExplicit then
      text = text:ToStringExplicit()
    end
    ui_text.text = text
    if color then
      ui_text.color = ColorUtil.get_color(color)
    end
  end
end

local function set_text_with_dynamic_sprite(trans, text, callback)
  local ui_text = find_text(trans, nil)
  if ui_text ~= nil then
    if type(text) == "number" then
      text = tostring(text)
    end
    if text and text.ToStringExplicit then
      text = text:ToStringExplicit()
    end
    ui_text:SetTextWithDynamicSprite(text, callback)
  end
end

local function set_image(trans, sprite, proxy)
  local ui_image = find_image(trans, nil)
  if ui_image ~= nil then
    local ui_sprite = sprite
    if string.is_valid(sprite) then
      if proxy == nil then
        Logger.LogError("sprite load proxy is null!")
      else
        ui_sprite = proxy:LoadSprite(sprite)
      end
    end
    if ui_sprite ~= nil then
      ui_image.sprite = ui_sprite
    end
  end
end

local NUMBER_IMAGE_FORMAT = "UISprite/Load/TextNumber/Img_Common_Num_%d.png"

local function set_number_image(trans, num, proxy)
  local safe_num = math.min(math.max(math.floor(num or 0), 0), 9)
  set_image(trans, string.format(NUMBER_IMAGE_FORMAT, safe_num), proxy)
end

local function get_sprite_number_text(value, start_index)
  local num = math.floor(math.abs(tonumber(value) or 0))
  start_index = start_index or 0
  local parts = {}
  repeat
    table.insert(parts, 1, string.format("<sprite=%d>", num % 10 + start_index))
    num = math.floor(num / 10)
  until num == 0
  return table.concat(parts)
end

local function set_sprite_number_text(trans, value, start_index)
  set_text(trans, get_sprite_number_text(value, start_index))
end

local function set_player_avatar(trans, avatar_id, proxy)
  local head_cfg = 0 < (avatar_id or 0) and ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id) or nil
  local avatar_image = (not not_null(head_cfg) or not head_cfg.respath) and social_module and social_module.DEFAULT_AVATAR_IMAGE
  set_image(trans, avatar_image, proxy)
end

local function get_sprite(icon_path, proxy)
  local ui_sprite
  if string.is_valid(icon_path) then
    if proxy == nil then
      Logger.LogError("sprite load proxy is null!")
    else
      ui_sprite = proxy:LoadSprite(icon_path)
    end
  end
  if ui_sprite then
    return ui_sprite
  end
end

local function get_material(path, proxy)
  local mat
  if string.is_valid(path) then
    if proxy == nil then
      Logger.LogError("material load proxy is null!")
    else
      mat = proxy:LoadMaterial(path)
    end
  end
  return mat
end

local function set_image_by_id(trans, relative_path)
  local loc_image = find_localization_image(trans, nil)
  if loc_image ~= nil then
    loc_image:SetupImage(relative_path)
  end
end

local function destroy_go(go)
  if go ~= nil then
    GameObject.Destroy(go)
    go = nil
  end
end

local function reset_trans_pos(trans)
  trans = UIUtil.find_rect_trans(trans)
  if is_null(trans) then
    return
  end
  trans:SetLocalPosition(0, 0, 0)
  trans:SetLocalScale(1, 1, 1)
  trans:SetOffsetMax(0, 0)
  trans:SetOffsetMin(0, 0)
end

local function set_camera_active(state)
end

local function get_camera_active()
  return true
end

local function load_prefab_set_parent(go, parent, name, is_hide)
  local go_ins = GameObject.Instantiate(go)
  if string.is_valid(name) then
    go_ins.name = name
  end
  local target_trans = go_ins.transform
  target_trans:SetParentAndReset(parent)
  go_ins:SetActive(is_hide == nil or not is_hide)
  return go_ins
end

local function get_vfx_min_child_local_z(root_trans)
  if is_null(root_trans) then
    return 0
  end
  local min_z = 0
  local stack = {}
  for i = 0, root_trans.childCount - 1 do
    table.insert(stack, root_trans:GetChild(i))
  end
  while 0 < #stack do
    local child_trans = table.remove(stack)
    local local_pos = root_trans:InverseTransformPoint(child_trans.position)
    if min_z > local_pos.z then
      min_z = local_pos.z
    end
    for i = 0, child_trans.childCount - 1 do
      table.insert(stack, child_trans:GetChild(i))
    end
  end
  return min_z
end

local function get_vfx_avg_child_local_y(root_trans)
  if is_null(root_trans) then
    return 0
  end
  local sum_y = 0
  local count = 0
  local stack = {}
  for i = 0, root_trans.childCount - 1 do
    table.insert(stack, root_trans:GetChild(i))
  end
  while 0 < #stack do
    local child_trans = table.remove(stack)
    local local_pos = root_trans:InverseTransformPoint(child_trans.position)
    sum_y = sum_y + local_pos.y
    count = count + 1
    for i = 0, child_trans.childCount - 1 do
      table.insert(stack, child_trans:GetChild(i))
    end
  end
  if count == 0 then
    return 0
  end
  return sum_y / count
end

local function set_go_layer_recursive(go, layer)
  if is_null(go) then
    return
  end
  go.layer = layer
  local trans = go.transform
  for i = 0, trans.childCount - 1 do
    set_go_layer_recursive(trans:GetChild(i).gameObject, layer)
  end
end

local function setup_camera_screen_particles(go, auto_play)
  if is_null(go) then
    return
  end
  if auto_play == nil then
    auto_play = true
  end
  local simulation_space = CS.UnityEngine.ParticleSystemSimulationSpace.Local
  local stop_behavior = CS.UnityEngine.ParticleSystemStopBehavior.StopEmittingAndClear
  local ps_type = typeof(CS.UnityEngine.ParticleSystem)
  local systems = go:GetComponentsInChildren(ps_type, true)
  for i = 0, systems.Length - 1 do
    local ps = systems[i]
    local main = ps.main
    local status, err = pcall(function()
      main.simulationSpace = simulation_space
    end)
    if not status then
      Logger.LogWarning("Cannot set simulationSpace on ParticleSystem: " .. tostring(err))
    end
    ps:Clear(true)
    if auto_play then
      ps:Play(true)
    else
      ps:Stop(true, stop_behavior)
    end
  end
end

local function calc_main_camera_vfx_forward_z(root_trans, opts)
  opts = opts or {}
  local target_z = opts.target_z or MAIN_CAMERA_SCREEN_VFX_TARGET_Z
  local min_z = get_vfx_min_child_local_z(root_trans)
  if target_z <= min_z then
    return 0
  end
  return target_z - min_z + (opts.forward_margin or 0)
end

local function attach_go_to_main_camera(go, opts)
  opts = opts or {}
  if is_null(go) then
    return false
  end
  local camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  if is_null(camera) then
    return false
  end
  local trans = go.transform
  local scale = opts.scale or 1
  trans:SetParent(camera.transform)
  trans.localPosition = Vector3(0, 0, 0)
  trans.localEulerAngles = Vector3(0, 0, 0)
  trans.localScale = Vector3(scale, scale, scale)
  local forward_z = opts.forward_local_z
  if forward_z == nil then
    forward_z = calc_main_camera_vfx_forward_z(trans, opts)
  end
  local offset_y = opts.offset_y or 0
  if opts.auto_center_y then
    offset_y = offset_y - get_vfx_avg_child_local_y(trans)
  end
  trans.localPosition = Vector3(0, offset_y, forward_z)
  set_go_layer_recursive(go, MAIN_CAMERA_SCREEN_VFX_LAYER)
  setup_camera_screen_particles(go, opts.auto_play)
  return true
end

local function spawn_main_camera_vfx(asset_path, opts)
  if not string.is_valid(asset_path) then
    return nil
  end
  local go, handle = CsUIUtil.LoadPrefab(asset_path, nil, 0)
  if is_null(go) then
    return nil
  end
  if not attach_go_to_main_camera(go, opts) then
    CsUIUtil.DismissResource(handle)
    GameObject.Destroy(go)
    return nil
  end
  _main_camera_vfx_handles[go] = handle
  return go
end

local function recycle_main_camera_vfx(go)
  if go == nil then
    return
  end
  local handle = _main_camera_vfx_handles[go]
  _main_camera_vfx_handles[go] = nil
  if handle and handle ~= 0 then
    CsUIUtil.DismissResource(handle)
  end
  if not is_null(go) then
    GameObject.Destroy(go)
  end
end

local function replay_main_camera_vfx(go)
  if is_null(go) then
    return false
  end
  setup_camera_screen_particles(go, true)
  return true
end

local function set_text_color(trans, color)
  local ui_text = find_text(trans, nil)
  if not is_null(ui_text) then
    if type(color) == "string" then
      ui_text.color = ColorUtil.get_color(color)
    elseif color ~= nil then
      ui_text.color = color
    end
  end
end

local function set_image_color(img, color)
  if is_null(img) then
    Logger.LogError("图片不存在, 无法设置颜色!!!")
    return
  end
  if img.color == nil then
    img = find_image(img, nil)
  end
  if not is_null(img) then
    if type(color) == "string" then
      img.color = ColorUtil.get_color(color)
    elseif color ~= nil then
      img.color = color
    end
  end
end

local function set_image_material(img, mat)
  if img == nil then
    img = find_image(img, nil)
  end
  img.material = mat
end

local function set_toggle_ison(trans, ison)
  assert(not_null(trans), "set_toggle_ison trans null")
  local toggle = trans:GetComponent(typeof(ToggleEx))
  assert(not_null(toggle), "set_toggle_ison toggle null")
  if toggle ~= nil then
    toggle.isOn = ison
  end
end

local function set_drop_down_options(drop_down, options)
  if drop_down == nil then
    drop_down = find_drop_down(drop_down, nil)
  end
  drop_down:SetOptions(options)
end

local function world_to_ui(x, y, z)
  return CsUIUtil.WorldToUI(CsGameplayUtilitiesCameraUtil.GetMainCamera(), UIManagerInstance:get_canvas(), x, y, z)
end

local function show_tips(txt)
  EventCenter.Broadcast(EventID.LuaShowTips, txt)
end

local function show_tips_by_text_id(txt_id, ...)
  if string.is_valid(txt_id) then
    local txt = UIUtil.get_text_by_id(txt_id, ...)
    EventCenter.Broadcast(EventID.LuaShowTips, txt)
  end
end

local default_name_rule_tips = {
  empty = "Name_Is_Null",
  illegal = "Name_Illegal_Character",
  too_long = "Name_Is_Too_Long",
  pure_digit = "Common_Character_Limit"
}
local pure_digit_max_count = 6

local function get_name_rule_fail_key(name, max_count)
  local trimmed = string.match(name or "", "^%s*(.-)%s*$")
  local count = CsUIUtil.GetStringCount(trimmed)
  if count == 0 then
    return "empty"
  end
  if CsUIUtil.IsTextValid(trimmed) ~= 0 then
    return "illegal"
  end
  if max_count < count then
    return "too_long"
  end
  if CsUIUtil.IsPureDigitsOverLimit(trimmed, pure_digit_max_count) then
    return "pure_digit"
  end
  return nil
end

local function check_name_rule(name, max_count, tips)
  local fail_key = get_name_rule_fail_key(name, max_count)
  if fail_key == nil then
    return true
  end
  local tip_id = tips and tips[fail_key] or default_name_rule_tips[fail_key]
  show_tips_by_text_id(tip_id)
  return false
end

local function limit_pure_digit_input(input_field, max_digits)
  local is_editing = input_field.isFocused or input_field.NativeEditActive
  if not is_editing then
    return
  end
  if input_field.IsBatchAppending then
    return
  end
  local text = input_field.text
  local truncated = CsUIUtil.TruncatePureDigits(text, max_digits or pure_digit_max_count)
  if truncated == text then
    return
  end
  input_field.text = truncated
  input_field:NotifyLimitReached()
end

local function bind_pure_digit_limit(input_field, max_digits)
  local function listener()
    limit_pure_digit_input(input_field, max_digits)
  end
  
  input_field.onValueChanged:AddListener(listener)
  return listener
end

local function unbind_pure_digit_limit(input_field, listener)
  if is_null(input_field) or listener == nil then
    return
  end
  input_field.onValueChanged:RemoveListener(listener)
end

local function layout_text_filter(text)
  if not text then
    return text
  end
  if text and text.ToStringExplicit then
    text = text:ToStringExplicit()
  end
  return TextMapUtils.LayoutTextFilter(text)
end

local function get_scroll_view_move_value(item_pos_y, rect_item_parent, scroll_view_y, item_y)
  local rect_item_parent_y = rect_item_parent.anchoredPosition.y
  local rect_item_parent_height = rect_item_parent.rect.height
  local pos_dif_value = item_pos_y + rect_item_parent_y + scroll_view_y - item_y - item_y * 0.5
  local move_value = rect_item_parent_y
  if pos_dif_value < 0 then
    move_value = rect_item_parent_y - pos_dif_value
    if rect_item_parent_height < move_value then
      move_value = rect_item_parent_height
    end
  elseif item_y < pos_dif_value then
    move_value = item_y - pos_dif_value + rect_item_parent_y
    if move_value < 0 then
      move_value = 0
    end
  end
  return move_value
end

local function get_scroll_view_move_value_x(item_pos_x, rect_item_parent, scroll_view_x, item_x)
  local rect_item_parent_x = rect_item_parent.anchoredPosition.x
  local rect_item_parent_width = rect_item_parent.rect.width
  local pos_dif_value = item_pos_x + rect_item_parent_x + scroll_view_x - item_x
  local move_value = rect_item_parent_x
  if pos_dif_value < 0 then
    move_value = rect_item_parent_x - pos_dif_value
    if rect_item_parent_width < move_value then
      move_value = rect_item_parent_width
    end
  elseif item_x < pos_dif_value then
    move_value = item_x - pos_dif_value + rect_item_parent_x
    if move_value < 0 then
      move_value = 0
    end
  end
  return -move_value
end

local function do_anim_txt_number_add(txt, cur_number, to_number, timer, call_back)
  return DOTween.To(function(value)
    if is_null(txt) == false then
      UIUtil.set_text(txt, math.ceil(value))
    end
  end, cur_number, to_number, timer or 1):OnComplete(function()
    if call_back then
      call_back()
    end
  end)
end

local function do_anim_txt_number_ex(txt, cur_number, to_number, timer, str, call_back)
  return DOTween.To(function(value)
    if is_null(txt) == false then
      UIUtil.set_text(txt, string.format(str, math.ceil(value)))
    end
  end, cur_number, to_number, timer or 1):OnComplete(function()
    if call_back then
      call_back()
    end
  end)
end

local function do_anim_txt_number_roll(txt, from_number, to_number, timer, digit_delay, call_back, ease)
  if is_null(txt) == false then
    txt:RollToValue(from_number, to_number, timer or 1, digit_delay or 0.1, call_back, ease or Ease.Linear)
  end
end

local function stop_anim_txt_number_roll(txt)
  if is_null(txt) == false then
    txt:StopRoll()
  end
end

local function dt_to_anim(cur_number, to_number, timer, update_callback, callback)
  return DOTween.To(function(value)
    if update_callback ~= nil then
      update_callback(value)
    end
  end, cur_number, to_number, timer or 1):OnComplete(function()
    if callback then
      callback()
    end
  end)
end

local function mouse_position_to_ui(offset_y, offset_x)
  local point = Vector2(InputUtil.mousePosition.x, InputUtil.mousePosition.y)
  local _, pos = CS.UnityEngine.RectTransformUtility.ScreenPointToLocalPointInRectangle(UIManagerInstance.canvas_rect, point, UIManagerInstance.ui_camera)
  if offset_y ~= nil then
    pos.y = pos.y + offset_y
  end
  if offset_x ~= nil then
    pos.x = pos.x + offset_x
  end
  return pos
end

local function calculate_day_difference(timestamp1, timestamp2)
  local date1 = os.date("*t", timestamp1)
  local date2 = os.date("*t", timestamp2)
  local time1 = os.time({
    year = date1.year,
    month = date1.month,
    day = date1.day
  })
  local time2 = os.time({
    year = date2.year,
    month = date2.month,
    day = date2.day
  })
  local difference_in_days = os.difftime(time2, time1) / 86400
  return math.abs(math.floor(difference_in_days))
end

local LEFT_TIME_FORMAT_RULES = {
  {
    86400,
    "Common_LeftTime_DayHour",
    function(s)
      return math.floor(s / 86400), math.floor(s % 86400 / 3600)
    end,
    "Common_LeftTime_Day",
    function(s)
      return math.floor(s / 86400)
    end
  },
  {
    3600,
    "Common_LeftTime_HourMinute",
    function(s)
      return math.floor(s / 3600), math.floor(s % 3600 / 60)
    end,
    "Common_LeftTime_Hour",
    function(s)
      return math.floor(s / 3600)
    end
  },
  {
    60,
    "Common_LeftTime_Minute",
    function(s)
      return math.floor(s / 60)
    end
  },
  {
    0,
    "Common_LeftTime_LessOneMinute",
    function(_)
      return
    end
  }
}

local function format_left_time(seconds)
  seconds = math.max(0, math.floor(tonumber(seconds) or 0))
  for _, rule in ipairs(LEFT_TIME_FORMAT_RULES) do
    if seconds >= rule[1] then
      if rule[4] ~= nil then
        local primary, secondary = rule[3](seconds)
        if secondary == 0 then
          return get_text_by_id(rule[4], rule[5](seconds))
        end
        return get_text_by_id(rule[2], primary, secondary)
      end
      return get_text_by_id(rule[2], rule[3](seconds))
    end
  end
  return ""
end

local function get_confirm_popup()
  local popup = {}
  popup.data = {}
  
  function popup:set_texts(info, yes, no, title)
    if self.data then
      self.data.info_txt = info
      self.data.yes_txt = yes
      self.data.no_txt = no
      self.data.title_txt = title
    end
  end
  
  function popup:set_callbacks(yes, no, close, countdown)
    if self.data then
      self.data.yes_callback = yes
      self.data.no_callback = no
      self.data.close_callback = close
      self.data.countdown_callback = countdown
    end
  end
  
  function popup:set_item(icon_path, current_number, max_number, icon_info)
    if self.data then
      self.data.icon_path = icon_path
      self.data.current_number = current_number
      self.data.max_number = max_number
      self.data.icon_info = icon_info
    end
  end
  
  function popup:set_countdown(countdown_time)
    if self.data then
      self.data.countdown_time = countdown_time
    end
  end
  
  function popup:set_countdown_text(gen_func)
    if self.data then
      self.data.countdown_text_func = gen_func
    end
  end
  
  function popup:set_style(style)
    if self.data then
      self.data.style = style
    end
  end
  
  function popup:set_only_cancel(only_cancel)
    if self.data then
      self.data.only_cancel = only_cancel
    end
  end
  
  function popup:set_force_confirm(force)
    if self.data then
      self.data.force_confirm = force
    end
  end
  
  function popup:set_priority_confirm(priority)
    if self.data then
      self.data.priority_confirm = priority == true
    end
  end
  
  function popup:set_currency_type(...)
    if self.data then
      self.data.currency_types = {
        ...
      }
    end
  end
  
  function popup:show()
    if self.data then
      local guid = UIManagerInstance:open("UI/ConfirmDialog", self.data)
      return guid
    end
  end
  
  function popup:show_unique()
    if self.data then
      local class_name = "UI/UniqueConfirmDialog"
      local target = UIManagerInstance:get_window_by_class(class_name)
      if target and target.is_showing and target:is_showing() then
        target:close_callback()
      end
      local guid = UIManagerInstance:open(class_name, self.data)
      return guid
    end
  end
  
  return popup
end

local function get_ui_global_scale(rect_trans)
  local global_scale = rect_trans.localScale
  return global_scale, global_scale.x, global_scale.y, global_scale.z
end

local function calc_aligned_local_position(target_trans, anchor_trans, axes, offset)
  if is_null(target_trans) or is_null(anchor_trans) then
    return nil
  end
  axes = axes or "x"
  local world_pos = anchor_trans.position
  local parent = target_trans.parent
  local anchor_local = not_null(parent) and parent:InverseTransformPoint(world_pos) or world_pos
  local cur = target_trans.localPosition
  local nx = string.find(axes, "x", 1, true) and anchor_local.x or cur.x
  local ny = string.find(axes, "y", 1, true) and anchor_local.y or cur.y
  local nz = string.find(axes, "z", 1, true) and anchor_local.z or cur.z
  if offset then
    nx = nx + offset.x
    ny = ny + offset.y
    nz = nz + offset.z
  end
  return Vector3(nx, ny, nz)
end

local function align_local_to_anchor(target_trans, anchor_trans, axes, offset)
  local pos = calc_aligned_local_position(target_trans, anchor_trans, axes, offset)
  if not pos then
    return false
  end
  target_trans.localPosition = pos
  return true
end

UIUtil.world_to_ui = world_to_ui
UIUtil.get_child = get_child
UIUtil.remove_all_child = remove_all_child
UIUtil.get_child_cmpt = get_child_cmpt
UIUtil.find_cmpt = find_cmpt
UIUtil.find_cmpts = find_cmpts
UIUtil.find_trans = find_trans
UIUtil.find_gameobject = find_gameobject
UIUtil.find_rect_trans = find_rect_trans
UIUtil.find_text = find_text
UIUtil.find_image = find_image
UIUtil.find_button = find_button
UIUtil.find_button_ex = find_button_ex
UIUtil.find_toggle = find_toggle
UIUtil.find_toggle_ex = find_toggle_ex
UIUtil.find_input = find_input
UIUtil.find_slider = find_slider
UIUtil.find_scroll_rect = find_scroll_rect
UIUtil.find_animation = find_animation
UIUtil.find_animator = find_animator
UIUtil.find_red_point_container = find_red_point_container
UIUtil.play_phrase_point = play_phrase_point
UIUtil.find_drop_down = find_drop_down
UIUtil.find_ui_state_group = find_ui_state_group
UIUtil.find_canvas_group = find_canvas_group
UIUtil.set_child_active = set_child_active
UIUtil.set_active = set_active
UIUtil.set_light_active = set_light_active
UIUtil.set_text = set_text
UIUtil.set_text_with_dynamic_sprite = set_text_with_dynamic_sprite
UIUtil.set_text_by_id = set_text_by_id
UIUtil.is_valid_text_id = is_valid_text_id
UIUtil.get_text_by_id = get_text_by_id
UIUtil.handle_text = handle_text
UIUtil.set_image = set_image
UIUtil.set_number_image = set_number_image
UIUtil.get_sprite_number_text = get_sprite_number_text
UIUtil.set_sprite_number_text = set_sprite_number_text
UIUtil.set_player_avatar = set_player_avatar
UIUtil.get_sprite = get_sprite
UIUtil.set_image_by_id = set_image_by_id
UIUtil.set_text_color = set_text_color
UIUtil.set_image_color = set_image_color
UIUtil.set_image_material = set_image_material
UIUtil.set_toggle_ison = set_toggle_ison
UIUtil.set_drop_down_options = set_drop_down_options
UIUtil.reset_trans_pos = reset_trans_pos
UIUtil.get_camera_active = get_camera_active
UIUtil.set_camera_active = set_camera_active
UIUtil.attach_go_to_main_camera = attach_go_to_main_camera
UIUtil.spawn_main_camera_vfx = spawn_main_camera_vfx
UIUtil.recycle_main_camera_vfx = recycle_main_camera_vfx
UIUtil.replay_main_camera_vfx = replay_main_camera_vfx
UIUtil.load_prefab_set_parent = load_prefab_set_parent
UIUtil.destroy_go = destroy_go
UIUtil.show_tips = show_tips
UIUtil.show_tips_by_text_id = show_tips_by_text_id
UIUtil.check_name_rule = check_name_rule
UIUtil.limit_pure_digit_input = limit_pure_digit_input
UIUtil.bind_pure_digit_limit = bind_pure_digit_limit
UIUtil.unbind_pure_digit_limit = unbind_pure_digit_limit
UIUtil.get_scroll_view_move_value = get_scroll_view_move_value
UIUtil.get_scroll_view_move_value_x = get_scroll_view_move_value_x
UIUtil.do_anim_txt_number_add = do_anim_txt_number_add
UIUtil.do_anim_txt_number_ex = do_anim_txt_number_ex
UIUtil.do_anim_txt_number_roll = do_anim_txt_number_roll
UIUtil.stop_anim_txt_number_roll = stop_anim_txt_number_roll
UIUtil.dt_to_anim = dt_to_anim
UIUtil.mouse_position_to_ui = mouse_position_to_ui
UIUtil.get_mono_binder_field = get_mono_binder_field
UIUtil.calculate_day_difference = calculate_day_difference
UIUtil.format_left_time = format_left_time
UIUtil.get_confirm_popup = get_confirm_popup
UIUtil.get_ui_global_scale = get_ui_global_scale
UIUtil.get_material = get_material
UIUtil.layout_text_filter = layout_text_filter
UIUtil.calc_aligned_local_position = calc_aligned_local_position
UIUtil.align_local_to_anchor = align_local_to_anchor
local StringBuffer = {}
StringBuffer.__index = StringBuffer
local _string_buffer_pool = {}
local _pool_size = 0
local _max_pool_size = 16

function StringBuffer.new()
  local instance
  if 0 < _pool_size then
    instance = _string_buffer_pool[_pool_size]
    _string_buffer_pool[_pool_size] = nil
    _pool_size = _pool_size - 1
    instance:clear()
  else
    instance = setmetatable({
      _parts = {},
      _len = 0
    }, StringBuffer)
  end
  return instance
end

function StringBuffer:append(str)
  if str ~= nil then
    self._len = self._len + 1
    self._parts[self._len] = tostring(str)
  end
  return self
end

function StringBuffer:append_format(fmt, ...)
  self._len = self._len + 1
  self._parts[self._len] = string.format(fmt, ...)
  return self
end

function StringBuffer:append_all(...)
  local args = {
    ...
  }
  for i = 1, #args do
    if args[i] ~= nil then
      self._len = self._len + 1
      self._parts[self._len] = tostring(args[i])
    end
  end
  return self
end

function StringBuffer:clear()
  for i = 1, self._len do
    self._parts[i] = nil
  end
  self._len = 0
end

function StringBuffer:length()
  return self._len
end

function StringBuffer:to_string(separator)
  if self._len == 0 then
    return ""
  end
  return table.concat(self._parts, separator, 1, self._len)
end

function StringBuffer:to_string_and_release(separator)
  local result = self:to_string(separator)
  self:release()
  return result
end

function StringBuffer:release()
  if _pool_size < _max_pool_size then
    self:clear()
    _pool_size = _pool_size + 1
    _string_buffer_pool[_pool_size] = self
  end
end

local function get_coin_exchange_ratio(target_coin_id, const_coin_id)
  local cfg = common_ui_module:get_coin_exchange_cfg(target_coin_id, const_coin_id)
  if is_null(cfg) then
    return 0, 0
  end
  local rate = cfg.exchangerate or 0
  if rate <= 0 then
    return 0, 0
  end
  if 1 <= rate then
    return math.floor(rate + 0.5), 1
  else
    return 1, math.floor(1 / rate + 0.5)
  end
end

local function get_exchange_cost_for_lack(lack_coin_id, lack_num, const_coin_id)
  local cost_step, target_per_step = get_coin_exchange_ratio(lack_coin_id, const_coin_id)
  lack_num = math.max(lack_num or 0, 0)
  if cost_step <= 0 or target_per_step <= 0 or lack_num <= 0 then
    return 0
  end
  local deals = math.ceil(lack_num / target_per_step)
  return deals * cost_step
end

local function utc_iso_to_server_time_str(iso)
  if iso == nil or iso == "" then
    return ""
  end
  local y, mo, d, h, mi, s = iso:match("(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
  if y == nil then
    return iso
  end
  y, mo, d, h, mi, s = tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), tonumber(s)
  if mo <= 2 then
    y = y - 1
  end
  local era = math.floor((0 <= y and y or y - 399) / 400)
  local yoe = y - era * 400
  local doy = math.floor((153 * (2 < mo and mo - 3 or mo + 9) + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  local utc_sec = (era * 146097 + doe - 719468) * 86400 + h * 3600 + mi * 60 + s
  local dt = TimeUtil.ChangeServerUtcTimeToServerLocalTime(utc_sec)
  return string.format("%04d-%02d-%02d %02d:%02d:%02d", dt.Year, dt.Month, dt.Day, dt.Hour, dt.Minute, dt.Second)
end

local function is_us_country()
  return AccountData.instance.country == "US"
end

UIUtil.get_coin_exchange_ratio = get_coin_exchange_ratio
UIUtil.get_exchange_cost_for_lack = get_exchange_cost_for_lack
UIUtil.utc_iso_to_server_time_str = utc_iso_to_server_time_str
UIUtil.is_us_country = is_us_country
UIUtil.StringBuffer = StringBuffer
return UIUtil
