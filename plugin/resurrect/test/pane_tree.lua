local wezterm = require("wezterm")
local pane_tree = require("resurrect.pane_tree")

local pub = {}

local function assert_equal(actual, expected, message)
	if actual ~= expected then
		error(string.format("%s: expected %q, got %q", message, tostring(expected), tostring(actual)))
	end
end


local function with_spawnable_domain(fn)
	local original_get_domain = wezterm.mux.get_domain
	wezterm.mux.get_domain = function()
		return {
			is_spawnable = function()
				return true
			end,
		}
	end
	local ok, err = pcall(fn)
	wezterm.mux.get_domain = original_get_domain
	if not ok then
		error(err)
	end
end

local function make_pane(opts)
	return {
		get_domain_name = function()
			return opts.domain or "WSL:NixOS"
		end,
		get_current_working_dir = function()
			return { file_path = opts.cwd or "/home/nixos/project" }
		end,
		is_alt_screen_active = function()
			return opts.alt_screen_active or false
		end,
		get_dimensions = function()
			return { scrollback_rows = opts.scrollback_rows or 0 }
		end,
		get_lines_as_escapes = opts.get_lines_as_escapes,
		get_foreground_process_info = function()
			return opts.process_info
		end,
	}
end

local function make_pane_info(fake_pane)
	return {
		left = 0,
		top = 0,
		height = 24,
		width = 80,
		pixel_height = 480,
		pixel_width = 800,
		index = 0,
		is_active = true,
		is_zoomed = false,
		pane = fake_pane,
	}
end
local function with_max_nlines(max_nlines, fn)
	local original_max_nlines = pane_tree.max_nlines
	pane_tree.max_nlines = max_nlines
	local ok, err = pcall(fn)
	pane_tree.max_nlines = original_max_nlines
	if not ok then
		error(err)
	end
end


function pub.run()
	with_spawnable_domain(function()
		with_max_nlines(10, function()
			local requested_nlines
			local tree = pane_tree.create_pane_tree({
				make_pane_info(make_pane({
					scrollback_rows = 500,
					get_lines_as_escapes = function(_, nlines)
						requested_nlines = nlines
						return "SCROLLBACK_SENTINEL\n"
					end,
				})),
			})
			tree = assert(tree, "pane tree should be created")
			assert_equal(tree.domain, "WSL:NixOS", "non-local domain should be preserved")
			assert_equal(tree.text, "SCROLLBACK_SENTINEL\n", "non-local domain scrollback should be captured")
			assert_equal(requested_nlines, 10, "scrollback capture should respect max_nlines")

			local failing_tree = pane_tree.create_pane_tree({
				make_pane_info(make_pane({
					scrollback_rows = 10,
					get_lines_as_escapes = function()
						error("scrollback unavailable")
					end,
				})),
			})
			failing_tree = assert(failing_tree, "pane tree should be created when scrollback capture fails")
			assert_equal(failing_tree.text, nil, "scrollback capture failures should not crash")

			local process_tree = pane_tree.create_pane_tree({
				make_pane_info(make_pane({
					alt_screen_active = true,
					process_info = {
						argv = { "nvim" },
						children = { "child" },
						pid = 123,
						ppid = 456,
					},
				})),
			})
			process_tree = assert(process_tree, "pane tree should be created for alt-screen panes")
			local process = assert(process_tree.process, "alt-screen process info should be captured")
			assert_equal(process["children"], nil, "process children should be stripped")
			assert_equal(process["pid"], nil, "process pid should be stripped")
			assert_equal(process["ppid"], nil, "process ppid should be stripped")
		end)
	end)
	return true
end

return pub
