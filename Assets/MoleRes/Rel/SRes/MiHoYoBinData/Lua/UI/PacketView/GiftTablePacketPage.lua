local M = G.Class("GiftTablePacketPage", "UI/PacketView/NewPacketPage")
local base = G.NewPacketPage
local gift_tag = EntityTagTags.Tags.specialitem_present

function M:init()
  base.init(self)
  self.bag_show_type = back_bag_module.bag_show_type.gift_table
end

function M:on_open()
  base.on_open(self)
  if back_bag_module:get_item_num_by_tag(gift_tag) <= 0 then
    UIUtil.show_tips_by_text_id("FRIEND_GIFT_NONE_TO_SEND")
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._extra_data and self._extra_data.release_func then
    self._extra_data.release_func()
    self._extra_data.release_func = nil
  end
  EntityUtil.hide_or_show_all_avatar(true, 0.1, true)
end

return M
