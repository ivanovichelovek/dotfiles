local hovered_folder = ya.sync(function()
	local folder = cx.active.current.hovered
	if folder and folder.cha.is_dir and folder.url.spec.is_regular then
		return tostring(folder.url.path), folder.url.name, tostring(cx.active.current.cwd)
	end
end)

local sort_current = ya.sync(function(_, cwd)
	if tostring(cx.active.current.cwd) == cwd then
		ya.emit("sort", { "natural", reverse = false })
	end
end)

local function notify(level, content)
	ya.notify { title = "Folder priority", content = content, level = level, timeout = 4 }
end

local function move(path, destination)
	local output, err = Command("mv")
		:arg({ "--update=none-fail", "--no-target-directory", "--", path, destination })
		:output()
	if not output or not output.status.success then
		local detail = output and output.stderr:gsub("%s+$", "") or tostring(err)
		notify("error", detail)
		return false
	end
	return true
end

return {
	entry = function(_, job)
		local path, name, cwd = hovered_folder()
		if not path then
			return notify("warn", "Place the cursor on a local folder.")
		end

		local hidden = name:match("^%.") or ""
		local basename = name:sub(#hidden + 1)
		local existing, title = basename:match("^(%d+)%. (.+)$")
		if job.args[1] == "reading" then
			local books = os.getenv("HOME") .. "/Books"
			if path ~= books .. "/New/" .. name then
				return notify("warn", "Place the cursor on a folder in ~/Books/New.")
			end
			local destination = books .. "/Reading/" .. hidden .. (title or basename)
			if move(path, destination) then
				notify("info", "Moved to ~/Books/Reading.")
			end
			return
		end

		local value, event = ya.input {
			title = existing and "Priority (was " .. existing .. "):" or "Priority (0–99999):",
			pos = { "top-center", y = 3, w = 36 },
		}
		if event ~= 1 then
			return
		end

		local digits = value:match("^%s*(%d+)%s*$")
		local priority = digits and tonumber(digits)
		if not priority or priority > 99999 then
			return notify("warn", "Enter an integer from 0 to 99999.")
		end

		local new_name = hidden .. tostring(priority) .. ". " .. (title or basename)
		if new_name ~= name then
			local destination = tostring(Url(path).parent:join(new_name).path)
			if not move(path, destination) then
				return
			end
		end

		sort_current(cwd)
	end,
}
