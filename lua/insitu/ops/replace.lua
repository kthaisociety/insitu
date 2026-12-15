local context = require("insitu.prompt.context")
local prompt = require("insitu.prompt")
local selection = require("insitu.selection")
local task = require("insitu.task")
local templates = require("insitu.prompt.templates")

local TYPE = "replace"

---Write here: the answer is confined to the range. Streams the agent's answer
---into the selection, replacing it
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
		local text, cancelled = prompt.input("replace: ")
		if cancelled then
			-- nothing ran, so the mark is of no use. Left behind it would hide
			-- the task of any selection within it from the cursor
			selection.release(sel)
			return
		end
		-- nothing typed runs the operation as it would run without the modifier
		instructions = text
	end

	local finished = false

	task.schedule(
		prompt.coalesce({
			sel.text,
			instructions and prompt.clause("instructions", instructions) or "",
			templates.replace,
			context.location(sel),
		}),
		"read",
		{
			on_text = function(_, text, first)
				if selection.is_deleted(sel) then
					return
				end
				if first then
					-- Clear prompt when response lands
					selection.write(sel, "")
				end
				selection.write(sel, text, true)
			end,
			done = function(t, stop_reason, err)
				finished = true
				-- a half written answer is no better than none, and after a
				-- delete there is nothing to restore
				local stopped = err or stop_reason == "cancelled"
				if stopped and not selection.is_empty(sel) then
					selection.write(sel, sel.text)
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
			-- a cancelled stream leaves no partial answer
			on_close = function()
				if not finished and sel.seq and not selection.is_empty(sel) then
					selection.write(sel, sel.text)
				end
			end,
		},
		{
			selection = sel,
			decoration = true,
			-- also closes when undo reverts the stream
			watch = true,
			type = TYPE,
			prompt = sel.text,
			instructions = instructions,
		}
	)
end
