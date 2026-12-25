local context = require("insitu.prompt.context")
local prompt = require("insitu.prompt")
local selection = require("insitu.selection")
local task = require("insitu.task")
local templates = require("insitu.prompt.templates")

local TYPE = "replace"

---What the replacement did to the selection, measured from the text itself.
---The answer went into the buffer, so there is none left to show: a task that
---outlives its turn shows this instead
---TODO: a summary in the agent's own words would say why the text changed and
---not just how much. It cannot travel in the response, which is written into
---the buffer verbatim, so the agent would have to hand it over out of band.
---Consider a client tool for it when building our own harness
---@param before string the selection as it was
---@param after string what replaced it
---@return string? summary nil when nothing changed
local function summarize(before, after)
	if before == after then
		return nil
	end
	-- vim.diff counts in lines, and wants them terminated
	local hunks = vim.diff(before .. "\n", after .. "\n", {
		result_type = "indices",
	}) or {}
	local removed, added = 0, 0
	for _, hunk in ipairs(hunks) do
		removed = removed + hunk[2]
		added = added + hunk[4]
	end
	local characters = vim.fn.strchars(after) - vim.fn.strchars(before)
	local lines = removed == added
			and ("rewrote %d %s"):format(
				removed,
				removed == 1 and "line" or "lines"
			)
		or ("replaced %d %s with %d"):format(
			removed,
			removed == 1 and "line" or "lines",
			added
		)
	return ("%s (%+d characters)"):format(lines, characters)
end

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
			done = function(_, stop_reason, err)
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
			end,
			-- the summary is all there is to show: the answer itself went
			-- into the buffer, where the user is already reading it
			detail = function(t)
				-- a half written replacement is not worth measuring
				if t.state.status ~= "done" then
					return {}
				end
				local summary = summarize(sel.text, t.response)
				return summary and { summary } or {}
			end,
			-- a cancelled stream leaves no partial answer
			on_close = function(t)
				-- a turn that never ended leaves the selection as it was
				if
					t.state.status == "running"
					and sel.seq
					and not selection.is_empty(sel)
				then
					selection.write(sel, sel.text)
				end
			end,
		},
		{
			selection = sel,
			-- the answer is in the buffer, so there is nothing to stay for
			persistence = "running",
			-- also closes when undo reverts the stream
			watch = true,
			type = TYPE,
			prompt = sel.text,
			instructions = instructions,
		}
	)
end
