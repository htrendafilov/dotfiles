-- Neovim config (managed in dotfiles; symlinked to ~/.config/nvim by home-manager)
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

local o = vim.opt
o.expandtab = true
o.shiftwidth = 2
o.number = true
o.relativenumber = true
o.ignorecase = true
o.smartcase = true
o.clipboard = 'unnamedplus'
o.scrolloff = 16
o.undofile = true

-- Bootstrap lazy.nvim (main branch, same as lazy-lock.json) on first start
local lazypath = vim.fn.stdpath('data') .. '/lazy/lazy.nvim'
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local out = vim.fn.system({
    'git', 'clone', '--filter=blob:none', '--branch=main',
    'https://github.com/folke/lazy.nvim.git', lazypath,
  })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({ { 'Failed to clone lazy.nvim:\n' .. out, 'ErrorMsg' } }, true, {})
    return
  end
end
vim.opt.rtp:prepend(lazypath)

require('lazy').setup({
  spec = { { import = 'plugins' } },
  lockfile = vim.fn.stdpath('config') .. '/lazy-lock.json',
  install = { colorscheme = { 'habamax' } },
  rocks = { enabled = false }, -- no luarocks plugins used
  checker = { enabled = false },
  change_detection = { notify = false },
})
