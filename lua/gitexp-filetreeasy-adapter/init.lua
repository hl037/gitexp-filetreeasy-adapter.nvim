-- gitexp-filetreeasy-adapter — keeps filetreeasy roots on the version selected
-- in gitexp.
--
-- On `User GitexpSwitch`:
--   * the filetreeasy roots equal to or below the previous version directory
--     are moved below the new one (filetreeasy.replace_root), with the open
--     directories and the cursor;
--   * when no root lies below the previous version, the new version directory
--     is added as an alt root, removed again on the next switch;
--   * on return to the original working tree, the unmodified buffers of the
--     temporary worktree that are no longer displayed are deleted (:bdelete).
local M = {}

M.config = {
  -- Move the filetreeasy roots to the new version directory.
  follow_root          = true,
  -- Carry the open directories and the cursor over to the new version.
  keep_state           = true,
  -- Add the new version directory as an alt root when no root lies below the
  -- previous version directory.
  fallback_alt_root    = true,
  -- On return to the original working tree, :bdelete the unmodified worktree
  -- buffers that are not displayed in any window.
  close_hidden_on_back = true,
}

-- Alt roots added by the adapter: path -> true.
local added = {}

local function is_under(path, root)
  return path == root or vim.startswith(path, root .. "/")
end

local function filetreeasy()
  local ok, ft = pcall(require, "filetreeasy")
  return ok and ft or nil
end

local function follow_root(ft, d)
  local roots = ft.roots()
  local new_is_worktree = d.new_hash ~= nil

  if added[d.old_root] then
    added[d.old_root] = nil
    roots.remove(d.old_root)
    if new_is_worktree then
      roots.add(d.new_root, { alt = true })
      added[d.new_root] = true
    end
    ft.reload()
    return
  end

  local moved = ft.replace_root(d.old_root, d.new_root, { keep_state = M.config.keep_state })
  if moved == 0 and M.config.fallback_alt_root and new_is_worktree then
    roots.add(d.new_root, { alt = true })
    added[d.new_root] = true
    ft.reload()
  end
end

local function close_hidden_buffers(root)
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

---@param d { top: string, old_root: string, new_root: string, old_hash: string|nil, new_hash: string|nil }
function M.on_switch(d)
  if not d or not d.old_root or not d.new_root then return end
  if M.config.close_hidden_on_back and d.new_hash == nil and d.old_root ~= d.new_root then
    close_hidden_buffers(d.old_root)
  end
  if not M.config.follow_root or d.old_root == d.new_root then return end
  local ft = filetreeasy()
  if not ft or not ft.replace_root then return end
  follow_root(ft, d)
end

function M.setup(opts)
  M.config = vim.tbl_extend("force", M.config, opts or {})
  local aug = vim.api.nvim_create_augroup("gitexp_filetreeasy_adapter", { clear = true })
  vim.api.nvim_create_autocmd("User", {
    group    = aug,
    pattern  = "GitexpSwitch",
    callback = function(ev) M.on_switch(ev.data) end,
  })
end

return M
