local M = G.Class("CookPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local ingredient_num_min = 2
local now_select_state = {normal = 0, daily_max = 1}
local cookware_state = {unlock = 0, lock = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CookPacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.bag_show_type = back_bag_module.bag_show_type.cooking
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_multi_selected
  self._menu_panel = nil
  self._ingredient_cell_panel = nil
  self._select_stack = nil
  self._stack_num_panel = nil
  self._cur_menu_mode_state = cooking_module.menu_mode_state.none
  self._cook_guess_panel = nil
  self._tog_type = cooking_module.cook_view_mode.none
  self._batch_cook_num = 1
  self._batch_cook_max_num = 1
  self._is_syncing_slider = false
  self._is_syncing_stack_num = false
  self._is_can_batch_cook = false
  self._free_scroll_pos = 0
  self._is_bag_show = false
end

function M:on_create()
  base.on_create(self)
  self._tag_item = self:add_panel("UI/PacketView/IngredientTagItem", self._ingredienttagitem)
  self._ingredient_cell_panel = self:add_panel("UI/PacketView/IngredientCellPanel", self._ingredientcellpanel)
  self._trans_top_tips = self._txt_tips.transform.parent
  if not is_null(self._trans_chef_level_item) then
    self._chef_level_item = self:add_panel("UI/PacketView/ChefLevelItem", self._trans_chef_level_item)
  end
  self:_refresh_chef_level_item_show()
  self:_add_ui_listener()
end

function M:on_enable()
  self:clear_all_select_item_data()
  self._tog_type = cooking_module.cook_view_mode.none
  base.on_enable(self)
  self._is_close = false
  self:_hide_stack_num_panel()
  self:_refresh_stack_select_size_panel()
  CsGameplayUtilitiesCookUtil.StartAddIngredientsState()
  self._ingredient_cell_panel:set_ingredient_prefab_lock_time(1.5)
  EventCenter.Broadcast(EventID.OpenGetItemCommonDialog, CsCookModuleUtil.GetCookResultItems())
  CsCookModuleUtil.ClearCookResultItems()
  self:_refresh_chef_level_item_show()
end

function M:on_disable()
  base.on_disable(self)
  if self._cur_menu_mode_state == cooking_module.menu_mode_state.guess then
    self._cook_guess_panel:change_state(EUIState.Hide)
  end
  self._cur_menu_mode_state = cooking_module.menu_mode_state.none
  cooking_module:set_select_ingredient_data(nil)
  self:_refresh_menu_mode_ui()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:on_input_bag_action()
end

function M:check_3c_validate()
  return true
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.CookPlayerAnim, function()
    self._ingredient_cell_panel:set_ingredient_prefab_lock_time(0)
  end)
  self:add_lua_listener(lua_event_module.event_type.change_select_cook_recipe, pack(self, M._on_change_select_cook_recipe))
  self:add_lua_listener(lua_event_module.event_type.one_click_ingredient_addition, pack(self, M._one_click_ingredient_addition))
  self:add_lua_listener(lua_event_module.event_type.change_ingredient, pack(self, M._change_ingredient))
  self:add_lua_listener(lua_event_module.event_type.select_cookware_change, function(cookware_id)
    self:_refresh_cookware_red()
    self:_set_cookware_ui(cookware_id)
  end)
  self:add_lua_listener(lua_event_module.event_type.cookware_switch, function()
    self:_set_cookware_ui(cooking_module:get_cur_selected_cook_ware_cfg_id())
  end)
  self:add_evt_listener(EventID.OnCookRecipeDataChangeNotify, function()
    self:_refresh_now_select_daily_tip()
  end)
end

function M:on_before_close()
  base.on_before_close(self)
  self._is_close = true
  if cooking_module:get_select_ingredient_data() then
    cooking_module:set_select_ingredient_data(nil)
  end
  CsCookModuleUtil.ClearCookResultItems()
  CsCookModuleUtil.SetCurInteractingCookwareGuid(0)
  cooking_module:clear_cook_view_info()
  cooking_module:set_selected_recipe_id(0)
  cooking_module:set_selected_recipe_index(0)
  cooking_module:set_cur_need_make_cook_recipe_id(0)
  self._free_scroll_pos = 0
  if self._menu_panel then
    self._menu_panel:reset_view_state()
  end
end

function M:_on_change_select_cook_recipe(recipe_data)
  if self._tog_type ~= cooking_module.cook_view_mode.menu_mode then
    return
  end
  if is_null(recipe_data) then
    self._ingredient_cell_panel:refresh_ingredient_infos(0)
    self._ingredient_cell_panel:reset_cell_item()
    self._ingredient_cell_panel:set_active(false)
    UIUtil.set_active(self._btn_start_cook, false)
    UIUtil.set_active(self._btn_cook_guess, false)
    UIUtil.set_active(self._btn_switch_cookware, false)
    self:_set_cookware_ui(0)
    self:_refresh_batch_cook_ui()
    return
  end
  self:_refresh_cookware_name(recipe_data.IsLearned or recipe_data.IsCookwareDiscovered)
  UIUtil.set_active(self._btn_switch_cookware, not recipe_data.IsLearned)
  if self._cur_menu_mode_state == cooking_module.menu_mode_state.guess then
    self:_on_btn_close_click()
  end
end

function M:_one_click_ingredient_addition()
  self._ingredient_cell_panel:set_active(true)
  self._ingredient_cell_panel:refresh_ingredient_infos(cooking_module:get_cur_need_make_cook_recipe_id())
  self._ingredient_cell_panel:reset_cell_item()
  self:_refresh_batch_cook_ui()
  self:_refresh_cook_guess_btn_state()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._tog_change_mode, pack(self, M._on_tog_change_mode_click))
  self:bind_callback(self._btn_switch_cookware, pack(self, M._on_btn_switch_cookware_click))
  self:bind_callback(self._btn_start_cook, pack(self, M._on_btn_start_cook_click))
  self:bind_callback(self._btn_cook_guess, pack(self, M._on_btn_cook_guess_guess))
  self:bind_callback(self._slider_num, pack(self, M._on_slider_num_value_changed))
  self:bind_callback(self._btn_add_deep, pack(self, M._on_btn_add_deep_click))
  self:bind_callback(self._btn_minus_deep, pack(self, M._on_btn_minus_deep_click))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  if self._cur_menu_mode_state ~= cooking_module.menu_mode_state.none then
    if self._cur_menu_mode_state == cooking_module.menu_mode_state.guess then
      self._cook_guess_panel:change_state(EUIState.Hide)
    end
    self._cur_menu_mode_state = cooking_module.menu_mode_state.none
    cooking_module:set_select_ingredient_data(nil)
    self:_refresh_bag_ui_show_state(false)
    self:refresh_data()
    self:reload_bag()
    self:_refresh_menu_mode_ui()
    self:_sync_slider_from_cells()
    self._menu_panel:not_refresh_select_recipe()
    self._menu_panel:change_state(EUIState.Show)
    self:_refresh_cookware_by_selected_recipe()
    self._btn_switch_cookware.interactable = false
    self._ingredient_cell_panel:refresh_cell_item_select()
    self._ingredient_cell_panel:refresh_batch_cook_ui_show_state()
  else
    self:close_self()
    CsGameplayUtilitiesCookUtil.StopCooking()
  end
end

function M:_on_tog_change_mode_click(is_on)
  if is_on then
    self:_enter_menu_mode()
  else
    self:_enter_free_mode()
  end
end

function M:_enter_menu_mode()
  self:_reset_menu_mode_state()
  self:_save_free_scroll_pos()
  if is_null(self._menu_panel) then
    self:add_panel_async("UI/PacketView/CookMenuPanel", nil, self._trans_left_ui_parent, function(panel)
      self._menu_panel = panel
      self._menu_panel:change_state(EUIState.Show)
    end)
  else
    self._menu_panel:change_state(EUIState.Show)
  end
  self._tog_type = cooking_module.cook_view_mode.menu_mode
  self._btn_switch_cookware.interactable = false
  self:_refresh_bag_ui_show_state(false)
  self:_refresh_cook_guess_btn_state()
  self:_refresh_batch_cook_ui()
  self:_refresh_chef_level_item_show()
  self:_refresh_cookware_red()
  cooking_module:set_cur_cook_view_mode(cooking_module.cook_view_mode.menu_mode)
end

function M:_enter_free_mode()
  self:_reset_menu_mode_state()
  if self._menu_panel then
    self._menu_panel:save_category_scroll_pos()
    self._menu_panel:change_state(EUIState.Hide)
  end
  if cooking_module:get_select_ingredient_data() then
    cooking_module:set_select_ingredient_data(nil)
    self:refresh_data()
    base.refresh_ui(self)
  end
  self._tog_type = cooking_module.cook_view_mode.free_mode
  self:clear_all_select_item_data()
  self._batch_cook_num = 1
  self._btn_switch_cookware.interactable = true
  UIUtil.set_active(self._btn_switch_cookware, true)
  cooking_module:set_cur_need_make_cook_recipe_id(0)
  self._ingredient_cell_panel:set_active(true)
  self._ingredient_cell_panel:refresh_ingredient_infos(0)
  self._ingredient_cell_panel:reset_cell_item()
  self._ingredient_cell_panel:refresh_cell_item_select()
  cooking_module:set_cur_cook_view_mode(cooking_module.cook_view_mode.free_mode)
  local cookware_id = CsGameplayUtilitiesCookUtil.GetCookwareConfigId(cooking_module:get_cur_selected_cook_ware_guid())
  self:_set_cookware_ui(cookware_id)
  self:_refresh_menu_mode_ui()
  self:_refresh_bag_ui_show_state(true)
  self:_restore_free_scroll_pos()
  self:_refresh_cook_guess_btn_state()
  self:_refresh_batch_cook_ui()
  self:_refresh_chef_level_item_show()
end

function M:_save_free_scroll_pos()
  if is_null(self.common_bag_panel) or is_null(self.common_bag_panel._rect_bag_item_parent) then
    return
  end
  self._free_scroll_pos = self.common_bag_panel._rect_bag_item_parent:GetAnchoredPosY() or 0
end

function M:_restore_free_scroll_pos()
  if is_null(self.common_bag_panel) or is_null(self.common_bag_panel._rect_bag_item_parent) then
    return
  end
  self.common_bag_panel._rect_bag_item_parent:SetAnchoredPosY(self._free_scroll_pos or 0)
end

function M:_on_btn_switch_cookware_click()
  cooking_module:open_cookware_dialog()
end

function M:_on_btn_cook_guess_guess()
  self._cur_menu_mode_state = cooking_module.menu_mode_state.guess
  if self._menu_panel then
    self._menu_panel:save_category_scroll_pos()
  end
  self:_refresh_menu_mode_ui()
  if self._menu_panel then
    self._menu_panel:change_state(EUIState.Hide)
  end
  local recipe_id = cooking_module:get_selected_recipe_id()
  local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(recipe_id)
  self._btn_switch_cookware.interactable = not recipe_data.IsCookwareDiscovered
  if self._cook_guess_panel ~= nil then
    self._cook_guess_panel:set_recipe_id(cooking_module:get_cur_need_make_cook_recipe_id())
    self._cook_guess_panel:set_extra_data(nil)
    self._cook_guess_panel:change_state(EUIState.Show)
  end
  local cookware_id = cooking_module:get_cur_selected_cook_ware_cfg_id()
  if (recipe_data.IsLearned or recipe_data.IsCookwareDiscovered) and cookware_id ~= CsGameplayUtilitiesCookUtil.GetCookWareCfgIdByRecipeId(recipe_id) and cooking_module:cookware_is_unlock(cookware_id) then
    CsGameplayUtilitiesCookUtil.ChooseCookWare(cookware_id)
  end
  self:_set_cookware_ui(cookware_id)
  self:_refresh_bag_ui_show_state(true)
end

function M:_on_btn_start_cook_click()
  local need_make_recipe_id = cooking_module:get_cur_need_make_cook_recipe_id()
  if 0 < need_make_recipe_id and CsCookModuleUtil.CookRecipeIsLearned(need_make_recipe_id) then
    local need_cookware_id = CsGameplayUtilitiesCookUtil.GetCookWareCfgIdByRecipeId(need_make_recipe_id)
    if 0 < need_cookware_id and not cooking_module:cookware_is_unlock(need_cookware_id) then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Cook_Make_Unlock_Cookware_Tips"))
      return
    end
  end
  local cookware_cfg = ExcelDataUtil.get_value(typeof(BCookWareCfg), cooking_module:get_cur_selected_cook_ware_cfg_id())
  if is_null(cookware_cfg) then
    return
  end
  local is_guess = self._cur_menu_mode_state == cooking_module.menu_mode_state.guess
  local is_free_mode = cooking_module:get_cur_cook_view_mode() == cooking_module.cook_view_mode.free_mode
  local check_rank = not is_guess and not is_free_mode
  if self._batch_cook_num > 1 then
    local need_confirm, ingredients, title_text_id = self:_check_cook_ingredients(check_rank)
    if need_confirm then
      local extra_data = {
        title_text = UIUtil.get_text_by_id(title_text_id),
        ingredients = ingredients,
        on_confirm = function()
          self:_start_batch_cook()
        end
      }
      UIManagerInstance:open("UI/Cooking/CookingMultipleConfirmDialog", extra_data)
    else
      self:_start_batch_cook()
    end
    return
  end
  local ingredient_num = 0
  local all_cell_data = self._ingredient_cell_panel:get_all_cell_data()
  local ingredient_infos = is_guess and self._ingredient_cell_panel:get_ingredient_infos() or nil
  for index, cell_data in ipairs(all_cell_data or {}) do
    local items = cell_data.items or {}
    for _, item in ipairs(items) do
      if 0 < item.num and not_null(item.server_data) then
        if not CsGameplayUtilitiesCookUtil.CanPutIn(item.server_data.ConfigId, cookware_cfg.ingredientstype) then
          EventCenter.Broadcast(EventID.LuaShowTips, string.format(UIUtil.get_text_by_id("Cook_Contain_Error_Tips"), item_module:get_item_name_by_id(item.server_data.ConfigId), item_module:get_item_name_by_id(cooking_module:get_cur_selected_cook_ware_cfg_id())))
          return
        end
        if is_guess and CsCookModuleUtil.IngredientCellIsUnlockByIndex(cooking_module:get_cur_need_make_cook_recipe_id(), index - 1) then
          local info = ingredient_infos and ingredient_infos[index]
          if not_null(info) and not info:CheckIngredientByCfgId(item.server_data.ConfigId) then
            self:_show_ingredient_mismatch_tips(item.server_data.ConfigId)
            return
          end
        end
        ingredient_num = item.num + ingredient_num
      end
    end
  end
  if ingredient_num < ingredient_num_min then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Cook_NotEnough"))
    return
  end
  if 0 >= cooking_module:get_cur_selected_cook_ware_guid() then
    return
  end
  local tbl_send_data = {}
  local tbl_used_guid_num = {}
  for _, cell_data in ipairs(all_cell_data or {}) do
    local items = cell_data.items or {}
    if 0 < #items and 0 < items[1].num and not_null(items[1].server_data) then
      local guids = back_bag_module:get_select_stack_info_by_stack_id(items[1].server_data.StackGuid)
      for guid, num in pairs(guids or {}) do
        local used_num = tbl_used_guid_num[guid] or 0
        if num > used_num then
          table.insert(tbl_send_data, guid)
          tbl_used_guid_num[guid] = used_num + 1
          break
        end
      end
    end
  end
  local cook_recipe_id = cooking_module:get_cur_need_make_cook_recipe_id()
  
  local function do_start_cook()
    CsGameplayUtilitiesCookUtil.StartCookFood(player_module:get_player_guid(), cooking_module:get_cur_selected_cook_ware_guid(), tbl_send_data, cook_recipe_id or 0, is_free_mode)
  end
  
  if is_free_mode then
    local has_task_item, has_not_donated, has_lustrous = self:_check_free_cook_warn_flags(all_cell_data)
    if has_task_item or has_not_donated or has_lustrous then
      local text_id
      if has_lustrous then
        text_id = "Cook_Free_Consume_Block_3"
      elseif has_not_donated then
        text_id = "Cook_Free_Consume_Block_1"
      else
        text_id = "Cook_Free_Consume_Block_2"
      end
      local popup = UIUtil.get_confirm_popup()
      popup:set_texts(UIUtil.get_text_by_id(text_id), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
      popup:set_callbacks(do_start_cook)
      popup:show()
      return
    end
    do_start_cook()
    return
  end
  local need_confirm, ingredients, title_text_id = self:_check_cook_ingredients(check_rank)
  if need_confirm then
    local extra_data = {
      title_text = UIUtil.get_text_by_id(title_text_id),
      ingredients = ingredients,
      on_confirm = do_start_cook
    }
    UIManagerInstance:open("UI/Cooking/CookingMultipleConfirmDialog", extra_data)
    return
  end
  if 0 < cook_recipe_id then
    if is_guess then
      do_start_cook()
      return
    end
    local is_can_make = CsCookManagerUtil.CookRecipeIsCanMake(cook_recipe_id, cooking_module:get_cur_selected_cook_ware_guid(), tbl_send_data)
    if not is_can_make then
      local info_txt = UIUtil.get_text_by_id("Cook_RecipeConfirm")
      local popup = UIUtil.get_confirm_popup()
      popup:set_texts(info_txt, UIUtil.get_text_by_id("Cook_RecipeConfirm_Yes"), UIUtil.get_text_by_id("Cook_RecipeConfirm_No"), nil)
      popup:set_callbacks(pack(self, do_start_cook))
      popup:show()
      return
    end
  end
  do_start_cook()
end

function M:_check_free_cook_warn_flags(all_cell_data)
  local has_task_item = false
  local has_not_donated = false
  local has_lustrous = false
  for _, cell_data in ipairs(all_cell_data or {}) do
    for _, item in ipairs(cell_data.items or {}) do
      if item.num > 0 and not_null(item.server_data) then
        if item.server_data.isProtectedItem then
          has_task_item = true
        end
        local cfg_id = item.server_data.ConfigId
        local item_cfg = item_module:get_cfg_by_id(cfg_id)
        if item_cfg and item_module:is_animal(cfg_id, item_cfg) and not CsGalleryModuleUtil.HasDonated(cfg_id) then
          has_not_donated = true
        end
        if cooking_module:is_stack_lustrous(item.server_data) then
          has_lustrous = true
        end
        if has_task_item and has_not_donated and has_lustrous then
          return true, true, true
        end
      end
    end
  end
  return has_task_item, has_not_donated, has_lustrous
end

function M:_check_cook_ingredients(check_rank)
  if check_rank == nil then
    check_rank = true
  end
  local all_cell_data = self._ingredient_cell_panel:get_all_cell_data()
  local ingredient_infos = self._ingredient_cell_panel:get_ingredient_infos()
  local make_count = self._ingredient_cell_panel:get_cur_make_count()
  if make_count <= 0 then
    return false
  end
  local has_rank_exceed = false
  local has_not_donated = false
  local has_task_item = false
  local has_lustrous = false
  local ingredients = {}
  local cook_recipe_id = cooking_module:get_cur_need_make_cook_recipe_id() or 0
  for index, cell_data in ipairs(all_cell_data or {}) do
    local info = ingredient_infos and ingredient_infos[index]
    local is_unlock = cook_recipe_id <= 0 or CsCookModuleUtil.IngredientCellIsUnlockByIndex(cook_recipe_id, index - 1)
    local slot_rank_tag = not (not info or info:IsNull()) and info:GetRankTag() or 0
    local stacks = {}
    local accumulated = 0
    for _, item in ipairs(cell_data.items or {}) do
      if 0 < item.num and not_null(item.server_data) then
        local remaining = make_count - accumulated
        if remaining <= 0 then
          break
        end
        local used_num = math.min(item.num, remaining)
        local cfg_id = item.server_data.ConfigId
        local item_cfg = item_module:get_cfg_by_id(cfg_id)
        if check_rank and self:_is_ingredient_rank_exceed_slot(cfg_id, item_cfg, slot_rank_tag) then
          has_rank_exceed = true
        end
        if item_cfg and item_module:is_animal(cfg_id, item_cfg) and not CsGalleryModuleUtil.HasDonated(cfg_id) then
          has_not_donated = true
        end
        if item.server_data.isProtectedItem then
          has_task_item = true
        end
        if cooking_module:is_stack_lustrous(item.server_data) then
          has_lustrous = true
        end
        for _ = 1, used_num do
          table.insert(stacks, {
            cfg_id = cfg_id,
            num = 1,
            server_data = item.server_data
          })
        end
        accumulated = accumulated + item.num
      end
    end
    if 0 < #stacks then
      table.insert(ingredients, {
        info = info,
        stacks = stacks,
        is_unlock = is_unlock,
        check_rank = check_rank
      })
    end
  end
  if has_rank_exceed or has_not_donated or has_task_item or has_lustrous then
    local title_text_id
    if has_lustrous then
      title_text_id = "Batch_Cook_Consume_Block_4"
    elseif has_rank_exceed then
      title_text_id = "Batch_Cook_Consume_Block_1"
    elseif has_not_donated then
      title_text_id = "Batch_Cook_Consume_Block_2"
    else
      title_text_id = "Batch_Cook_Consume_Block_3"
    end
    return true, ingredients, title_text_id
  end
  return false
end

function M:_is_ingredient_rank_exceed_slot(cfg_id, id_cfg, slot_rank_tag)
  if is_null(id_cfg) then
    return false
  end
  local ingredient_rank = id_cfg.rank or 0
  if slot_rank_tag == 0 then
    return 2 <= ingredient_rank
  elseif slot_rank_tag == EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_purple then
    return 2 < ingredient_rank
  elseif slot_rank_tag == EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_golden then
    return false
  end
  return false
end

function M:_start_batch_cook()
  local all_cell_data = self._ingredient_cell_panel:get_all_cell_data()
  local cook_recipe_id = cooking_module:get_cur_need_make_cook_recipe_id()
  local make_count = self._ingredient_cell_panel:get_cur_make_count()
  if make_count <= 0 then
    return
  end
  local round_guids = {}
  local use_guids = {}
  for round = 1, make_count do
    local round_list = {}
    for _, cell_data in ipairs(all_cell_data or {}) do
      local accumulated = 0
      for _, item in ipairs(cell_data.items or {}) do
        accumulated = accumulated + item.num
        if 0 < item.num and round <= accumulated then
          local guids = back_bag_module:get_select_stack_info_by_stack_id(item.server_data.StackGuid)
          for guid, num in pairs(guids or {}) do
            if is_null(use_guids[guid]) then
              use_guids[guid] = num
            end
            if 0 < use_guids[guid] then
              table.insert(round_list, guid)
              use_guids[guid] = use_guids[guid] - 1
              break
            end
          end
          break
        end
      end
    end
    table.insert(round_guids, round_list)
  end
  CsGameplayUtilitiesCookUtil.StartCookFoodBatch(player_module:get_player_guid(), cooking_module:get_cur_selected_cook_ware_guid(), cook_recipe_id, false, round_guids)
end

function M:_refresh_batch_cook_ui()
  self._is_can_batch_cook = false
  if self._tog_type == cooking_module.cook_view_mode.menu_mode then
    local recipe_id = cooking_module:get_selected_recipe_id() or 0
    if 0 < recipe_id then
      local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(recipe_id)
      self._is_can_batch_cook = not is_null(recipe_data) and recipe_data.IsCanBatchCook
      if self._is_can_batch_cook then
        self._batch_cook_max_num = cooking_module:get_batch_cook_max_num()
        local is_interactable = self._batch_cook_max_num > 1
        self._slider_num.minValue = is_interactable and 1 or 0
        self._slider_num.maxValue = math.max(self._batch_cook_max_num, 1)
        self._batch_cook_num = is_interactable and cooking_module:get_batch_cook_default_num() or 1
        if self._slider_num.value ~= self._batch_cook_num then
          self._slider_num.value = self._batch_cook_num
        else
          self._ingredient_cell_panel:adjust_ingredient_count(self._batch_cook_num)
        end
        self._slider_num.interactable = is_interactable
        UIUtil.set_text(self._txt_num, self._batch_cook_num)
        self:_refresh_batch_cook_btn_state()
      else
        self._batch_cook_max_num = 1
        self._batch_cook_num = 1
        self._ingredient_cell_panel:adjust_ingredient_count(self._batch_cook_num)
      end
    end
  end
  self._ingredient_cell_panel:refresh_batch_cook_ui_show_state()
  UIUtil.set_active(self._obj_slider_num, self._is_can_batch_cook and 0 < self._batch_cook_max_num and self._cur_menu_mode_state == cooking_module.menu_mode_state.none)
  self:_refresh_batch_cook_max_tip()
  self:_refresh_now_select_daily_tip()
  self:_refresh_stack_num_panel(self._select_stack)
  if not self:_is_stack_num_panel_visible() then
    self:_refresh_stack_select_size_panel()
  else
    self._stack_select_size_panel:change_state(EUIState.Hide)
  end
end

function M:_refresh_batch_cook_btn_state()
  self._btn_add_deep.interactable = self._batch_cook_num < self._batch_cook_max_num and self._batch_cook_max_num > 1
  self._btn_minus_deep.interactable = self._batch_cook_num > 1
  self:_refresh_batch_cook_max_tip()
end

function M:_refresh_batch_cook_max_tip()
  local batch_cfg = ExcelDataUtil.get_value(typeof(BCookConstantCfg), 2)
  local batch_limit = 5
  if not is_null(batch_cfg) and batch_cfg.value > 0 then
    batch_limit = batch_cfg.value
  end
  local is_show = self._is_can_batch_cook and self._cur_menu_mode_state == cooking_module.menu_mode_state.none and batch_limit <= self._batch_cook_num
  UIUtil.set_active(self._obj_max, is_show)
end

function M:_refresh_now_select_daily_tip()
  if is_null(self._state_group_now_select) then
    return
  end
  local state = now_select_state.normal
  if self._tog_type == cooking_module.cook_view_mode.menu_mode and self._cur_menu_mode_state == cooking_module.menu_mode_state.none then
    local recipe_id = cooking_module:get_selected_recipe_id() or 0
    local recipe = 0 < recipe_id and CsCookModuleUtil.GetCookRecipeDataById(recipe_id) or nil
    if not is_null(recipe) and recipe.IsLearned then
      local is_max = (recipe.ProficiencyRatio or 0) >= 100
      local daily = recipe.DailyProficiencyProgress
      local daily_max = not is_null(daily) and 0 < daily.Goal and daily.Current >= daily.Goal
      if not is_max and daily_max then
        state = now_select_state.daily_max
      end
    end
  end
  self._state_group_now_select:SetState(state)
end

function M:_sync_slider_from_cells()
  if self._tog_type ~= cooking_module.cook_view_mode.menu_mode then
    return
  end
  UIUtil.set_active(self._obj_slider_num, self._is_can_batch_cook and self._batch_cook_max_num > 0 and self._cur_menu_mode_state == cooking_module.menu_mode_state.none)
  if not self._is_can_batch_cook then
    return
  end
  local make_count = self._ingredient_cell_panel:get_cur_make_count()
  if make_count < 1 then
    make_count = 1
  end
  if make_count > self._batch_cook_max_num then
    make_count = self._batch_cook_max_num
  end
  self._batch_cook_num = make_count
  self._is_syncing_slider = true
  self._slider_num.value = make_count
  self._is_syncing_slider = false
  UIUtil.set_text(self._txt_num, self._batch_cook_num)
  self:_refresh_batch_cook_btn_state()
end

function M:_on_slider_num_value_changed(value)
  if self._is_syncing_slider then
    return
  end
  self._batch_cook_num = math.modf(value)
  UIUtil.set_text(self._txt_num, self._batch_cook_num)
  self:_refresh_batch_cook_btn_state()
  self._ingredient_cell_panel:adjust_ingredient_count(self._batch_cook_num)
end

function M:_on_btn_add_deep_click()
  self._slider_num.value = self._batch_cook_num + 1
end

function M:_on_btn_minus_deep_click()
  self._slider_num.value = self._batch_cook_num - 1
end

function M:refresh()
  base.refresh(self)
end

function M:refresh_data()
  local extra_data = self:get_extra_data()
  if is_null(extra_data) then
    return
  end
  base.refresh_data(self)
end

function M:refresh_common_bag_panel_data()
  self.common_bag_panel:refresh_data(self.bag_show_type)
  self.common_bag_panel:set_cur_item_select_type(self.cur_item_select_type)
end

function M:refresh_ui()
  base.refresh_ui(self)
  if cooking_module:get_cur_cook_view_mode() == cooking_module.cook_view_mode.none or cooking_module:get_cur_cook_view_mode() == cooking_module.cook_view_mode.menu_mode then
    if self._tog_change_mode.isOn then
      self:_enter_menu_mode()
    else
      self._tog_change_mode.isOn = true
    end
  else
    cooking_module:set_cur_cook_view_mode(cooking_module.cook_view_mode.none)
    if not self._tog_change_mode.isOn then
      self:_enter_free_mode()
    else
      self._tog_change_mode.isOn = false
    end
  end
  self:_refresh_cookware_red()
  self:_set_cookware_ui(cooking_module:get_cur_selected_cook_ware_cfg_id())
  self:_refresh_mode_tog_state()
end

function M:refresh_selected_ui(select_stack)
  local new_guid = 0
  if is_null(select_stack) then
    self._select_stack = nil
  else
    self._select_stack = select_stack.server_data
    new_guid = self._select_stack and self._select_stack.StackGuid or 0
  end
  self:_clear_zero_multi_stack_states(new_guid)
  base.refresh_selected_ui(self, select_stack)
  self:_refresh_stack_num_panel(self._select_stack)
  if not self:_is_stack_num_panel_visible() then
    self:_refresh_stack_select_size_panel()
  else
    self._stack_select_size_panel:change_state(EUIState.Hide)
  end
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  if not self._is_syncing_stack_num then
    self:_refresh_stack_num_panel(server_data)
    if not self:_is_stack_num_panel_visible() then
      self:_refresh_stack_select_size_panel()
    else
      self._stack_select_size_panel:change_state(EUIState.Hide)
    end
  end
  self:refresh_cook_btn_interactable()
  self:_sync_slider_from_cells()
end

function M:refresh_cook_btn_interactable()
  local recipe_id = cooking_module:get_cur_need_make_cook_recipe_id() or 0
  local all_cell_data = self._ingredient_cell_panel:get_all_cell_data()
  local is_interactable = false
  if 0 < recipe_id then
    local cell_num = self._ingredient_cell_panel:get_cell_num()
    is_interactable = true
    for index = 1, cell_num do
      local cell_data = all_cell_data[index]
      if is_null(cell_data) or 0 >= #(cell_data.items or {}) then
        is_interactable = false
        break
      end
    end
  else
    local ingredient_num = 0
    for _, cell_data in pairs(all_cell_data or {}) do
      local items = cell_data.items or {}
      for _, item in ipairs(items) do
        if 0 < item.num and not_null(item.server_data) then
          ingredient_num = ingredient_num + item.num
        end
      end
    end
    is_interactable = ingredient_num >= ingredient_num_min
  end
  self._btn_start_cook.interactable = is_interactable
end

function M:_refresh_cook_guess_btn_state()
  local recipe_id = cooking_module:get_cur_need_make_cook_recipe_id() or 0
  local is_show_cook_start_btn = recipe_id <= 0 or CsCookModuleUtil.CookRecipeIsLearned(recipe_id)
  UIUtil.set_active(self._btn_start_cook, is_show_cook_start_btn)
  UIUtil.set_active(self._btn_cook_guess, not is_show_cook_start_btn)
  self:refresh_cook_btn_interactable()
end

function M:_refresh_cookware_by_selected_recipe()
  local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(cooking_module:get_selected_recipe_id())
  if is_null(recipe_data) then
    UIUtil.set_active(self._btn_switch_cookware, false)
    self:_set_cookware_ui(0)
    return
  end
  self:_refresh_cookware_name(recipe_data.IsLearned or recipe_data.IsCookwareDiscovered)
  UIUtil.set_active(self._btn_switch_cookware, not recipe_data.IsLearned)
end

function M:_refresh_cookware_name(is_show)
  if is_show then
    local cookware_id = CsGameplayUtilitiesCookUtil.GetCookWareCfgIdByRecipeId(cooking_module:get_selected_recipe_id())
    if cooking_module:get_cur_selected_cook_ware_cfg_id() ~= cookware_id and cooking_module:cookware_is_unlock(cookware_id) then
      CsGameplayUtilitiesCookUtil.ChooseCookWare(cookware_id)
    end
    self:_set_cookware_ui(cookware_id)
  else
    self:_set_cookware_state(cookware_state.lock)
  end
end

function M:_set_cookware_state(state)
  if is_null(self._state_group_cookware) then
    return
  end
  self._state_group_cookware:SetState(state)
end

function M:_set_cookware_ui(cookware_id)
  cookware_id = cookware_id or 0
  self:_set_cookware_state(cookware_state.unlock)
  if 0 < cookware_id then
    item_module:set_item_name(self._txt_cookware_name, cookware_id)
  else
    UIUtil.set_text(self._txt_cookware_name, "")
  end
  self:_refresh_cookware_icon(cookware_id)
end

function M:_refresh_cookware_icon(cookware_id)
  if is_null(self._img_cookware_icon) then
    return
  end
  cookware_id = cookware_id or 0
  if 0 < cookware_id then
    UIUtil.set_active(self._img_cookware_icon, true)
    item_module:set_item_icon(self._img_cookware_icon, cookware_id, nil, nil, self:get_load_proxy())
  else
    UIUtil.set_active(self._img_cookware_icon, false)
  end
end

function M:_refresh_cookware_red()
  local has_new = false
  if self._tog_type == cooking_module.cook_view_mode.free_mode or self._cur_menu_mode_state == cooking_module.menu_mode_state.guess then
    local ids = cooking_module:get_unlock_cookware_ids()
    for _, id in ipairs(ids) do
      if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.cookware_unlock, id) then
        local cfg = ExcelDataUtil.get_value(typeof(BCookWareCfg), id)
        if is_null(cfg) or cfg.isdefaultunlocked == 0 then
          has_new = true
          break
        end
      end
    end
  end
  if has_new then
    self._red_point_cookware:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_cookware:ShowRedPoint(RedPointType.None)
  end
end

function M:_refresh_bag_ui_show_state(is_show)
  if is_show then
    self._ui_state_replace:SetState(self._cur_menu_mode_state)
    self.common_bag_panel:change_state(EUIState.Show)
  else
    UIUtil.set_active(self._trans_top_tips, false)
    self.common_bag_panel:change_state(EUIState.Hide)
  end
end

function M:get_max_select_item_num(server_data, cur_num)
  local data = cooking_module:get_select_ingredient_data()
  if data and data.use_items and not table.is_null(data.use_items) then
    if self:get_item_select_num_by_guid(server_data.StackGuid) >= server_data.Count then
      return cur_num or 0
    end
    local cell = self._ingredient_cell_panel:get_cell_data_by_index(data.cell_index or 0)
    local cell_total = 0
    if cell and cell.items then
      for _, item in ipairs(cell.items) do
        cell_total = cell_total + item.num
      end
    end
    if self._batch_cook_max_num == 1 then
      local first_guid = next(data.use_items)
      if first_guid == server_data.StackGuid then
        return cur_num or 0
      end
      if first_guid ~= nil then
        self._ingredient_cell_panel:subtract_ingredients(first_guid, data.cell_index)
        self:change_item_num_by_guid(first_guid, -1)
      end
    elseif cell_total >= self._batch_cook_max_num then
      return cur_num or 0
    end
  end
  cur_num = cur_num or 0
  if cur_num >= server_data.Count then
    return cur_num
  end
  local cell_index = data and data.cell_index or 0
  local is_add, is_mismatch = self._ingredient_cell_panel:add_ingredients(server_data, cell_index)
  if not is_add then
    if is_mismatch then
      self:_show_ingredient_mismatch_tips(server_data.ConfigId)
    end
    return cur_num
  end
  self:change_item_num_by_guid(server_data.StackGuid, 1)
  cur_num = cur_num + 1
  self._ingredient_cell_panel:refresh_batch_cook_num_ui()
  return cur_num
end

function M:subtract_select_item_num(server_data, cur_num)
  local cell_index = 0
  local select_data = cooking_module:get_select_ingredient_data()
  if select_data then
    if not select_data.use_items or table.is_null(select_data.use_items) then
      return cur_num
    end
    local has_same = false
    for _, use_item in pairs(select_data.use_items) do
      if use_item.StackGuid == server_data.StackGuid then
        has_same = true
        break
      end
    end
    if not has_same then
      return cur_num
    end
    cell_index = select_data.cell_index or 0
  end
  cur_num = cur_num or 0
  cur_num = cur_num - 1
  if cur_num <= 0 then
    cur_num = 0
  end
  self._ingredient_cell_panel:subtract_ingredients(server_data.StackGuid, cell_index)
  self._ingredient_cell_panel:refresh_batch_cook_num_ui()
  return cur_num
end

function M:_refresh_stack_select_size_panel()
  if not is_null(self._select_stack) and not self._select_stack:IsSingle() and self._select_stack.Count > 0 then
    self._stack_select_size_panel:change_state(EUIState.Show)
    self._stack_select_size_panel:show(self._select_stack, pack(self, M._on_btn_open_stack_dialog_click))
    self._stack_select_size_panel:refresh_select_stack_ui()
  else
    self._stack_select_size_panel:change_state(EUIState.Hide)
  end
end

function M:_hide_stack_num_panel()
  if self._stack_num_panel then
    self._stack_num_panel:change_state(EUIState.Hide)
  end
end

function M:_is_stack_num_panel_visible()
  return self._stack_num_panel and self._stack_num_panel:is_in_show_state()
end

function M:_get_stack_cell_occupy_info(stack_guid, select_index)
  local other_cell_stack_num = 0
  local select_cell_stack_num = 0
  local select_cell_total_num = 0
  for i = 1, self._ingredient_cell_panel:get_cell_num() do
    local data = self._ingredient_cell_panel:get_cell_data_by_index(i)
    local cell_total = 0
    local cell_stack_num = 0
    for _, item in ipairs(data.items or {}) do
      cell_total = cell_total + item.num
      if item.server_data and item.server_data.StackGuid == stack_guid then
        cell_stack_num = cell_stack_num + item.num
      end
    end
    if 0 < select_index and select_index == i then
      select_cell_stack_num = cell_stack_num
      select_cell_total_num = cell_total
    else
      other_cell_stack_num = other_cell_stack_num + cell_stack_num
    end
  end
  return other_cell_stack_num, select_cell_stack_num, select_cell_total_num
end

function M:_refresh_stack_num_panel(server_data)
  if is_null(self._stack_num_panel) then
    return
  end
  if self._is_syncing_stack_num then
    return
  end
  local cur_select_guid = self:get_cur_select_item_guid()
  if cur_select_guid <= 0 then
    self:_hide_stack_num_panel()
    return
  end
  if not is_null(server_data) and server_data.StackGuid ~= cur_select_guid then
    return
  end
  if is_null(server_data) then
    server_data = self._select_stack
  end
  if is_null(server_data) or server_data.StackGuid ~= cur_select_guid then
    self:_hide_stack_num_panel()
    return
  end
  if not self._is_can_batch_cook or self._batch_cook_max_num <= 1 then
    self:_hide_stack_num_panel()
    return
  end
  local select_ingredient_data = cooking_module:get_select_ingredient_data()
  local select_index = select_ingredient_data and select_ingredient_data.cell_index or 0
  if select_index <= 0 then
    self:_hide_stack_num_panel()
    return
  end
  local keep_show = self:_is_stack_num_panel_visible()
  local other_cell_stack_num, select_cell_stack_num, select_cell_total_num = self:_get_stack_cell_occupy_info(server_data.StackGuid, select_index)
  local bag_available = math.max(0, server_data.Count - other_cell_stack_num)
  local slot_max_for_stack = select_cell_stack_num + math.max(0, self._batch_cook_max_num - select_cell_total_num)
  local max_num = math.min(bag_available, slot_max_for_stack)
  if not keep_show then
    if select_cell_stack_num < 1 or max_num < 1 then
      self:_hide_stack_num_panel()
      return
    end
  elseif max_num <= 0 then
    self:_hide_stack_num_panel()
    return
  end
  local cur_num = math.min(math.max(select_cell_stack_num, 0), max_num)
  self._stack_num_panel:change_state(EUIState.Show)
  self._stack_num_panel:show({
    cur_num = cur_num,
    min_num = 0,
    max_num = max_num,
    server_data = server_data,
    is_show_price = false,
    is_show_sell_coin = false,
    num_change_callback = function(new_num)
      self:_on_stack_num_panel_value_changed(server_data, select_index, other_cell_stack_num, new_num)
    end
  })
end

function M:_on_stack_num_panel_value_changed(server_data, select_index, other_cell_stack_num, new_num)
  if is_null(server_data) or select_index <= 0 then
    return
  end
  new_num = math.modf(new_num or 0)
  local _, cur_cell_stack_num = self:_get_stack_cell_occupy_info(server_data.StackGuid, select_index)
  local diff = new_num - cur_cell_stack_num
  if diff == 0 then
    return
  end
  self._is_syncing_stack_num = true
  local actual_num = cur_cell_stack_num
  if 0 < diff then
    for _ = 1, diff do
      if self._ingredient_cell_panel:add_ingredients(server_data, select_index) then
        actual_num = actual_num + 1
      else
        break
      end
    end
  else
    for _ = 1, -diff do
      self._ingredient_cell_panel:subtract_ingredients(server_data.StackGuid, select_index)
      actual_num = actual_num - 1
    end
    actual_num = math.max(actual_num, 0)
  end
  local total_select = other_cell_stack_num + actual_num
  self:_set_cur_select_item_num_keep_highlight(server_data, total_select)
  self._ingredient_cell_panel:refresh_batch_cook_num_ui()
  self:refresh_cook_btn_interactable()
  self:_sync_slider_from_cells()
  self._is_syncing_stack_num = false
end

function M:_set_cur_select_item_num_keep_highlight(server_data, total_select)
  if is_null(server_data) or is_null(self.common_bag_panel) then
    return
  end
  local bag = self.common_bag_panel
  local guid = server_data.StackGuid
  if not bag._tbl_cur_multi_stack then
    bag._tbl_cur_multi_stack = {}
  end
  total_select = math.max(total_select or 0, 0)
  if 0 < total_select then
    if bag._tbl_cur_multi_stack[guid] == nil then
      bag._tbl_cur_multi_stack[guid] = 0
    end
    self:refresh_cur_select_item_num(total_select)
    return
  end
  bag._tbl_cur_multi_stack[guid] = 0
  back_bag_module:set_select_stack(guid, nil)
  local index = bag._select_item_index or 0
  if 0 < index and bag._get_item_cls_and_data_by_index then
    local cls = bag:_get_item_cls_and_data_by_index(index)
    if not is_null(cls) then
      cls:set_cur_num_txt(0, true)
    end
  end
end

function M:_clear_zero_multi_stack_states(keep_guid)
  local bag = self.common_bag_panel
  if is_null(bag) or table.is_null(bag._tbl_cur_multi_stack) then
    return
  end
  keep_guid = keep_guid or 0
  local clear_guids = {}
  for guid, num in pairs(bag._tbl_cur_multi_stack) do
    if guid ~= keep_guid and (num or 0) <= 0 then
      table.insert(clear_guids, guid)
    end
  end
  if #clear_guids <= 0 then
    return
  end
  local guid_index_map = bag._tbl_item_data_guid_and_index and bag._tbl_item_data_guid_and_index[bag.cur_tog_type]
  for _, guid in ipairs(clear_guids) do
    bag._tbl_cur_multi_stack[guid] = nil
    back_bag_module:set_select_stack(guid, nil)
    local index = guid_index_map and guid_index_map[guid] or 0
    if 0 < index and bag._get_item_cls_and_data_by_index then
      local cls = bag:_get_item_cls_and_data_by_index(index)
      if not is_null(cls) then
        cls:refresh()
      end
    end
  end
end

function M:_on_btn_open_stack_dialog_click()
  local locked_guids = {}
  local stack_guid = self._select_stack.StackGuid
  local select_ingredient_data = cooking_module:get_select_ingredient_data()
  local select_index = 0
  self._ingredient_cell_panel:sync_used_guids_by_stack(self._select_stack)
  if not_null(select_ingredient_data) then
    select_index = select_ingredient_data.cell_index
  end
  local batch_cook_max_num = cooking_module:get_batch_cook_max_num()
  local other_cell_stack_num = 0
  local select_cell_stack_num = 0
  local select_cell_total_num = 0
  for i = 1, self._ingredient_cell_panel:get_cell_num() do
    local data = self._ingredient_cell_panel:get_cell_data_by_index(i)
    local cell_total = 0
    local cell_stack_num = 0
    for _, item in ipairs(data.items or {}) do
      cell_total = cell_total + item.num
      if item.server_data and item.server_data.StackGuid == stack_guid then
        cell_stack_num = cell_stack_num + item.num
      end
    end
    if 0 < select_index then
      if select_index == i then
        select_cell_stack_num = cell_stack_num
        select_cell_total_num = cell_total
      else
        other_cell_stack_num = other_cell_stack_num + cell_stack_num
        if not table.is_null(data.used_guids) then
          for item_guid, guid_num in pairs(data.used_guids) do
            locked_guids[item_guid] = (locked_guids[item_guid] or 0) + guid_num
          end
        end
      end
    end
  end
  local cell_can_add = math.max(0, batch_cook_max_num - select_cell_total_num)
  local stack_remaining = math.max(0, self._select_stack.Count - other_cell_stack_num - select_cell_stack_num)
  local actual_can_add = math.min(cell_can_add, stack_remaining)
  local max_select_num = other_cell_stack_num + select_cell_stack_num + actual_can_add
  local data = {
    stack_data = self._select_stack,
    is_show_sell_coin = false,
    locked_guids = locked_guids,
    max_select_num = max_select_num,
    item_select_type = back_bag_module.packet_item_select_type.multi_selected,
    select_items = back_bag_module:get_select_stack_info_by_stack_id(self._select_stack.StackGuid),
    btn_ok_callback = function(select_items)
      if table.is_null(select_items) then
        return
      end
      local use_num = 0
      for _, num in pairs(select_items) do
        use_num = use_num + num
      end
      local stack_id = self._select_stack.StackGuid
      local target_cell_num = math.max(0, use_num - other_cell_stack_num)
      local diff = target_cell_num - select_cell_stack_num
      if 0 < diff then
        for _ = 1, diff do
          self._ingredient_cell_panel:add_ingredients(self._select_stack, select_index)
          self:change_item_num_by_guid(stack_id, 1)
        end
      elseif diff < 0 then
        local remove_count = -diff
        for _ = 1, remove_count do
          self._ingredient_cell_panel:subtract_cell_ingredient_by_index(select_index)
        end
      end
      self._ingredient_cell_panel:refresh_batch_cook_num_ui()
      back_bag_module:set_select_stack(stack_id, select_items)
      self._stack_select_size_panel:refresh_select_stack_ui(true)
    end
  }
  back_bag_module:open_packet_option_stack_dialog(data)
end

function M:get_menu_mode_state()
  return self._cur_menu_mode_state or cooking_module.menu_mode_state.none
end

function M:_change_ingredient(cell_cls)
  if cooking_module:get_select_ingredient_data() then
    if self._menu_panel then
      self._menu_panel:change_state(EUIState.Hide)
    end
    self:refresh_data()
    self:reload_bag()
    self._cur_menu_mode_state = cooking_module.menu_mode_state.replace
    self:_refresh_bag_ui_show_state(true)
    self:_refresh_menu_mode_ui()
    self._ingredient_cell_panel:refresh_cell_item_select(cell_cls)
    self._ingredient_cell_panel:refresh_batch_cook_ui_show_state()
    UIUtil.set_active(self._obj_slider_num, self._cur_menu_mode_state == cooking_module.menu_mode_state.none)
  end
end

function M:_refresh_chef_level_item_show()
  if is_null(self._chef_level_item) then
    return
  end
  local is_show = self._tog_type == cooking_module.cook_view_mode.menu_mode and (self._cur_menu_mode_state or cooking_module.menu_mode_state.none) == cooking_module.menu_mode_state.none
  self._chef_level_item:set_active(is_show)
  if is_show then
    self._chef_level_item:refresh()
  end
end

function M:_reset_menu_mode_state()
  if self._cur_menu_mode_state == cooking_module.menu_mode_state.none then
    return
  end
  if self._cur_menu_mode_state == cooking_module.menu_mode_state.guess and not_null(self._cook_guess_panel) then
    self._cook_guess_panel:change_state(EUIState.Hide)
  end
  self._cur_menu_mode_state = cooking_module.menu_mode_state.none
  cooking_module:set_select_ingredient_data(nil)
  self:_refresh_menu_mode_ui()
end

function M:_refresh_mode_tog_state()
  if is_null(self._tog_change_mode) then
    return
  end
  local is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFreeCook)
  local can_change = self:get_menu_mode_state() == cooking_module.menu_mode_state.none
  UIUtil.set_active(self._tog_change_mode, is_open and can_change)
end

function M:_refresh_menu_mode_ui()
  self:_refresh_mode_tog_state()
  self:_refresh_chef_level_item_show()
  self:_refresh_cookware_red()
  self:_refresh_now_select_daily_tip()
  if self._cur_menu_mode_state == cooking_module.menu_mode_state.replace then
    local data = cooking_module:get_select_ingredient_data()
    local info = data.info
    self._tag_item:refresh(info, true)
    if string.is_valid(info.tag) then
      self:_refresh_tag_ui(info)
    else
      self:_refresh_id_ui(info)
    end
    self._ingredient_cell_panel:refresh_batch_cook_ui_show_state()
  elseif self._cur_menu_mode_state == cooking_module.menu_mode_state.guess then
    UIUtil.set_active(self._btn_start_cook, true)
    UIUtil.set_active(self._btn_cook_guess, false)
    self:refresh_cook_btn_interactable()
  else
    self:_refresh_cook_guess_btn_state()
  end
end

function M:_refresh_id_ui(info)
  local id = info.id
  local txt = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Tips_Specific")
  UIUtil.set_text(self._txt_tips, string.format(txt, item_module:get_item_name_by_id(id)))
end

function M:_refresh_tag_ui(info)
  local all_tags = {}
  for part in string.gmatch(info.tag, "[^|]+") do
    table.insert(all_tags, part)
  end
  local rank_str = ""
  local tag_names = {}
  for _, tags in ipairs(all_tags) do
    local rank, tag_name = self:_get_tag_name(tags)
    if not string.is_valid(rank_str) then
      rank_str = rank
    end
    if string.is_valid(tag_name) then
      table.insert(tag_names, tag_name)
    end
  end
  local txt = ""
  if string.is_valid(rank_str) then
    if #tag_names <= 1 then
      txt = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Tips_WithQuality_1", rank_str, tag_names[1] or "")
    else
      txt = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Tips_WithQuality_2", rank_str, tag_names[1], tag_names[2])
    end
  elseif #tag_names <= 1 then
    txt = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Tips_WithoutQuality_1", tag_names[1] or "")
  else
    txt = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Tips_WithoutQuality_2", tag_names[1], tag_names[2])
  end
  UIUtil.set_text(self._txt_tips, txt)
end

function M:_show_ingredient_mismatch_tips(config_id)
  local name = item_module:get_item_name_by_id(config_id)
  UIUtil.show_tips(string.format(UIUtil.get_text_by_id("Cook_Put_Error_NotMatch_Tips"), name))
end

function M:_get_tag_name(tags)
  local tag_int = 0
  local rank_str = ""
  local tag_name = ""
  for tag in string.gmatch(tags, "[^&]+") do
    tag_int = TagUtil.tag_string_to_uint(tag)
    if tag_int == EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_purple then
      rank_str = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Quality_Purple")
    elseif tag_int == EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_golden then
      rank_str = UIUtil.get_text_by_id("Cook_Recipe_FoodType_Quality_Gold")
    else
      tag_name = TagUtil.get_tag_name_in_game_by_string(tag)
    end
  end
  return rank_str, tag_name
end

return M
