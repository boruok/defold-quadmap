local profiler_enabled = false
local M = {}
M.ESCAPE  = hash("escape")
M.RELOAD  = hash("reload")
M.PROFILE = hash("profiler")

function M.on_input(action_id, action)
	if action.pressed then
		if action_id == M.PROFILE then
			profiler_enabled = not profiler_enabled
			profiler.enable_ui(profiler_enabled)
		elseif action_id == M.ESCAPE then
			sys.exit(0)
		elseif action_id == M.RELOAD then
			sys.reboot()
		end
	end
end

return M
