hl.window_rule({
  name = "metamorphosis-drop-dock",
  match = { class = "^metamorphosis$", initial_title = "^Metamorphosis dock$" },
  float = true,
  size = { 600, 600 },
  min_size = { 560, 560 },
  no_max_size = true,
  ["hyprbars:no_bar"] = true,
  border_size = 0,
  no_shadow = true,
})
