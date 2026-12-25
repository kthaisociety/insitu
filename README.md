# insitu

<img width="400" height="225" alt="test" src="assets/demo.gif" />

Neovim plugin to accelerate coding while in complete control.

The point is to accelerate coding using agents while remaining in complete control. This is achieved by not abstracting the coding process with a chat interface. Use keybinds to launch agents to write directly where you are looking, while retaining context of the entire codebase.

Inspired by [99](https://github.com/ThePrimeagen/99) by ThePrimeagen.

## Requirements
- Neovim >= 0.10
- An [ACP](https://agentclientprotocol.com/get-started/introduction) agent, default [OpenCode](https://github.com/anomalyco/opencode)

Verify with `:checkhealth insitu`.

## Install
lazy.nvim / LazyVim:

```lua
{ "kthaisociety/insitu", opts = {} }
```

vim.pack:

```lua
vim.pack.add({ "https://github.com/kthaisociety/insitu" })
require("insitu").setup()
```

## Configuration
Defaults:

```lua
{
  harness = "opencode",
  model = "opencode/deepseek-v4.1-flash-free", -- nil uses the harness default
  effort = "high", -- nil uses the model default
  animations = true,
  indicator_order = "created", -- or "id"
  show_task_status = true,
  persistence = { -- how long each op's task is drawn
    explain = "always", -- until closed with <C-c>
    replace = "running", -- only while the turn runs
    implement = "none", -- not at all
  },
  show_detail_instructions = true, -- false shows the answer alone
  task_body_lines = 1, -- lines of the answer shown inline, 1 to 4
  hints = true,
  keymaps = true, -- false to map require("insitu.ops") yourself
  commands = true, -- false to skip the :Insitu commands
  -- popup_border = "rounded", -- unset, popups follow 'winborder'
}
```

### Task persistence
`persistence` says how long an operation's task is drawn, and when it closes:

| value | |
|-------|-|
| `"none"` | never drawn |
| `"running"` | drawn while the turn runs, closed once it is over |
| `"always"` | drawn until closed with `<C-c>`, or until its text goes |

A turn that is cancelled or fails keeps whatever the agent had answered before
it stopped, and its status line says which of the two happened. Under
`"always"`, `implement` consumes a cut prompt when the task closes rather than
when the turn ends.

### Popup borders
`popup_border` takes any border `nvim_open_win()` takes: a name such as
`"rounded"`, or a table of the eight characters. Unset, the popups follow
`'winborder'`. Once they have a border, from either, they carry a title saying
what the popup shows, and the agent it concerns as a footer.

### Harness
Any other ACP agent works as a `harness` table:

```lua
harness = {
  cmd = { "claude-agent-acp" },
  modes = { read = "plan", write = "default" }, -- the agent's mode ids
}
```

## Keymaps
Operations are keyed by what the agent may touch. Each acts on the visual
selection, or on the current line when there is none.

Shift asks for extra instructions before running. Escape cancels; an empty
answer runs the operation as it would run without the modifier.

| access | Keys | Shift | Action |
|--------|------|-------|--------|
| read | `<leader>ax` | `<leader>aX` | Explain, again to open a float |
| write here | `<leader>ar` | `<leader>aR` | Replace the selection with the answer |
| write anywhere | `<leader>ai` | `<leader>aI` | Carry out the selection, editing files |
| write anywhere | `<leader>ac` | `<leader>aC` | Implement and cut the prompt |

`<leader>a?` lists every operation, to discover what there is.

| Keys | Action |
|------|--------|
| `<leader>ad` | Full response of the task under the cursor |
| `<C-c>` | Close the task under the cursor |

Agent administration lives behind `<leader>am`. A `{n}` count is the agent id,
no count acts on the selected agent.

| Keys | Action |
|------|--------|
| `<leader>amn` | New agent |
| `{n}<leader>ams` | Select agent `n`, or pick one |
| `{n}<leader>amd` | Delete agent `n` |
| `{n}<leader>amc` | Cancel agent `n`'s running task |
| `{n}<leader>amh` | Show agent `n`'s prompts and answers |

See `:help insitu`.

# Development

## Setup

    brew install lua stylua selene nvim opencode
    git config core.hooksPath .githooks

## Workflow
Pre-commit hook checks formatting and lint.

    # format
    stylua .

    # lint
    selene .
