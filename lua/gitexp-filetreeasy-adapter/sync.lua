-- Open state synchronization between two filetreeasy directories.
--
-- While a pair (a, b) is linked, opening or collapsing a directory strictly
-- below one side applies the same state to the directory at the same relative
-- path below the other side, in the same view. Opening one side itself opens
-- below it the directories open below the other.
local M = {}

local pair  = nil   -- { a, b }
local unsub = {}
local busy  = false

local function ft() return require("filetreeasy") end

local function is_under(path, root)
  return path == root or vim.startswith(path, root .. "/")
end

-- Displayed directory node of view whose path is path, or nil.
local function displayed_dir(view, path)
  for _, n in ipairs(ft().find_nodes(view, path)) do
    if n.is_dir and n.children and (n.ghost or view.open[n]) then return n end
  end
  return nil
end

local function child_named(node, name)
  for _, c in ipairs(node.children or {}) do
    if c.name == name then return c end
  end
  return nil
end

-- Open below dst the directories open below src, in view. dst itself is
-- opened too unless keep_dst is true.
function M.mirror(view, src, dst, keep_dst)
  local s = displayed_dir(view, src)
  if not s then return end
  local d
  for _, n in ipairs(ft().find_nodes(view, dst)) do
    if n.is_dir then d = n; break end
  end
  if not d then return end
  if not d.ghost and not keep_dst then view:set_open(d, true) end

  local function walk(sn, dn)
    if not dn.children then return end
    for _, c in ipairs(sn.children or {}) do
      if c.is_dir and view.open[c] then
        local t = child_named(dn, c.name)
        if t and t.is_dir then
          view:set_open(t, true)
          walk(c, t)
        end
      end
    end
  end
  walk(s, d)
end

-- Open below dst the directories open below src, in every view.
function M.mirror_all(src, dst)
  ft().each_view(function(view) M.mirror(view, src, dst) end)
end

-- Apply is_open to the directory rel below root. Opening opens the missing
-- ancestors; collapsing only reaches loaded directories.
local function apply(view, root, rel, is_open)
  local node = displayed_dir(view, root)
  if not node then return end
  local parts = vim.split(rel, "/", { plain = true })
  for i, part in ipairs(parts) do
    local child = child_named(node, part)
    if not child or not child.is_dir then return end
    if i < #parts then
      if not child.children then
        if not is_open then return end
        view:set_open(child, true)
        if not child.children then return end
      elseif is_open and not view.open[child] then
        view:set_open(child, true)
      end
    end
    node = child
  end
  view:set_open(node, is_open)
end

local function on_toggle(node, view, is_open)
  if busy or not pair or not node.path then return end
  busy = true
  local ok, err = pcall(function()
    for _, side in ipairs({ { pair[1], pair[2] }, { pair[2], pair[1] } }) do
      local from, to = side[1], side[2]
      if node.path == from then
        if is_open then M.mirror(view, to, from, true) end
      elseif is_under(node.path, from) then
        apply(view, to, node.path:sub(#from + 2), is_open)
      end
    end
  end)
  busy = false
  if not ok then error(err) end
end

-- Link a and b, replacing any previous link.
function M.link(a, b)
  M.unlink()
  pair  = { a, b }
  unsub = {
    ft().on("dir_open",     function(node, view) on_toggle(node, view, true)  end),
    ft().on("dir_collapse", function(node, view) on_toggle(node, view, false) end),
  }
end

function M.unlink()
  for _, fn in ipairs(unsub) do fn() end
  unsub = {}
  pair  = nil
end

function M.linked()
  return pair ~= nil
end

return M
