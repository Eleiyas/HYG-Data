local M = G.Class("SharePlatformItem", G.UIBase)
local base = G.UIBase

local function build_share_request(share_cfg, custom_params)
  local share_title = ""
  local share_content = ""
  local topics = {}
  local url = ""
  local url_title = ""
  local is_cn = CsGameManagerUtil.gameConfig:IsCN()
  if is_cn then
    share_title = UIUtil.get_text_by_id("BPhotoShareCfgTitle1CN") or ""
    share_content = UIUtil.get_text_by_id("BPhotoShareCfgContentType1CN") or ""
    local tag = UIUtil.get_text_by_id("BPhotoShareCfgTopics1CN")
    if share_cfg.shareplatform == "HYPERION_IMAGE" then
      tag = UIUtil.get_text_by_id("BPhotoShareCfgTopics1CN_HYPERION")
    end
    if tag then
      table.insert(topics, tag)
    end
  else
    share_title = UIUtil.get_text_by_id("BPhotoShareCfgTitle2OS") or ""
    share_content = UIUtil.get_text_by_id("BPhotoShareCfgContentType2OS") or ""
    local tag = UIUtil.get_text_by_id("BPhotoShareCfgTopics2OS")
    if tag then
      table.insert(topics, tag)
    end
    if share_cfg.shareplatform == "HoYoLAB_POST" then
      url = UIUtil.get_text_by_id("BPhotoShareCfgLinkHoyolab")
      url_title = UIUtil.get_text_by_id("BPhotoShareCfgTitle2OS")
    end
  end
  if custom_params then
    if custom_params.title ~= nil then
      share_title = custom_params.title
    end
    if custom_params.content ~= nil then
      share_content = custom_params.content
    end
    if custom_params.topics ~= nil then
      topics = custom_params.topics
    end
    if custom_params.url ~= nil then
      url = custom_params.url
    end
    if custom_params.url_title ~= nil then
      url_title = custom_params.url_title
    end
  end
  return share_title, share_content, topics, url, url_title
end

local function handle_share_notification(result)
  if result == -1 then
    UIUtil.show_tips_by_text_id("BPhotoShareFailed")
  elseif result == -3 then
    UIUtil.show_tips_by_text_id("BPhotoShareCfgNotInstalled")
  end
end

local function share_photo_to_platform(share_cfg, photo_data, on_share_notification, custom_params)
  if share_cfg == nil or photo_data == nil then
    return
  end
  if CsShareManagerUtil.GetShareIsBlock() or CsShareManagerUtil.GetChannelIsBlockByChannelStr(share_cfg.shareplatform) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  local share_title, share_content, topics, url, url_title = build_share_request(share_cfg, custom_params)
  CsShareManagerUtil.SharePhoto(share_cfg.shareplatform, on_share_notification, photo_data:GetOrCreateTempDecryptedFile(), share_title, share_content, topics, url, url_title)
end

function M:init()
  base.init(self)
  self.friend_data = nil
  self._select_callback = nil
  self.index = -1
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:_add_ui_listener()
  if not is_null(self._btn_share) then
    self:bind_callback(self._btn_share, pack(self, M._on_btn_share_click))
  end
end

function M:_on_btn_share_click()
  local data = self._cur_share_cfg
  if data == nil then
    return
  end
  local cur_photo = self._cur_photo_data
  if self._share_click_callback ~= nil then
    self._share_click_callback(data, cur_photo)
    return
  end
  if cur_photo == nil then
    return
  end
  share_photo_to_platform(data, cur_photo, pack(self, M._on_share_notification), self._custom_share_params)
end

function M:refresh(share_cfg, photo_data, share_click_callback, custom_share_params)
  self._cur_photo_data = photo_data
  self._cur_share_cfg = share_cfg
  self._share_click_callback = share_click_callback
  self._custom_share_params = custom_share_params
  self:_refresh_icon()
end

function M:_refresh_icon()
  local data = self._cur_share_cfg
  if data == nil then
    return
  end
  local icon_path = data.icon
  UIUtil.set_image(self._img_icon, icon_path, self:get_load_proxy())
end

function M:_on_share_notification(result)
  handle_share_notification(result)
end

M.share_photo_to_platform = share_photo_to_platform
M.handle_share_notification = handle_share_notification
return M
