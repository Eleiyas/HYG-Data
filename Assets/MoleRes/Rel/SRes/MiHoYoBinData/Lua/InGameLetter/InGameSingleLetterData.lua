local M = G.Class("InGameSingleLetterData")
M._cname = "InGameSingleLetterData"
M.Letter_From_Type_Enum = {LetterFromCustomized = 0, LetterFromNpc = 1}
M.Letter_To_Type_Enum = {LetterToPlayerName = 0, LetterToNpcFavor = 1}
local _cached_from_customized_str, _cached_from_npc_str, _cached_to_player_str, _cached_to_npc_favor_str

local function _get_from_customized_str()
  if not _cached_from_customized_str then
    _cached_from_customized_str = string.lower(CsUIUtil.GetEnumStr(typeof(LetterFromType), M.Letter_From_Type_Enum.LetterFromCustomized))
  end
  return _cached_from_customized_str
end

local function _get_from_npc_str()
  if not _cached_from_npc_str then
    _cached_from_npc_str = string.lower(CsUIUtil.GetEnumStr(typeof(LetterFromType), M.Letter_From_Type_Enum.LetterFromNpc))
  end
  return _cached_from_npc_str
end

local function _get_to_player_str()
  if not _cached_to_player_str then
    _cached_to_player_str = string.lower(CsUIUtil.GetEnumStr(typeof(LetterToType), M.Letter_To_Type_Enum.LetterToPlayerName))
  end
  return _cached_to_player_str
end

local function _get_to_npc_favor_str()
  if not _cached_to_npc_favor_str then
    _cached_to_npc_favor_str = string.lower(CsUIUtil.GetEnumStr(typeof(LetterToType), M.Letter_To_Type_Enum.LetterToNpcFavor))
  end
  return _cached_to_npc_favor_str
end

function M:update_with_server_data(server_letter)
  self._cfg_initialized = false
  self._cfg = nil
  self._icon_cfg = nil
  self.has_loaded_icon_cfg = false
  self.Guid = server_letter.Guid
  self.ConfigId = server_letter.ConfigId
  self.IsRewardTaken = server_letter.IsRewardTaken
  self.Rewards = self:server_rewards_to_rewards(server_letter.Rewards)
  self.IsRead = server_letter.IsRead
  self.SendTime = server_letter.SendTime
  self.LetterType = server_letter.LetterType
  self.IsBuffered = server_letter.IsBuffered
  self.NpcFavorLevel = server_letter.NpcFavorLevel
  self.ExpiryTime = server_letter.ExpiryTime
  self.FromName = {
    NicknameId = server_letter.FromName.NicknameId,
    CustomizedName = server_letter.FromName.CustomizedName,
    NpcId = server_letter.FromName.NpcId
  }
  self.ToName = {
    NicknameId = server_letter.ToName.NicknameId,
    CustomizedName = server_letter.ToName.CustomizedName,
    NpcId = server_letter.ToName.NpcId
  }
  self.VarList = {}
  self.NpcId = server_letter.NpcId
  if not is_null(server_letter.VarList) then
    for _, server_var in ipairs(array_to_table(server_letter.VarList)) do
      if DetailOneofCase.UintValue == server_var.DetailCase then
        table.insert(self.VarList, server_var.UintValue)
      elseif DetailOneofCase.IntValue == server_var.DetailCase then
        table.insert(self.VarList, server_var.IntValue)
      elseif DetailOneofCase.FloatValue == server_var.DetailCase then
        table.insert(self.VarList, server_var.FloatValue)
      elseif DetailOneofCase.DoubleValue == server_var.DetailCase then
        table.insert(self.VarList, server_var.DoubleValue)
      elseif DetailOneofCase.StringValue == server_var.DetailCase then
        table.insert(self.VarList, server_var.StringValue)
      elseif DetailOneofCase.U32Value == server_var.DetailCase then
        table.insert(self.VarList, server_var.U32Value)
      end
    end
  end
end

function M:get_prefab_path()
  self:_init_cfg()
  if is_null(self._cfg) then
    return "UI/InGameLetter/InGameLetterPaperPage"
  end
  if self.LetterType == LetterType.Item then
    if self._cfg.prefabid == 1 then
      return "UI/InGameLetter/DriftPaperClothPage"
    elseif self._cfg.prefabid == 4 then
      return "UI/InGameLetter/DriftPaperPage"
    elseif self._cfg.prefabid == 5 then
      return "UI/InGameLetter/DriftPaperHeXiaPage"
    elseif self._cfg.prefabid == 6 then
      return "UI/InGameLetter/DriftPaperTaFaPage"
    elseif self._cfg.prefabid == 7 then
      return "UI/InGameLetter/BirthdayPaperPage"
    end
    return "UI/InGameLetter/DriftPaperPage"
  end
  if self._cfg.prefabid == 1 then
  end
  if self._cfg.prefabid == 2 then
  end
  return "UI/InGameLetter/InGameLetterPaperPage"
end

function M:server_rewards_to_rewards(server_rewards)
  if is_null(server_rewards) then
    return {}
  end
  local rewards = {}
  for _, server_reward in ipairs(array_to_table(server_rewards.RewardItemList)) do
    local reward_tbl = {
      ItemConfigId = server_reward.ItemConfigId,
      Count = server_reward.Count,
      PhotoId = 0,
      PhotoKey = nil,
      BirthdayTime = 0
    }
    if not is_null(server_reward.Photo) then
      reward_tbl.PhotoId = tonumber(server_reward.Photo.ConfigId)
    end
    if not is_null(server_reward.PlayerPhotoExtension) then
      reward_tbl.PhotoKey = server_reward.PlayerPhotoExtension.PhotoKey
      reward_tbl.BirthdayTime = server_reward.PlayerPhotoExtension.BirthdayTime
    end
    table.insert(rewards, reward_tbl)
  end
  return rewards
end

function M:is_from_npc()
  self:_init_cfg()
  if is_null(self._cfg) then
    return false
  end
  local from_type_str = string.lower(self._cfg.fromtype:gsub("_", ""))
  return from_type_str == _get_from_npc_str()
end

function M:get_letter_to_color()
  self:_init_cfg()
  return self._cfg.colorfrom
end

function M:get_letter_from_str()
  self:_init_cfg()
  local ret_str = ""
  if is_null(self._cfg) then
    return ret_str
  end
  local from_type_str = string.lower(self._cfg.fromtype:gsub("_", ""))
  if from_type_str == _get_from_customized_str() then
    local param_str = self._cfg.fromparamstr
    ret_str = self._cfg.fromformatstr:gsub("%%s", function()
      return param_str
    end)
  end
  if from_type_str == _get_from_npc_str() then
    local npc_name = self:get_npc_nick_name(self.FromName)
    ret_str = self._cfg.fromformatstr:gsub("%%s", function()
      return npc_name
    end)
  end
  ret_str = self:_pre_process_content_effect(ret_str)
  return ret_str
end

function M:get_letter_to_color()
  self:_init_cfg()
  return self._cfg.colorto
end

function M:get_letter_to_str()
  self:_init_cfg()
  local ret_str = ""
  if is_null(self._cfg) then
    return ret_str
  end
  local to_type_str = string.lower(self._cfg.totype:gsub("_", ""))
  if to_type_str == _get_to_player_str() then
    local player_name = player_module:get_player_name()
    ret_str = self._cfg.toformatstr:gsub("%%s", function()
      return player_name
    end)
  end
  if to_type_str == _get_to_npc_favor_str() then
    local player_nick_name = self:get_player_nick_name(self.ToName.NicknameId, self.ToName.CustomizedName)
    ret_str = self._cfg.toformatstr:gsub("%%s", function()
      return player_nick_name
    end)
  end
  ret_str = self:_pre_process_content_effect(ret_str)
  return ret_str
end

function M:get_player_nick_name(nick_name_id, customized_name)
  if not is_null(nick_name_id) and 0 < nick_name_id then
    local player_nick_name_cfg = ExcelDataUtil.get_value(typeof(BPlayerNicknameCfg), nick_name_id)
    if not is_null(player_nick_name_cfg) then
      return UIUtil.get_text_by_id(player_nick_name_cfg.textidplayernickname)
    end
  end
  if not is_null(customized_name) and customized_name ~= "" then
    return customized_name
  end
  return player_module:get_player_name()
end

function M:get_npc_nick_name(lettername)
  local nick_name_id = lettername.NicknameId
  local customized_name = lettername.CustomizedName
  if not is_null(nick_name_id) and 0 < nick_name_id then
    local npc_nick_name_cfg = ExcelDataUtil.get_value(typeof(BNPCNicknameCfg), lettername.NpcId, nick_name_id)
    if not is_null(npc_nick_name_cfg) then
      return npc_nick_name_cfg.npcnickname
    end
  end
  if not is_null(customized_name) and customized_name ~= "" then
    return customized_name
  end
  local npc_id = lettername.NpcId
  if not is_null(npc_id) and 0 < npc_id then
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
    if not is_null(npc_cfg) then
      return npc_cfg.name
    end
  end
  return ""
end

function M:get_npc_icon()
  self:_init_cfg()
  if self:is_from_npc() and not is_null(self.NpcId) and self.NpcId > 0 then
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.NpcId)
    if not is_null(npc_cfg) and string.is_valid(npc_cfg.iconnamesmall) then
      return npc_cfg.iconnamesmall
    end
  end
  return nil
end

function M:get_icon()
  self:_init_cfg()
  if self._icon_cfg then
    return self._icon_cfg.iconpath
  end
  return nil
end

function M:get_icon_background()
  self:_init_cfg()
  if self._icon_cfg then
    return self._icon_cfg.backgroundpath
  end
  return nil
end

function M:get_icon_background_opened()
  self:_init_cfg()
  if self._icon_cfg then
    return self._icon_cfg.openbackgroundpath
  end
  return nil
end

function M:has_icon_cfg()
  self:_init_cfg()
  return self._icon_cfg ~= nil
end

function M:get_letter_name()
  self:_init_cfg()
  if is_null(self._cfg) then
    return ""
  end
  if string.is_valid(self._cfg.lettername) then
    return self._cfg.lettername
  end
  return ""
end

function M:get_relation()
  local favor_type = 1
  local favor_level = self.NpcFavorLevel
  local favor_level_cfgs = ExcelDataUtil.get_table(typeof(BFavorLevelCfg))[favor_type]
  local favor_level_cfg = favor_level_cfgs and favor_level_cfgs[favor_level]
  if not is_null(favor_level_cfg) then
    return favor_level_cfg.favordes
  end
  return ""
end

function M:get_letter_content_color()
  self:_init_cfg()
  return self._cfg.colorcontent
end

function M:get_letter_bg_img()
  self:_init_cfg()
  if is_null(self._cfg) then
    return nil
  end
  return self._cfg.formatpath
end

function M:get_letter_content()
  self:_init_cfg()
  if is_null(self._cfg) then
    return ""
  end
  local ret_str = self:_pre_process_content_effect(self._cfg.content)
  return ret_str
end

function M:has_postcard()
  return not is_null(self._photo_cfg)
end

function M:get_postcard_cfg()
  return self._photo_cfg
end

function M:need_show_rewards()
  self:_init_cfg()
  if is_null(self._cfg) then
    return false
  end
  return self._cfg.rewardshowtype == 1
end

function M:get_expire_time_seconds()
  self:_init_cfg()
  if is_null(self._cfg) then
    return 0
  end
  return self._cfg.expiretimeseconds or 0
end

function M:should_show_delete_btn()
  local guid = self.Guid
  return guid ~= nil and guid ~= 0
end

function M:_pre_process_content_effect(content)
  if #self.VarList > 0 then
    content = self:_format_content(content, self.VarList)
  end
  if string.find(content, "{Relation}") then
    content = content:gsub("{Relation}", self:get_relation())
  end
  content = CsInGameLetterModuleUtil.HandleReplaceStringEffect(content, self.NpcId)
  return content
end

function M:_format_content(content, args)
  local ret_str = content:gsub("%[#(%d+):?([^%]]*)%]", function(idx, fmt)
    local val = args[tonumber(idx) + 1]
    if val == nil then
      return ""
    end
    if fmt == "item" then
      local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), val)
      if not is_null(item_cfg) then
        return item_cfg.name
      end
    elseif fmt == "text" then
      return UIUtil.get_text_by_id(tostring(val))
    elseif fmt == "season_name" then
      local season_cfg = ExcelDataUtil.get_value(typeof(BThemeSeasonCfg), val)
      if not is_null(season_cfg) and string.is_valid(season_cfg.name) then
        return season_cfg.name
      end
    end
    return tostring(val)
  end)
  return ret_str
end

local _npc_to_icon_id_map

local function _build_npc_to_icon_id_map()
  local map = {}
  local cfg_table = ExcelDataUtil.get_table(typeof(BLetterProfilePictureCfg)) or {}
  for id, row in pairs(cfg_table) do
    local npc_id = row.npcid
    if not is_null(npc_id) and 0 < npc_id and (map[npc_id] == nil or id > map[npc_id]) then
      map[npc_id] = id
    end
  end
  return map
end

function M.get_npc_to_icon_id(npc_id)
  if _npc_to_icon_id_map == nil then
    _npc_to_icon_id_map = _build_npc_to_icon_id_map()
  end
  return _npc_to_icon_id_map[npc_id]
end

function M:_init_cfg()
  if self._cfg_initialized then
    return
  end
  if is_null(self._cfg) then
    self._cfg = ExcelDataUtil.get_value(typeof(BLetterCfg), self.ConfigId)
    if is_null(self._cfg) then
      self._cfg_initialized = true
      self.has_loaded_icon_cfg = true
      return
    end
  end
  if self.has_loaded_icon_cfg ~= true then
    local icon_cfg_id = 0
    local from_type_str = string.lower(self._cfg.fromtype:gsub("_", ""))
    if from_type_str == _get_from_npc_str() and not is_null(self.NpcId) and 0 < self.NpcId then
      icon_cfg_id = M.get_npc_to_icon_id(self.NpcId)
    elseif self._cfg.profilepictureid and 0 < self._cfg.profilepictureid then
      icon_cfg_id = self._cfg.profilepictureid
    end
    if icon_cfg_id and 0 < icon_cfg_id then
      self._icon_cfg = ExcelDataUtil.get_value(typeof(BLetterProfilePictureCfg), icon_cfg_id)
    end
    self.has_loaded_icon_cfg = true
  end
  local photoId = 0
  for _, reward in pairs(self.Rewards) do
    if 0 < reward.PhotoId then
      photoId = reward.PhotoId
      break
    end
  end
  self._cfg_initialized = true
end

return M
