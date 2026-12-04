# gitexp-filetreeasy-adapter.nvim

Bridge between [gitexp.nvim](https://github.com/hl037/gitexp.nvim) and
[filetreeasy.nvim](https://github.com/hl037/filetreeasy.nvim): the file tree
follows the version selected in gitexp.

On each gitexp version switch (`User GitexpSwitch`):

- the filetreeasy roots equal to or below the previous version directory (the
  original repository or the temporary worktree) are moved below the new one,
  with their kind, position, open directories and cursor;
- when no root lies below the previous version (e.g. the main root is a parent
  of the repository), the new version directory is added as an alt root, and
  removed again on the next switch;
- on return to the original working tree, the unmodified buffers of the
  temporary worktree that are not displayed in any window are deleted
  (`:bdelete`), so that alt roots created for them are closed by
  `auto_close_empty_roots`.

## Requirements

- gitexp.nvim with the `User GitexpSwitch` event
- filetreeasy.nvim with `replace_root()`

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
  follow_root          = true,  -- move the filetreeasy roots to the new version
  keep_state           = true,  -- carry open directories and cursor over
  fallback_alt_root    = true,  -- add the version directory as alt root when
                                -- no root lies below the previous version
  close_hidden_on_back = true,  -- :bdelete hidden unmodified worktree buffers
                                -- on return to the original working tree
})
```

Paths are compared as given: a filetreeasy root reached through a symbolic
link pointing inside the repository is not moved (gitexp uses resolved paths).
