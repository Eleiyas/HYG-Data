local M = G.Class("GMCategoryInfoPanel", G.UIPanel)
local base = G.UIPanel
local toggles_panel_cls = "UI/GMPage/GMPro/GMTogglesPanel"
local command_info_panel_cls = "UI/GMPage/GMPro/CategoryInfo/GMCommandInfoPanel"

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._command_btns_panel = self:add_panel(toggles_panel_cls, self._gm_toggles_panel, 1)
  self._command_info_panel = self:add_panel(command_info_panel_cls, self._gm_info_panel)
  self._command_info_panel:set_active(true)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh_category_info(keyword, restore_command_key)
  if keyword then
    self.all_command_toggles = {}
    self.all_command_toggles.btns = {}
    local search_lower = GMPro:get_gm_cmd_search_text_lower()
    local data = GMCommand:filter_keyword_command_list(keyword, search_lower)
    
    local function move_to_first(list, cmd_name)
      for i, cmd in ipairs(list) do
        if cmd and cmd.name == cmd_name then
          if i ~= 1 then
            table.remove(list, i)
            table.insert(list, 1, cmd)
          end
          return
        end
      end
    end
    
    local function move_to_front_ordered(list, names)
      for i = #names, 1, -1 do
        move_to_first(list, names[i])
      end
    end
    
    if data then
      if keyword == "音效" then
        move_to_first(data, "AudioNetDiskHowTo")
      elseif keyword == "背包" then
        move_to_first(data, "AddBagItem")
      elseif keyword == "Llmai" then
        move_to_first(data, "LlmNpcStatus")
      elseif keyword == "ToggleDebug" then
        move_to_front_ordered(data, {
          "ToggleDebugPanel",
          "ToggleDebugAllOff",
          "ToggleDebugStatus"
        })
      end
    end
    if data and 0 < #data then
      for _, command in ipairs(data) do
        local btn = {
          btn_text = command.cname,
          string_len = 1,
          select_key = command.name,
          callback = function(is_on)
            if is_on then
              GMPro:set_selected_command_key(command.name)
              self._command_info_panel:refresh_command_data(command)
            end
          end,
          type = command.is_local and GMBtnData.local_btn or GMBtnData.server_btn
        }
        table.insert(self.all_command_toggles.btns, btn)
      end
    end
    self._command_btns_panel:refresh_toggle(self.all_command_toggles, false, restore_command_key)
    CsCoroutineManagerUtil.InvokeAfterFrames(2, function()
      local panel_height = self._command_btns_panel.rect_trans.rect.height
      local max_height = GMPro.rect_trans.rect.height * 0.9
      if panel_height < max_height then
        self._scroll_view.sizeDelta = Vector2(self._scroll_view.rect.width, panel_height)
      else
        self._scroll_view.sizeDelta = Vector2(self._scroll_view.rect.width, max_height)
      end
      local scroll = UIUtil.find_scroll_rect(self._scroll_view, nil)
      if scroll then
        scroll.verticalNormalizedPosition = 1
      end
    end)
  end
end

return M
