-- Yazi init. Linked to ~/.config/yazi/init.lua.
-- Guarded with pcall so Yazi starts cleanly before `ya pkg install` has run.

local ok_git, git = pcall(require, "git")
if ok_git then
  git:setup({ order = 1500 })
end

local ok_se, smart_enter = pcall(require, "smart-enter")
if ok_se then
  smart_enter:setup({ open_multi = true })
end
