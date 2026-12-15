local context = require("insitu.prompt.context")
local prompt = require("insitu.prompt")
local selection = require("insitu.selection")
local task = require("insitu.task")
local templates = require("insitu.prompt.templates")

local TYPE = "implement"

---Write anywhere: the agent edits files directly. Carries out the selection as
---an instruction, optionally cutting the prompt once it is done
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
		local text, cancelled = prompt.input("implement: ")
		if cancelled then
			-- nothing ran, so the mark is of no use. Left behind it would hide
			-- the task of any selection within it from the cursor
			selection.release(sel)
			return
		end
		-- nothing typed runs the operation as it would run without the modifier
		instructions = text
	end

	local cut = opts.cut

	task.schedule(
		prompt.coalesce({
			sel.text,
			instructions and prompt.clause("instructions", instructions) or "",
			templates.implement,
			context.location(sel),
		}),
		"write",
		{
			on_start = function()
				-- the agent edits the file on disk
				if vim.api.nvim_buf_is_valid(sel.buffer) then
					vim.api.nvim_buf_call(sel.buffer, function()
						vim.cmd("silent! update")
					end)
				end
			end,
			done = function(t, stop_reason, err)
				-- the agent writes to disk, not to buffers
				vim.cmd.checktime()
				-- a stopped turn never carried the prompt out
				local stopped = err or stop_reason == "cancelled"
				if cut and not stopped and not selection.is_empty(sel) then
					selection.cut(sel)
				end
				if err then
					vim.notify(
						err.message,
						err.refused and vim.log.levels.INFO
							or vim.log.levels.ERROR
					)
				end
				t.close()
			end,
		},
		{
			selection = sel,
			type = TYPE,
			prompt = sel.text,
			instructions = instructions,
		}
	)
end
