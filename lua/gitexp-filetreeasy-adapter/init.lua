-- gitexp-filetreeasy-adapter — shows in filetreeasy the version checked out by
-- gitexp.
--
-- While the gitexp panel is displayed and a commit is checked out, according
-- to config.mode:
--   "alt"      the temporary worktree is shown as a pinned alt root next to the
--              original roots. The directories open in the repository are
--              opened in the worktree root, and the open state of the
--              directories below both stays synchronized (see sync.lua);
--   "replace"  the roots equal to or below the repository are moved below the
--              worktree (filetreeasy.replace_root); when no root lies below the
--              repository, the worktree is added as an alt root.
-- On return to the original working tree and when the gitexp panel is closed,
-- everything added is removed (alt root, link, moved roots are moved back) and
-- the unmodified worktree buffers that are not displayed are deleted.
local sync = require("gitexp-filetreeasy-adapter.sync")

local M = {}

M.config = {
  -- "alt" or "replace", see above.
  mode                 = "alt",
  -- "alt": open in the worktree root the directories open in the repository.
  -- "replace": carry the open directories and the cursor over.
  keep_state           = true,
  -- "alt": keep the open state of both trees synchronized.
  sync_open            = true,
  -- "replace": add the worktree as an alt root when no root lies below the
  -- repository.
  fallback_alt_root    = true,
  -- :bdelete the unmodified worktree buffers that are not displayed in any
  -- window, on return to the original working tree and on panel close.
  close_hidden_buffers = true,
  -- Return to the original working tree (:Gitexp back) when the panel closes.
  back_on_close        = false,
}

-- What the adapter currently shows:
--   { kind = "alt", top = path, root = worktree }
--   { kind = "replace", top = path, root = worktree, alt = boolean }
local active = nil

local function is_under(path, root)
  return path == root or vim.startswith(path, root .. "/")
end

local function filetreeasy()
  local ok, ft = pcall(require, "filetreeasy")
  if ok and ft.replace_root and ft.on and ft.find_nodes then return ft end
  return nil
end

local function has_root(ft, path)
  for _, e in ipairs(ft.roots().entries()) do
    if e.path == path then return true end
  end
  return false
end

local function close_hidden_buffers(root)
  if not root then return end
  local shown = {}
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    shown[vim.api.nvim_win_get_buf(win)] = true
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if not shown[buf] and vim.bo[buf].buflisted and not vim.bo[buf].modified then
      local name = vim.api.nvim_buf_get_name(buf)
      if name ~= "" and is_under(name, root) then
        pcall(vim.cmd.bdelete, buf)
      end
    end
  end
end

-- Remove from filetreeasy everything the adapter added.
local function hide(ft)
  if not active then return end
  local a = active
  active = nil
  if a.kind == "alt" then
    sync.unlink()
    ft.roots().remove(a.root)
    ft.reload()
  elseif a.alt then
    ft.roots().remove(a.root)
    ft.reload()
  else
    ft.replace_root(a.root, a.top, { keep_state = M.config.keep_state })
  end
end

-- Show worktree root, checked out from repository top.
local function show(ft, top, root)
  if active and active.top == top and active.root == root then return end
  hide(ft)

  if M.config.mode == "replace" then
    local moved = ft.replace_root(top, root, { keep_state = M.config.keep_state })
    if moved > 0 then
      active = { kind = "replace", top = top, root = root, alt = false }
    elseif M.config.fallback_alt_root and not has_root(ft, root) then
      ft.roots().add(root, { alt = true, pinned = true })
      ft.reload()
      active = { kind = "replace", top = top, root = root, alt = true }
    end
    return
  end

  if has_root(ft, root) then return end
  ft.roots().add(root, { alt = true, pinned = true })
  ft.reload()
  if M.config.keep_state then sync.mirror_all(top, root) end
  if M.config.sync_open then sync.link(top, root) end
  active = { kind = "alt", top = top, root = root }
end

---Handler of `User GitexpSwitch`.
---@param d { top: string, old_root: string, new_root: string, old_hash: string|nil, new_hash: string|nil }
function M.on_switch(d)
  if not d or not d.top then return end
  if M.config.close_hidden_buffers and d.new_hash == nil and d.old_root ~= d.new_root then
    close_hidden_buffers(d.old_root)
  end
  local ft = filetreeasy()
  if not ft then return end
  if d.new_hash then show(ft, d.top, d.new_root) else hide(ft) end
end

---Handler of `User GitexpOpen`.
---@param d { top: string, worktree: string|nil, hash: string|nil }
function M.on_open(d)
  local ft = filetreeasy()
  if not ft or not d or not d.top then return end
  if d.hash and d.worktree then show(ft, d.top, d.worktree) end
end

---Handler of `User GitexpClose`.
---@param d { top: string, worktree: string|nil, hash: string|nil }
function M.on_close(d)
  if M.config.back_on_close and d and d.hash then
    local ok, gitexp = pcall(require, "gitexp")
    if ok then gitexp.back() end
  end
  local ft = filetreeasy()
  if ft then hide(ft) end
  if M.config.close_hidden_buffers and d then close_hidden_buffers(d.worktree) end
end

function M.setup(opts)
  M.config = vim.tbl_extend("force", M.config, opts or {})
  local aug = vim.api.nvim_create_augroup("gitexp_filetreeasy_adapter", { clear = true })
  local handlers = {
    GitexpSwitch = M.on_switch,
    GitexpOpen   = M.on_open,
    GitexpClose  = M.on_close,
  }
  for pattern, fn in pairs(handlers) do
    vim.api.nvim_create_autocmd("User", {
      group    = aug,
      pattern  = pattern,
      callback = function(ev) fn(ev.data) end,
    })
  end
end

return M
