ObsUI = ObsUI or {}
local M = ObsUI

local function find_window(class)
  local st = UIManagerInstance ~= nil and UIManagerInstance._window_stack or nil
  if st == nil then
    return nil
  end
  for i = #st, 1, -1 do
    local w = st[i]
    if w ~= nil and w.class_name == class then
      return w
    end
  end
  return nil
end

local function find_suit_cls(suit_id)
  local win = find_window("AppearancePage")
  if win == nil or win._suit_panel == nil then
    return nil
  end
  local items = win._suit_panel._tbl_items
  if items == nil then
    return nil
  end
  for _, cls in pairs(items) do
    local ok, sd = pcall(function()
      if cls ~= nil and cls.get_suit_data ~= nil then
        return cls:get_suit_data()
      end
      return nil
    end)
    if ok and sd ~= nil and sd.suitId == suit_id then
      return cls
    end
  end
  return nil
end

local function b(v)
  if v then
    return 1
  end
  return 0
end

local function click_btn(btn)
  if btn == nil then
    return 0
  end
  local okT = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsUIClick
  end)
  if okT then
    local okC, r = pcall(function()
      return CS.miHoYo.HYG.Observable.ObsUIClick.Click(btn.gameObject)
    end)
    return b(okC and r == true)
  end
  local ok = pcall(function()
    btn.onClick:Invoke()
  end)
  return b(ok)
end

local function click_go(go)
  if go == nil then
    return 0
  end
  local okC, r = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsUIClick.Click(go)
  end)
  return b(okC and r == true)
end

function M.window_on_stack(class)
  return b(find_window(class) ~= nil)
end

function M.open_window(class)
  if UIManagerInstance == nil then
    return 0
  end
  UIManagerInstance:open(class, {})
  return 1
end

function M.window_btn_click(class, field)
  local w = find_window(class)
  if w == nil then
    return 0
  end
  local btn = w[field]
  if btn == nil then
    return 0
  end
  return click_btn(btn)
end

function M.suit_found(suit_id)
  return b(find_suit_cls(suit_id) ~= nil)
end

function M.suit_visible(suit_id)
  local cls = find_suit_cls(suit_id)
  return b(cls ~= nil and cls.is_active == true)
end

function M.suit_worn(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil then
    return -1
  end
  return b(cls:is_worn())
end

function M.suit_cur_state(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil or cls._ui_start_group_worn == nil then
    return -2
  end
  return cls._ui_start_group_worn.CurState
end

function M.suit_click(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil then
    return 0
  end
  return click_btn(cls:get_btn())
end

function M.suit_wear(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil then
    return 0
  end
  if cls:is_worn() then
    return 1
  end
  return click_btn(cls:get_btn())
end

function M.suit_takeoff(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil then
    return 0
  end
  if not cls:is_worn() then
    return 1
  end
  return click_btn(cls:get_btn())
end

local function find_cloth_cls(cfg_id)
  local win = find_window("AppearancePage")
  if win == nil or win._clothing_panel == nil then
    return nil
  end
  local items = win._clothing_panel._tbl_items
  if items == nil then
    return nil
  end
  for _, cls in pairs(items) do
    local ok, id = pcall(function()
      if cls ~= nil and cls.get_cfg_id ~= nil then
        return cls:get_cfg_id()
      end
      return nil
    end)
    if ok and id == cfg_id then
      return cls
    end
  end
  return nil
end

function M.cloth_found(cfg_id)
  return b(find_cloth_cls(cfg_id) ~= nil)
end

function M.cloth_worn(cfg_id)
  local cls = find_cloth_cls(cfg_id)
  if cls == nil then
    return -1
  end
  return b(cls:is_worn())
end

function M.cloth_click(cfg_id)
  local cls = find_cloth_cls(cfg_id)
  if cls == nil then
    return 0
  end
  return click_btn(cls:get_btn())
end

function M.suit_select(suit_id)
  local cls = find_suit_cls(suit_id)
  if cls == nil then
    return 0
  end
  local btn = cls:get_btn()
  if btn == nil then
    return 0
  end
  local es = CS.UnityEngine.EventSystems.EventSystem.current
  if es == nil then
    return 0
  end
  local ok = pcall(function()
    es:SetSelectedGameObject(btn.gameObject)
  end)
  if not ok then
    return 0
  end
  local okeq, eq = pcall(function()
    return es.currentSelectedGameObject == btn.gameObject
  end)
  return b(okeq and eq)
end

function M.pose_queued()
  local w = find_window("AppearancePage")
  return b(w ~= nil and w._is_update_pose == true)
end

function M.sel_item_name()
  local w = find_window("AppearancePage")
  if w == nil or w._cur_select_item_name == nil then
    return ""
  end
  return tostring(w._cur_select_item_name)
end

local function find_bag_page()
  return find_window("NewPacketPage")
end

local function bag_grid(n)
  local page = find_bag_page()
  if page == nil or page.common_bag_panel == nil then
    return nil
  end
  local lst = page.common_bag_panel._lst_cur_show_data
  if lst == nil then
    return nil
  end
  local idx = tonumber(n) or 1
  if idx < 1 then
    idx = 1
  end
  return lst[idx], page
end

function M.bag_on_stack()
  return b(find_bag_page() ~= nil)
end

function M.bag_guid(n)
  local cell = bag_grid(n)
  if cell == nil then
    return -1
  end
  if cell.guid == nil or cell.guid <= 0 then
    return -1
  end
  return cell.guid
end

function M.bag_cfg_id(n)
  local cell = bag_grid(n)
  if cell == nil then
    return -1
  end
  if cell.guid == nil or cell.guid <= 0 then
    return -1
  end
  local ok, it = pcall(function()
    return CsPacketModuleUtil.GetItemByGUID(cell.guid)
  end)
  if not ok or it == nil then
    return -1
  end
  return it.ConFigID or -1
end

local function find_go_path(root, path)
  if root == nil or path == nil or path == "" then
    return nil
  end
  local cur = root.transform
  for seg in string.gmatch(path, "[^/]+") do
    if cur == nil then
      return nil
    end
    local nxt = cur:Find(seg)
    if nxt == nil then
      return nil
    end
    cur = nxt
  end
  return cur
end

local function control_text(t)
  local ok, txt = pcall(function()
    local uiText = t:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
    if uiText ~= nil then
      return uiText.text
    end
    return nil
  end)
  if ok and txt ~= nil and txt ~= "" then
    return txt
  end
  local ok2, txt2 = pcall(function()
    local tmp = t:GetComponentInChildren(typeof(CS.TMPro.TextMeshProUGUI), true)
    if tmp ~= nil then
      return tmp.text
    end
    return nil
  end)
  if ok2 and txt2 ~= nil and txt2 ~= "" then
    return txt2
  end
  return nil
end

local function control_sprite(t)
  local ok, sp = pcall(function()
    local img = t:GetComponentInChildren(typeof(CS.UnityEngine.UI.Image), true)
    if img ~= nil and img.sprite ~= nil then
      return img.sprite.name
    end
    local raw = t:GetComponentInChildren(typeof(CS.UnityEngine.UI.RawImage), true)
    if raw ~= nil and raw.texture ~= nil then
      return raw.texture.name
    end
    return nil
  end)
  if ok and sp ~= nil and sp ~= "" then
    return sp
  end
  return nil
end

local function find_all_by_name(root, go_name)
  if root == nil or go_name == nil or go_name == "" then
    return {}
  end
  local clone_name = tostring(go_name) .. "(Clone)"
  local out = {}
  local queue = {root}
  local head = 1
  while head <= #queue do
    local t = queue[head]
    head = head + 1
    local btn = t:GetComponent(typeof(CS.UnityEngine.UI.Button))
    local tog = btn or t:GetComponent(typeof(CS.UnityEngine.UI.Toggle))
    if tog ~= nil and t.gameObject.activeInHierarchy and (t.name == go_name or t.name == clone_name) then
      out[#out + 1] = {
        t = t,
        comp = tog,
        is_btn = btn ~= nil,
        text = control_text(t),
        sprite = control_sprite(t)
      }
    end
    for i = 0, t.childCount - 1 do
      queue[#queue + 1] = t:GetChild(i)
    end
  end
  return out
end

local function find_button_by_text(root, want_text)
  if root == nil or want_text == nil or want_text == "" then
    return nil, false
  end
  local queue = {root}
  local head = 1
  local trimmed = want_text:match("^%s*(.-)%s*$")
  while head <= #queue do
    local t = queue[head]
    head = head + 1
    local btn = t:GetComponent(typeof(CS.UnityEngine.UI.Button))
    local tog = btn or t:GetComponent(typeof(CS.UnityEngine.UI.Toggle))
    if tog ~= nil and t.gameObject.activeInHierarchy then
      local tx = control_text(t)
      if tx ~= nil and (tx == want_text or tx:match("^%s*(.-)%s*$") == trimmed) then
        return tog, btn ~= nil
      end
    end
    for i = 0, t.childCount - 1 do
      queue[#queue + 1] = t:GetChild(i)
    end
  end
  return nil, false
end

local function find_button_by_name(root, btn_name)
  if root == nil or btn_name == nil or btn_name == "" then
    return nil
  end
  local clone_name = tostring(btn_name) .. "(Clone)"
  local queue = {root}
  local head = 1
  while head <= #queue do
    local t = queue[head]
    head = head + 1
    local btn = t:GetComponent(typeof(CS.UnityEngine.UI.Button))
    if btn ~= nil and (t.name == btn_name or t.name == clone_name) and t.gameObject.activeInHierarchy then
      return btn
    end
    for i = 0, t.childCount - 1 do
      queue[#queue + 1] = t:GetChild(i)
    end
  end
  local c = find_button_by_text(root, btn_name)
  if c ~= nil then
    return c
  end
  return nil
end

local function ui_canvas()
  if UIManagerInstance == nil or UIManagerInstance._ui_root == nil then
    return nil
  end
  local ok, t = pcall(function()
    return UIManagerInstance._ui_root.transform
  end)
  if not ok or t == nil then
    return nil
  end
  local okc, canvas = pcall(function()
    return t:Find("Canvas")
  end)
  if not okc or canvas == nil then
    return nil
  end
  return canvas
end

local function ui_layer_root(layer)
  local canvas = ui_canvas()
  if canvas == nil then
    return nil
  end
  if layer == nil or layer == "" then
    return canvas
  end
  local ok, lg = pcall(function()
    return canvas:Find(layer)
  end)
  if not ok or lg == nil then
    return nil
  end
  return lg
end

function M.bag_click(n)
  local page = find_bag_page()
  if page == nil or page.common_bag_panel == nil then
    return -1
  end
  local root = ui_layer_root("PageLayer")
  if root == nil then
    return -1
  end
  local btn = find_button_by_name(root, tostring(n))
  if btn == nil then
    return -1
  end
  return click_btn(btn)
end

local function ui_collect(layer)
  local root = ui_layer_root(layer)
  if root == nil then
    return nil
  end
  local out = {}
  local queue = {root}
  local head = 1
  while head <= #queue do
    local t = queue[head]
    head = head + 1
    if t.gameObject.activeInHierarchy then
      local btn = t:GetComponent(typeof(CS.UnityEngine.UI.Button))
      local tg = t:GetComponent(typeof(CS.UnityEngine.UI.Toggle))
      local inp = t:GetComponent(typeof(CS.UnityEngine.UI.InputField))
      local typ
      if btn ~= nil then
        typ = "Button"
      elseif tg ~= nil then
        typ = "Toggle"
      elseif inp ~= nil then
        typ = "InputField"
      end
      if typ ~= nil then
        local nm = t.name
        if 48 < #nm then
          nm = nm:sub(1, 48) .. "…"
        end
        local tx = control_text(t)
        if tx ~= nil and 48 < #tx then
          tx = tx:sub(1, 48) .. "…"
        end
        out[#out + 1] = {
          name = nm,
          type = typ,
          text = tx
        }
      end
      for i = 0, t.childCount - 1 do
        queue[#queue + 1] = t:GetChild(i)
      end
    end
  end
  return out
end

local function default_layer(layer)
  if layer == nil or layer == "" then
    return "PageLayer"
  end
  if layer == "all" or layer == "*" then
    return ""
  end
  return layer
end

local function ui_collect_layers(layer)
  local src = tostring(layer or "")
  if src:find("[,/]") then
    local items = {}
    local root_found = false
    for name in string.gmatch(src, "[^,/]+") do
      name = name:match("^%s*(.-)%s*$")
      if name ~= "" then
        local got = ui_collect(name)
        if got ~= nil then
          root_found = true
          for _, it in ipairs(got) do
            items[#items + 1] = it
          end
        end
      end
    end
    if 0 < #items then
      return items, nil
    end
    if root_found then
      return nil, "（" .. src .. " 当前无可交互 UI——页面切换中/控件未激活？可用: PageLayer，DialogLayer，InfoLayer，TipLayer，TopLayer，SceneLayer）"
    end
    return nil, "（找不到分层根: " .. src .. "；可用: PageLayer，DialogLayer，InfoLayer，TipLayer，TopLayer，SceneLayer）"
  end
  local want = default_layer(src)
  local items = ui_collect(want)
  if items == nil then
    return nil, "（找不到分层根: " .. tostring(want or "PageLayer") .. "；可用: PageLayer，DialogLayer，InfoLayer，TipLayer，TopLayer，SceneLayer）"
  end
  return items, nil
end

function M.ui_list(layer)
  local items, err = ui_collect_layers(layer)
  if err ~= nil then
    return nil, err
  end
  if #items == 0 then
    return nil, "（该分层当前无可交互 UI——页签/层名对吗？）"
  end
  local names = {}
  for i = 1, #items do
    names[i] = items[i].name
  end
  local cap = math.min(#names, 50)
  local out = {}
  for i = 1, cap do
    out[#out + 1] = names[i]
  end
  if cap < #names then
    out[#out + 1] = "…(+" .. #names - cap .. " more)"
  end
  return table.concat(out, ",")
end

function M.ui_list_lines(layer)
  local items, err = ui_collect_layers(layer)
  if err ~= nil then
    return nil, err
  end
  if #items == 0 then
    return nil, "（该分层当前无可交互 UI——页签/层名对吗？）"
  end
  local lines = {}
  for i = 1, #items do
    lines[#lines + 1] = items[i].name .. " " .. items[i].type
  end
  local cap = math.min(#lines, 50)
  local out = {}
  for i = 1, cap do
    out[#out + 1] = lines[i]
  end
  if cap < #lines then
    out[#out + 1] = "… 共 " .. #lines .. " 个，只列前 " .. cap
  end
  return table.concat(out, "\n")
end

function M.ui_list_texts(layer)
  local items, err = ui_collect_layers(layer)
  if err ~= nil then
    return nil, err
  end
  local lines = {}
  for i = 1, #items do
    if items[i].text ~= nil then
      lines[#lines + 1] = items[i].text .. ":" .. items[i].name
    end
  end
  if #lines == 0 then
    return nil, "（该分层无可交互控件带文本——Layer/页面对吗？或控件无 Text 子节点）"
  end
  local cap = math.min(#lines, 50)
  local out = {}
  for i = 1, cap do
    out[#out + 1] = lines[i]
  end
  if cap < #lines then
    out[#out + 1] = "… 共 " .. #lines .. " 个，只列前 " .. cap
  end
  return table.concat(out, "\n")
end

function M.ui_click_text(want_text, layer)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return 0
  end
  local c, is_btn = find_button_by_text(root, tostring(want_text or ""))
  if c == nil then
    return 0
  end
  if is_btn then
    return click_btn(c)
  end
  return click_go(c.gameObject)
end

function M.ui_click_name(btn_name, layer)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return 0
  end
  local btn = find_button_by_name(root, btn_name)
  if btn == nil then
    return 0
  end
  return click_btn(btn)
end

local function find_comp_by_name(root, go_name, comp_type)
  if root == nil or go_name == nil or go_name == "" then
    return nil
  end
  local clone_name = tostring(go_name) .. "(Clone)"
  local queue = {root}
  local head = 1
  while head <= #queue do
    local t = queue[head]
    head = head + 1
    local c = t:GetComponent(comp_type)
    if c ~= nil and (t.name == go_name or t.name == clone_name) and t.gameObject.activeInHierarchy then
      return c
    end
    for i = 0, t.childCount - 1 do
      queue[#queue + 1] = t:GetChild(i)
    end
  end
  return nil
end

function M.ui_toggle_name(toggle_name, layer, want)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return -1
  end
  local tg = find_comp_by_name(root, toggle_name, typeof(CS.UnityEngine.UI.Toggle))
  if tg == nil then
    return -1
  end
  if click_go(tg.gameObject) == 0 then
    return -2
  end
  local want_on
  if want ~= nil and want ~= "" then
    want_on = want == 1 or want == "1" or want == true
  end
  local is_on = tg.isOn == true
  if want_on ~= nil and is_on ~= want_on then
    return -3
  end
  return b(is_on)
end

function M.ui_input_name(input_name, text, layer)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return 0
  end
  local inp = find_comp_by_name(root, input_name, typeof(CS.UnityEngine.UI.InputField))
  if inp == nil then
    return 0
  end
  if click_go(inp.gameObject) == 0 then
    return -2
  end
  local want_text = tostring(text or "")
  local ok = pcall(function()
    inp.text = want_text
  end)
  if not ok or inp.text ~= want_text then
    return -3
  end
  return 1
end

function M.ui_click_index(btn_name, index, layer)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return 0
  end
  local hits = find_all_by_name(root, btn_name)
  if #hits == 0 then
    return 0
  end
  local idx = tonumber(index) or 1
  if idx < 1 or idx > #hits then
    return -1
  end
  local h = hits[idx]
  if h.is_btn then
    return click_btn(h.comp)
  end
  if click_go(h.t.gameObject) == 0 then
    return -2
  end
  return 1
end

function M.ui_list_indexed(btn_name, layer)
  local root = ui_layer_root(default_layer(layer))
  if root == nil then
    return nil, "（找不到分层根: " .. tostring(layer or "PageLayer") .. "）"
  end
  local hits = find_all_by_name(root, btn_name)
  if #hits == 0 then
    return nil, "（没找到同名控件: " .. tostring(btn_name) .. "——名字对吗？ui_list 先列全部名）"
  end
  local lines = {}
  for i, h in ipairs(hits) do
    local desc = "[" .. i .. "] " .. h.t.name
    if h.text ~= nil then
      desc = desc .. " | text:" .. h.text
    end
    if h.sprite ~= nil then
      desc = desc .. " | sprite:" .. h.sprite
    end
    if h.is_btn then
      desc = desc .. " | Button"
    else
      desc = desc .. " | Toggle"
    end
    lines[#lines + 1] = desc
  end
  return table.concat(lines, "\n")
end

function M.go_read(go_name, child_path)
  local url = "scene://" .. go_name
  if child_path ~= nil and child_path ~= "" then
    url = url .. "/" .. child_path
  end
  return CS.miHoYo.HYG.Observable.ObsLua.Read(url)
end

function M.go_children(go_name)
  return CS.miHoYo.HYG.Observable.ObsLua.Children("scene://" .. go_name)
end

function M.npc_read(npc_cfg_id, child_path)
  local url = "entity://config=" .. tostring(npc_cfg_id)
  if child_path ~= nil and child_path ~= "" then
    url = url .. "/" .. child_path
  end
  return CS.miHoYo.HYG.Observable.ObsLua.Read(url)
end

function M.player_read(child_path)
  return M.npc_read(100001, child_path)
end

function M.url_read(url)
  return CS.miHoYo.HYG.Observable.ObsLua.Read(url)
end

function M.url_children(url)
  return CS.miHoYo.HYG.Observable.ObsLua.Children(url)
end

function M.url_exists(url)
  local ok, v = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsLua.Exists(url)
  end)
  if ok and v == true then
    return 1
  end
  return 0
end

function M.hud_click(go_name)
  local ok, go = pcall(function()
    return CS.UnityEngine.GameObject.Find(go_name)
  end)
  if not ok or go == nil then
    return 0
  end
  return click_go(go)
end

function M.gm_send(cmd)
  local ok = pcall(function()
    CS.miHoYo.HYG.Network.NetHandler.instance:Request_GMCmdReq(cmd)
  end)
  ok = ok or pcall(function()
    CS.miHoYo.HYG.GM.GM.SendGM(cmd)
  end)
  return b(ok)
end

function M.scene_root_prefix(prefix)
  local ok, v = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsLua.Children("scene://")
  end)
  if not ok or v == nil then
    return 0
  end
  return b(tostring(v):find(tostring(prefix), 1, true) ~= nil)
end

function M.suitmagic_okey()
  local ok, err = pcall(function()
    local pe = CS.miHoYo.HYG.Entities.GameplayUtilities.Entities.GetPlayerEntity()
    if pe == nil or not pe.IsValid then
      error("player entity invalid")
    end
    local tag = CS.miHoYo.HYG.GameplayTags.GameplayTag(157614544)
    if not tag.IsValid then
      error("input tag invalid")
    end
    local data = CS.miHoYo.HYG.Entities.GameplayEvents.GameplayEventData(tag, pe, pe)
    CS.miHoYo.HYG.Entities.EntityCmdExtension.SendEvent(pe, data)
  end)
  if not ok then
    return 0, tostring(err)
  end
  return 1
end

function M.suitmagic_on()
  local ok, v = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsLua.Read("entity://100001/outfitspec/enabled")
  end)
  if ok and v == "true" then
    return 1
  end
  return M.suitmagic_okey()
end

function M.suitmagic_off()
  local ok, v = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsLua.Read("entity://100001/outfitspec/enabled")
  end)
  if ok and v == "false" then
    return 1
  end
  return M.suitmagic_okey()
end

function M.journal_watch(channel, filter)
  if channel == nil or channel == "" then
    return -1, "channel 必填（matmod=RendererExt 材质管线）"
  end
  local ok, r = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsWriteJournal.Watch(channel, filter)
  end)
  if not ok then
    return 0, tostring(r)
  end
  return b(r)
end

function M.journal_unwatch(channel)
  if channel == nil or channel == "" then
    return -1, "channel 必填"
  end
  local ok, r = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsWriteJournal.Unwatch(channel)
  end)
  if not ok then
    return 0, tostring(r)
  end
  return b(r)
end

function M.journal_count(channel)
  if channel == nil or channel == "" then
    channel = "matmod"
  end
  local ok, n = pcall(function()
    return CS.miHoYo.HYG.Observable.ObsWriteJournal.Count(channel)
  end)
  if not ok then
    return -1, tostring(n)
  end
  return n
end

function M.journal_read(channel, n, frame)
  if channel == nil or channel == "" then
    channel = "matmod"
  end
  local list
  if frame ~= nil and 0 < frame then
    local span = n ~= nil and 0 < n and n or 2
    local ok, l = pcall(function()
      return CS.miHoYo.HYG.Observable.ObsWriteJournal.History(frame, span)
    end)
    if not ok then
      return nil, tostring(l)
    end
    list = l
  else
    if n == nil or n <= 0 then
      n = 20
    end
    local ok, l = pcall(function()
      return CS.miHoYo.HYG.Observable.ObsWriteJournal.Latest(channel, n)
    end)
    if not ok then
      return nil, tostring(l)
    end
    list = l
  end
  if list == nil or list.Count == 0 then
    return "", "通道 " .. channel .. " 无记录（实时：先 journal_watch 开监听 → 复现 → 再拉；历史：frame 帧号窗外无写入）"
  end
  local rows = {}
  for i = 0, list.Count - 1 do
    local e = list[i]
    local v = ""
    if e.Old ~= nil or e.New ~= nil then
      v = " " .. tostring(e.Old or "?") .. "→" .. tostring(e.New or "?")
    end
    local st = ""
    if e.Stack ~= nil and 0 < e.Stack.Length then
      local top = math.min(3, e.Stack.Length)
      local parts = {}
      for j = 0, top - 1 do
        parts[j + 1] = tostring(e.Stack[j])
      end
      st = "  ←" .. table.concat(parts, " ←")
    end
    rows[#rows + 1] = "#" .. tostring(e.Seq) .. " f" .. tostring(e.Frame) .. " " .. tostring(e.Kind) .. " " .. tostring(e.Target) .. " " .. tostring(e.Prop) .. v .. st
  end
  local s = table.concat(rows, "\n")
  if 4000 < #s then
    s = s:sub(1, 4000) .. "\n…(截断；完整逐条走 journal://" .. channel .. " URL)"
  end
  return s
end

local registry = {
  {
    name = "window_on_stack",
    cat = "观察",
    desc = "窗口在 UI 栈上（0/1）",
    params = {
      {
        n = "class",
        d = "窗口类名，如 AppearancePage"
      }
    }
  },
  {
    name = "open_window",
    cat = "导航",
    desc = "打开 UI 页面（0/1 请求已发）",
    params = {
      {
        n = "class",
        d = "页面类名，如 UI/PacketView/NewPacketPage"
      }
    }
  },
  {
    name = "window_btn_click",
    cat = "点击",
    desc = "真点击窗口按钮字段（down→up→click→submit→onClick→selected）",
    params = {
      {
        n = "class",
        d = "窗口类名"
      },
      {
        n = "field",
        d = "按钮字段，如 _btn_close"
      }
    }
  },
  {
    name = "suit_found",
    cat = "观察",
    desc = "套装在换装页（0/1）",
    params = {
      {
        n = "suit_id",
        d = "套装 id（页面上的，如 434）"
      }
    }
  },
  {
    name = "suit_visible",
    cat = "观察",
    desc = "套装项可见（0/1）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_worn",
    cat = "获取",
    desc = "套装穿着态（1 穿/0 未穿/-1 不在页面）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_cur_state",
    cat = "获取",
    desc = "穿戴变色组 CurState（-2 无组）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_click",
    cat = "点击",
    desc = "真点击套装按钮（穿/脱切换，is_worn 分支——已穿时再点=脱，幂等场景用 suit_wear）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_wear",
    cat = "点击",
    desc = "幂等穿着（check 语义：已穿短路不点）——串跑/复跑防 toggle 竞态",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_takeoff",
    cat = "点击",
    desc = "幂等脱下（uncheck 语义：未穿短路不点）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "suit_select",
    cat = "点击",
    desc = "EventSystem 选中套装按钮并校验（0/1）",
    params = {
      {n = "suit_id", d = "套装 id"}
    }
  },
  {
    name = "cloth_found",
    cat = "观察",
    desc = "服装在服装面板（页签须激活，0/1）",
    params = {
      {
        n = "cfg_id",
        d = "物品 ConFigID（60xxx）"
      }
    }
  },
  {
    name = "cloth_worn",
    cat = "获取",
    desc = "服装穿着态（1/0/-1 不在面板）",
    params = {
      {
        n = "cfg_id",
        d = "物品 ConFigID"
      }
    }
  },
  {
    name = "cloth_click",
    cat = "点击",
    desc = "真点击服装按钮（穿/脱切换）",
    params = {
      {
        n = "cfg_id",
        d = "物品 ConFigID"
      }
    }
  },
  {
    name = "pose_queued",
    cat = "获取",
    desc = "选中动画已请求（0/1，一次性标志）",
    params = {}
  },
  {
    name = "sel_item_name",
    cat = "获取",
    desc = "当前选中名（页签名拼接，字符串）",
    params = {}
  },
  {
    name = "bag_on_stack",
    cat = "观察",
    desc = "背包页在 UI 栈（0/1）",
    params = {}
  },
  {
    name = "bag_guid",
    cat = "获取",
    desc = "格子 n 的 guid（-1 = 页不在栈/格子空/无物）",
    params = {
      {
        n = "n",
        d = "格子序号（1 起）"
      }
    }
  },
  {
    name = "bag_cfg_id",
    cat = "获取",
    desc = "格子 n 的 configId（guid→GetItemByGUID→ConFigID；-1 = 同上）",
    params = {
      {
        n = "n",
        d = "格子序号（1 起）"
      }
    }
  },
  {
    name = "bag_click",
    cat = "点击",
    desc = "真点击格子 n（点击芯全管线；-1 = 没找到格子控件）",
    params = {
      {
        n = "n",
        d = "格子序号——控件名以实机为准（数据列表≠控件列表）"
      }
    }
  },
  {
    name = "ui_list",
    cat = "便捷",
    desc = "列 UI 可交互控件纯名字清单（逗号串：StoreBtn,FriendBtn,…——直接喂 ui_click_name）。不填=当前页面；all=整树跨层；含 , 或 / = 多层合并（PageLayer,DialogLayer）",
    params = {
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层；或分层名；含逗号/斜杠=多层合并"
      }
    }
  },
  {
    name = "ui_list_lines",
    cat = "便捷",
    desc = "列 UI 可交互控件（名字+类型行串——看类型用）",
    params = {
      {
        n = "layer",
        d = "同 ui_list（含逗号/斜杠=多层合并）"
      }
    }
  },
  {
    name = "ui_click_name",
    cat = "便捷",
    desc = "按名字点击 UI 按钮（实名优先；(Clone) 后缀可省；名字空手时文本匹配兜底——同名 Clone 区分）",
    params = {
      {
        n = "btn_name",
        d = "按钮 GameObject 名（ui_list 列出的名字；(Clone) 后缀可省；找不到时按显示文本兜底）"
      },
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层（弹窗按钮也能点）"
      }
    }
  },
  {
    name = "ui_click_text",
    cat = "便捷",
    desc = "按显示文本点击 UI（同名 Clone 的真名：MainPage_BTN(Clone)×4 文本各是星湾/图鉴/…——ui_click_text(\"星湾\")）",
    params = {
      {
        n = "want_text",
        d = "显示文本（ui_list_texts 列出的文本，如 星湾）"
      },
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层"
      }
    }
  },
  {
    name = "ui_list_texts",
    cat = "便捷",
    desc = "列控件的显示文本（文本:名字 行串——MainPage_BTN(Clone)×4 → 星湾:MainPage_BTN(Clone) 各一行）",
    params = {
      {
        n = "layer",
        d = "同 ui_list"
      }
    }
  },
  {
    name = "ui_click_index",
    cat = "便捷",
    desc = "同名无文本控件按序点击（tog_headicon×3 同名 Toggle：index=2 视觉第二个）。-1 序号超界（不静默点第一个）",
    params = {
      {
        n = "btn_name",
        d = "控件 GameObject 名（ui_list_indexed 列出）"
      },
      {
        n = "index",
        d = "序号 1 起——BFS 序=同级视觉顺序"
      },
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层"
      }
    }
  },
  {
    name = "ui_list_indexed",
    cat = "便捷",
    desc = "列同名控件每个序号的区分线索（[序号] 名字 | text:.. | sprite:..——sprite 常带 npc id）",
    params = {
      {
        n = "btn_name",
        d = "控件 GameObject 名"
      },
      {
        n = "layer",
        d = "同 ui_list"
      }
    }
  },
  {
    name = "ui_toggle_name",
    cat = "便捷",
    desc = "翻转开关（真点击 Toggle→校验终值）。-1 没找到/-2 管线没通/-3 没到期望",
    params = {
      {
        n = "toggle_name",
        d = "Toggle GameObject 名（ui_list_lines 带 Toggle 类型）"
      },
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层"
      },
      {
        n = "want",
        d = "可空：1/0 期望终值；不填=返回终值 0/1"
      }
    }
  },
  {
    name = "ui_input_name",
    cat = "便捷",
    desc = "填输入框（真点击激活→设 text 触发 onValueChanged）",
    params = {
      {
        n = "input_name",
        d = "InputField GameObject 名"
      },
      {
        n = "text",
        d = "要填的文本"
      },
      {
        n = "layer",
        d = "不填=当前页面；all=整树跨层"
      }
    }
  },
  {
    name = "go_read",
    cat = "便捷",
    desc = "按 GameObject 名读值（scene:// 直达）",
    params = {
      {
        n = "go_name",
        d = "场景根下物体名"
      },
      {
        n = "child_path",
        d = "孩子路径（可空，如 transform/position）"
      }
    }
  },
  {
    name = "go_children",
    cat = "便捷",
    desc = "按 GameObject 名列孩子（名 = 值（类型）行串）",
    params = {
      {
        n = "go_name",
        d = "场景根下物体名"
      }
    }
  },
  {
    name = "npc_read",
    cat = "便捷",
    desc = "按实体 configId 直读（entity://config=xxx 皮）",
    params = {
      {
        n = "npc_cfg_id",
        d = "实体 configId，如 100001"
      },
      {
        n = "child_path",
        d = "组件下路径（可空，如 dressup/final）"
      }
    }
  },
  {
    name = "player_read",
    cat = "便捷",
    desc = "直读玩家（默认 configId 100001）",
    params = {
      {
        n = "child_path",
        d = "组件下路径（可空，如 dressup/final/60600）"
      }
    }
  },
  {
    name = "url_read",
    cat = "便捷",
    desc = "通用 URL 读值（ObsRead 原子皮）",
    params = {
      {
        n = "url",
        d = "Observable URL，如 entity://100001/dressup/final"
      }
    }
  },
  {
    name = "url_children",
    cat = "便捷",
    desc = "通用 URL 列孩子（ObsTree 原子皮，行串）",
    params = {
      {
        n = "url",
        d = "Observable URL"
      }
    }
  },
  {
    name = "url_exists",
    cat = "便捷",
    desc = "通用 URL 存在性（0/1）",
    params = {
      {
        n = "url",
        d = "Observable URL"
      }
    }
  },
  {
    name = "hud_click",
    cat = "点击",
    desc = "点击 HUD 挂件（PlayerCtrl 插槽元素——不在窗口栈 ui_list 列不到；GameObject.Find 按名找）。注意 HUD 常无 Button 组件（SuitMagic 无——套装魔法真实路径走 ToggleSuitMagicOnPlayer，见函数注释）",
    params = {
      {
        n = "go_name",
        d = "HUD 元素 GameObject 名（PlayerControlConfig nameEn）"
      }
    }
  },
  {
    name = "gm_send",
    cat = "导航",
    desc = "GM 网络直发（真实 GM 面板同路径 Request_GMCmdReq——带参命令 go 13；flow gm 步只默认参走不通）",
    params = {
      {
        n = "cmd",
        d = "完整 GM 命令串，如 go 13"
      }
    }
  },
  {
    name = "scene_root_prefix",
    cat = "观察",
    desc = "场景根前缀匹配（go N 后根名 GameSceneRoot_{场景id}_{加载次数}——尾号递增硬编码必误红；旧根残留 exists 假绿。go 13 → GameSceneRoot_13）",
    params = {
      {
        n = "prefix",
        d = "根名前缀，如 GameSceneRoot_13"
      }
    }
  },
  {
    name = "suitmagic_okey",
    cat = "点击",
    desc = "套装魔法 O 键（真实输入触发路径：发 inputtag_ability_tools_magicsuit 事件激活能力→内部转调 toggle。已开→直接关；已关→播仪式动画末端开启）",
    params = {}
  },
  {
    name = "suitmagic_on",
    cat = "点击",
    desc = "幂等开套装魔法（check 语义：观测面 enabled 已 true 短路不发——串跑/复跑防 toggle 竞态；未开走真实输入触发仪式）",
    params = {}
  },
  {
    name = "suitmagic_off",
    cat = "点击",
    desc = "幂等关套装魔法（uncheck 语义：enabled 已 false 短路；未关走真实输入触发关分支——立即生效不播动画）",
    params = {}
  },
  {
    name = "journal_watch",
    cat = "观察",
    desc = "开写者日志监听（挂表→复现→拉表；默认全关热路径空转）。返回 1 开/-1 参数缺",
    params = {
      {
        n = "channel",
        d = "通道名，matmod=RendererExt 材质管线"
      },
      {
        n = "filter",
        d = "Target 子串过滤（可空=全收），如 Body"
      }
    }
  },
  {
    name = "journal_unwatch",
    cat = "观察",
    desc = "关通道监听（环数据保留仍可拉）。返回 1 关了/0 本来就没开",
    params = {
      {n = "channel", d = "通道名"}
    }
  },
  {
    name = "journal_count",
    cat = "获取",
    desc = "通道条数（poll 断言：条数增长=写入在发生；条数静止=闪烁源不在这管线）",
    params = {
      {
        n = "channel",
        d = "通道名（可空=matmod）"
      }
    }
  },
  {
    name = "journal_read",
    cat = "获取",
    desc = "拉写者日志（默认实时新在前 20 条；带 frame=历史帧回捞 jsonl 全史，此时 n=span±帧）。单行串+前 3 栈帧；完整栈逐条走 journal://<ch>/<n>/stack URL",
    params = {
      {
        n = "channel",
        d = "通道名（可空=matmod）"
      },
      {
        n = "n",
        d = "实时=条数 20 / 历史=span ±帧（可空）"
      },
      {
        n = "frame",
        d = "可空：历史帧号（jsonl 全史回捞——环 8 秒窗外的历史）"
      }
    }
  }
}
local BRICK_PREFIX = {
  window = true,
  open = true,
  ui = true,
  go = true,
  npc = true,
  player = true,
  url = true
}

local function atom_lvl(name, r)
  if r.lvl ~= nil and r.lvl ~= "" then
    return r.lvl
  end
  local prefix = tostring(name):match("^(%a+)_") or ""
  if BRICK_PREFIX[prefix] then
    return "积木"
  end
  return "包装"
end

function M:registry()
  local out = {}
  for i, r in ipairs(registry) do
    local ps = {}
    for j, p in ipairs(r.params) do
      ps[j] = {
        n = p.n,
        d = p.d
      }
    end
    out[i] = {
      name = r.name,
      cat = r.cat,
      lvl = atom_lvl(r.name, r),
      desc = r.desc,
      params = ps
    }
  end
  return out
end

function M:run_atom(name, args)
  local meta
  for i, m in ipairs(registry) do
    if m.name == name then
      meta = m
    end
  end
  if meta == nil then
    return nil, "原子不存在: " .. tostring(name)
  end
  local f = M[name]
  if type(f) ~= "function" then
    return nil, "原子无实现: " .. tostring(name)
  end
  local call_args = {}
  for i, p in ipairs(meta.params) do
    local v = args ~= nil and args[p.n] or nil
    if type(v) == "string" and v:match("^%d+$") then
      v = tonumber(v)
    end
    call_args[i] = v
  end
  local ok, v, e = pcall(function()
    return f(table.unpack(call_args))
  end)
  if not ok then
    return nil, "原子执行异常: " .. tostring(v)
  end
  if v == nil and e ~= nil then
    return nil, tostring(e)
  end
  return v, nil
end

return M
