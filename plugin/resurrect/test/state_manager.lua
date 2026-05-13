local state_manager = require("resurrect.state_manager")

local pub = {}

local function assert_equal(actual, expected, message)
	if actual ~= expected then
		error(string.format("%s: expected %q, got %q", message, tostring(expected), tostring(actual)))
	end
end

local function assert_truthy(value, message)
	if not value then
		error(message)
	end
end

function pub.run(state_dir)
	state_manager.change_state_save_dir(state_dir)

	local names = {
		"plain-workspace",
		"/home/nixos/project",
		"C:\\Users\\nixos\\project",
		"bad:windows<chars>|?*",
	}

	for _, name in ipairs(names) do
		state_manager.save_state({ workspace = name, window_states = {} })
		local loaded = state_manager.load_state(name, "workspace")
		assert_equal(loaded.workspace, name, "workspace state round-trip failed")
	end

	local missing = state_manager.load_state("missing/workspace", "workspace")
	assert_equal(next(missing), nil, "missing state should load as an empty table")

	local ok, err = state_manager.write_current_state("/home/nixos/project", "workspace")
	assert_truthy(ok, "write_current_state failed: " .. tostring(err))

	return true
end

return pub
