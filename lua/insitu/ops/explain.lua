local context = require("insitu.prompt.context")
local prompt = require("insitu.prompt")
local selection = require("insitu.selection")
local task = require("insitu.task")
local templates = require("insitu.prompt.templates")

local TYPE = "explain"

---Read: the agent never touches the buffer. Explains the selection in virtual
---lines. The full response is a <leader>ad away
---@param opts? insitu.OpOpts
return function(opts)
	opts = opts or {}
	-- a picker captures the selection before visual mode is gone
	local sel = opts.selection or selection.create()
	if not sel then
		return
	end

	-- the selection is already marked, so the command line may take over.
	-- Escape cancels, an empty answer runs the operation unchanged
	local instructions
	if opts.instruct then
		local text, cancelled = prompt.input("explain: ")
		if cancelled then
			-- nothing ran, so the mark is of no use. Left behind it would hide
			-- the task of any selection within it from the cursor
			selection.release(sel)
			return
		end
		-- nothing typed runs the operation as it would run without the modifier
		instructions = text
	end

	task.schedule(
		prompt.coalesce({
			sel.text,
			instructions and prompt.clause("instructions", instructions) or "",
			templates.explain,
			context.location(sel),
		}),
		"read",
		{
			on_text = function(t)
				if selection.is_deleted(sel) then
					return
				end
				t.state.body = vim.split(t.response, "\r?\n")
			end,
			done = function(t, _, err)
				-- remove explanation if task fails
				if err then
					vim.notify(
						err.message,
						err.refused and vim.log.levels.INFO
							or vim.log.levels.ERROR
					)
					t.close()
				end
			end,
		},
		{
			selection = sel,
			decoration = true,
			-- remove the explanation when the underlying text goes
			watch = true,
			type = TYPE,
			prompt = sel.text,
			instructions = instructions,
		}
	)
end
