---@class insitu.OpOpts
---@field selection? insitu.Selection captured before the op ran
---@field instruct? boolean ask for extra instructions first
---@field cut? boolean remove the prompt once the agent is done

---Operations an agent can execute
return {
	close = require("insitu.ops.close"),
	cancel = require("insitu.ops.cancel"),
	explain = require("insitu.ops.explain"),
	history = require("insitu.ops.history"),
	implement = require("insitu.ops.implement"),
	pick = require("insitu.ops.pick"),
	replace = require("insitu.ops.replace"),
}
