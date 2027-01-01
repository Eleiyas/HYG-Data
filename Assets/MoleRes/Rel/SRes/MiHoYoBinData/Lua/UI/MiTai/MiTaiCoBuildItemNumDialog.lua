local M = G.Class("MiTaiCoBuildItemNumDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTai/MiTaiCoBuildItemNumDialog"
  self.config.type = EUIType.Dialog
  self._is_sending = false
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:close_self()
  end)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_exit, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_add, function()
    self._slider.value = self._cur_num + 1
  end)
  self:bind_callback(self._btn_reduce, function()
    self._slider.value = self._cur_num - 1
  end)
  self:bind_callback(self._btn_yes, function()
    if self._is_sending then
      UIUtil.show_tips_by_text_id("RetFrequent")
      return
    end
    self._is_sending = true
    CsMiTaiModuleUtil.TryDepositMaterial(self._order.GroupId, self._order.Id, self._mat_id, self._cur_num, function(rsp)
      if is_null(self.trans) or is_null(rsp) then
        return
      end
      self._is_sending = false
      if rsp.Retcode == 0 then
        self:close_self()
      end
    end)
  end)
  self:bind_callback(self._slider, function(value)
    if self._cur_num == value then
      return
    end
    self._cur_num = value
    self._cur_num = math.modf(self._cur_num)
    UIUtil.set_text(self._txt_cur_num, UIUtil.get_text_by_id("Item_Num") .. self._cur_num)
  end)
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self._mat_id = extra_data.mat_id
  self._max_num = extra_data.max_num
  self._order = extra_data.order
  self._player_has_num = extra_data.player_has_num
  self._max_num = math.min(self._max_num, self._player_has_num)
  self._cur_num = self._max_num
  self._slider.minValue = 1
  self._slider.maxValue = self._max_num
  self._slider.value = self._max_num
  self._slider.interactable = self._max_num > 1
  UIUtil.set_text(self._txt_coin, tostring(self._player_has_num))
  UIUtil.set_text(self._txt_cur_num, UIUtil.get_text_by_id("Item_Num") .. self._cur_num)
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), self._mat_id)
  if item_cfg then
    UIUtil.set_image(self._img_coin, item_cfg.icon, self:get_load_proxy())
  end
  self._is_sending = false
end

return M
