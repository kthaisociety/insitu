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
			done = function(_, _, err)
				-- the agent writes to disk, not to buffers
				vim.cmd.checktime()
				if err then
					vim.notify(
						err.message,
						err.refused and vim.log.levels.INFO
							or vim.log.levels.ERROR
					)
				end
			end,
			-- the prompt is consumed when the task is done with it, which is
			-- when it closes: a task that stays keeps its prompt until then
			on_close = function(t)
				-- a stopped turn never carried the prompt out, and text the
				-- user deleted themselves is not theirs to cut again
				if
					cut
					and t.state.status == "done"
					and not selection.is_deleted(sel)
				then
					selection.cut(sel)
				end
			end,
		},
		{
			selection = sel,
			-- the agent edits files, the answer is a report on what it did
			persistence = "none",
			-- a prompt the user deletes takes its task with it
			watch = true,
			type = TYPE,
			prompt = sel.text,
			instructions = instructions,
		}
	)
end
