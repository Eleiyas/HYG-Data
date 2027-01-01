local M = G.Class("NpcDispatchOptionStackDialog", "UI/PacketView/OptionStack/PacketOptionStackDialog")
local base = G.PacketOptionStackDialog

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_set_title()
  self:_hide_now_select_objs()
end

function M:_refresh()
  base._refresh(self)
end

function M:_refresh_item_guids()
  base._refresh_item_guids(self)
  local unlocked_guids = {}
  local locked_guids = {}
  for _, guid in ipairs(self._all_item_guids) do
    if not is_null(self._locked_guids[guid]) then
      table.insert(locked_guids, guid)
    else
      table.insert(unlocked_guids, guid)
    end
  end
  for _, guid in ipairs(locked_guids) do
    table.insert(unlocked_guids, guid)
  end
  self._all_item_guids = unlocked_guids
end

function M:_get_item_by_index(index)
  local item_data = base._get_item_by_index(self, index)
  item_data.index = index
  return item_data
end

function M:_hide_now_select_objs()
  if not_null(self._trans_select) then
    UIUtil.set_active(self._trans_select, false)
  end
end

function M:_set_title()
  UIUtil.set_text_by_id(self._txt_title, "DispatchPacketPage_txt_supplies_9")
end

return M
