# gitexp-filetreeasy-adapter.nvim

Bridge between [gitexp.nvim](https://github.com/hl037/gitexp.nvim) and
[filetreeasy.nvim](https://github.com/hl037/filetreeasy.nvim): the file tree
shows the version checked out in gitexp.

While the gitexp panel is displayed and a commit is checked out, according to
`mode`:

- `"alt"` (default): the temporary worktree is shown as a pinned alt root next
  to the original roots, so both versions can be compared. The directories
  open in the repository are opened in the worktree root, and the open state
  of the directories below both roots stays synchronized: opening or
  collapsing a directory on one side does the same on the other.
- `"replace"`: the filetreeasy roots equal to or below the repository are moved
  below the worktree, with their kind, position, open directories and cursor.
  When no root lies below the repository (e.g. the main root is a parent of
  it), the worktree is added as an alt root.

On return to the original working tree and when the gitexp panel is closed,
everything added is removed: alt root and synchronization, or roots moved back
to the repository. The unmodified buffers of the worktree that are not
displayed in any window are deleted (`:bdelete`). Reopening the panel while a
commit is checked out shows the worktree again.

## Requirements

- gitexp.nvim with the `User GitexpSwitch`, `GitexpOpen` and `GitexpClose`
  events
- filetreeasy.nvim with `replace_root()`, `on()`, `find_nodes()`,
  `each_view()` and pinned alt roots

## Installation

vim-plug:

```vim
Plug 'hl037/gitexp.nvim'
Plug 'hl037/filetreeasy.nvim'
Plug 'hl037/gitexp-filetreeasy-adapter.nvim'
```

```lua
require("gitexp-filetreeasy-adapter").setup()
```

## Configuration

```lua
require("gitexp-filetreeasy-adapter").setup({
  mode                 = "alt",  -- "alt" or "replace"
  keep_state           = true,   -- alt: open the same directories in the
                                 -- worktree root; replace: carry open
                                 -- directories and cursor over
  sync_open            = true,   -- alt: keep the open state of both trees
                                 -- synchronized
  fallback_alt_root    = true,   -- replace: add the worktree as alt root when
                                 -- no root lies below the repository
  close_hidden_buffers = true,   -- :bdelete hidden unmodified worktree buffers
                                 -- on return and on panel close
  back_on_close        = false,  -- :Gitexp back when the panel closes
})
```

Without `back_on_close`, closing the panel while a commit is checked out leaves
the working directory and the displayed windows in the worktree; files revealed
from there are added to the tree as regular alt roots.

Paths are compared as given: a filetreeasy root reached through a symbolic
link pointing inside the repository is not matched (gitexp uses resolved
paths).
