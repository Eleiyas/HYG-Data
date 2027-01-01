local M = G.Class("XmeisheXoidsePreviewManager")

function M:__ctor()
  self._model = nil
  self._model_path = nil
  self._is_show = false
  self._view_name = nil
end

function M:show_item(rect_trans, item_id, call_back, view_name)
  if self._cur_item_id == item_id and self._view_name == view_name then
    self._rect_trans = rect_trans
    Logger.LogWarning("show item failed point 1")
    return
  end
  self._cur_item_id = item_id
  self._view_name = view_name
  self._rect_trans = rect_trans
  self._show_item_call_back = call_back
  if not self._ready then
    Logger.LogWarning("show item failed point 2")
    return
  end
  ModelPreviewManagerIns:show_item_by_id(rect_trans, item_id, pack(self, self._on_model_load), {view_name = view_name})
end

return M
