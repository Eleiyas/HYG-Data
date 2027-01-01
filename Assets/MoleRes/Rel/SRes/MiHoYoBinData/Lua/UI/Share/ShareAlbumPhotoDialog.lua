local M = G.Class("ShareAlbumPhotoDialog", G.UIWindow)
local base = G.UIWindow
local platform_cls = "UI/Share/SharePlatformItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PhotoAlbum/ShareAlbumPhotoDialog"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self._cur_photo_data = nil
  self._photo_share_platforms = {}
  self._cur_photo_path = ""
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_btn_listener()
  UIUtil.set_active(self._trans_platform_item, false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._cur_photo_data = self:get_extra_data()
  self:_refresh_cur_photo()
  self:_refresh_share_platform()
end

function M:_add_btn_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_refresh_cur_photo()
  self:_refresh_sprite()
  self:_refresh_date()
  self:_refresh_photographer(player_module:get_player_uid())
end

function M:_refresh_sprite()
  if self._cur_photo_data then
    self._cur_photo_data:LoadPhotoTextureAsync(function(has_tex)
      if has_tex then
        if not_null(self._cur_photo_data.photoSprite) then
          UIUtil.set_image(self._img_photo, self._cur_photo_data.photoSprite, self:get_load_proxy())
          self._img_aspect_fitter.aspectRatio = self._cur_photo_data.photoSprite.rect.width / self._cur_photo_data.photoSprite.rect.height
          self._need_refresh_sprite = false
        else
          self._need_refresh_sprite = true
        end
      end
    end)
  end
end

function M:_refresh_photographer(uid)
  UIUtil.set_text(self._txt_uid, "UID: " .. uid)
  UIUtil.set_text(self._txt_player_name, player_module:get_player_name())
end

function M:_refresh_date()
  local timestamp = math.floor(self._cur_photo_data.photoId / 1000)
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
  UIUtil.set_text(self._txt_date, TextMapFormatUtil.FormatDateYMD(date_time))
end

function M:_set_friend_head_icon(avatar_id)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_friend_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_refresh_share_platform()
  local share_cfg = ExcelDataUtil.get_table(typeof(BPhotoShareCfg)) or {}
  local share_cfg_list = dic_to_list_table(share_cfg) or {}
  table.sort(share_cfg_list, function(a, b)
    if a.datasorting == b.datasorting then
      return a.shareid < b.shareid
    end
    return a.datasorting < b.datasorting
  end)
  for _, v in ipairs(share_cfg_list) do
    local enable = photo_module:check_share_channel_enable(v)
    if enable then
      local item = self:_get_platform_item(v.shareid)
      item:set_active(true)
      item:refresh(v, self._cur_photo_data)
    else
      local exist = self._photo_share_platforms[v.shareid]
      if not is_null(exist) then
        exist:set_active(false)
      end
    end
  end
end

function M:_get_platform_item(share_id)
  local item = self._photo_share_platforms[share_id]
  if is_null(item) then
    local obj = UIUtil.load_prefab_set_parent(self._trans_platform_item, self._trans_root)
    item = self:add_panel(platform_cls, obj)
    self._photo_share_platforms[share_id] = item
  end
  return item
end

return M
