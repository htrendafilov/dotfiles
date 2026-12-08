return {
  'stevearc/oil.nvim',
  lazy = false, -- needed so `nvim <dir>` opens oil
  opts = {
    default_file_explorer = true,
    view_options = { show_hidden = true },
  },
  keys = {
    { '-', '<cmd>Oil<cr>', desc = 'Open parent directory (oil)' },
  },
}
