luca_edit_module = luca_edit_module or {}
luca_edit_module.slot_num = 10
luca_edit_module.item_state = {
  unlocked = 0,
  equipped = 1,
  locked = 2
}
luca_edit_module.slot_state = {
  equipped = 0,
  empty = 1,
  locked = 2,
  conflict = 3
}
luca_edit_module.detail_state = {
  equip = 0,
  unequip = 1,
  slot_full = 2,
  replace = 3,
  not_in_bag = 4
}
luca_edit_module.lock_state = {
  not_npc = 0,
  npc_unmet = 1,
  npc_met = 2
}
luca_edit_module.from_type = {
  npc = 1,
  tree_level = 2,
  other_star = 3,
  season = 4
}
luca_edit_module.equip_result = {
  ok = 1,
  replace = 2,
  slot_full = 3,
  not_in_bag = 4,
  invalid = 5
}
luca_edit_module.text_id = {
  click_locked = "PlanetTreeLucaEditNewPage_txt_30",
  no_change = "PlanetTreeLucaEditNewPage_txt_31",
  replaced = "PlanetTreeLucaEditNewPage_txt_25",
  remove_all_title = "PlanetTreeLucaEditNewPage_TextEx_19",
  remove_all_content = "PlanetTreeLucaEditNewPage_txt_29",
  replace_ask = "PlanetTreeLucaEditNewPage_txt_24",
  exit_ask = "PlanetTreeLucaEditNewPage_txt_32"
}
return luca_edit_module
