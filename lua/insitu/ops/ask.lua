local context = require("insitu.prompt.context")
local prompt = require("insitu.prompt")
local selection = require("insitu.selection")
local task = require("insitu.task")

local TYPE = "ask"

---Asks for a prompt on the command line, with the selection, or the current
---line, as context
return function()
	-- also leaves visual mode, so the prompt does not inherit the range
	local sel = selection.create()
	if not sel then
		return
	end
	local location = context.location(sel, true)
	-- the context is all the prompt takes from it
	selection.release(sel)
	local text = vim.fn.input(": ")
	-- input leaves the typed text on the command line
	vim.cmd("echo '' | redraw")
	if vim.trim(text) == "" then
		return
	end

	task.schedule(prompt.coalesce({ location, text }), "write", {
		done = function(t, _, err)
			if err then
				vim.notify(
					err.message,
					err.refused and vim.log.levels.INFO or vim.log.levels.ERROR
				)
			end
			t.close()
		end,
	}, { type = TYPE, prompt = text })
end
