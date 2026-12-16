-- ThemeManager.lua
-- Layout: Skidware/<Creator>/<Tag>/themes/*.json
-- Call:   loadstring(...)({ Creator = "MyHub", Tag = "MockupGame" })

local httpService = game:GetService('HttpService')
local args = ({ ... })[1] or {}

local ThemeManager = {}
do
	local function sanitize(s)
		return (tostring(s):gsub('[\\/:*?"<>|]', '_'))
	end

	ThemeManager.Creator = sanitize(args.Creator or 'Unknown')
	ThemeManager.Tag     = sanitize(args.Tag     or 'Unknown')
	ThemeManager.Folder  = string.format('Skidlib/%s/%s', ThemeManager.Creator, ThemeManager.Tag)

	ThemeManager.Library = nil
	ThemeManager.DefaultTheme = nil

	ThemeManager.BuiltInThemes = {
		['Default']     = { 1, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1c1c1c","AccentColor":"0055ff","BackgroundColor":"141414","OutlineColor":"323232"}') },
		['BBot']        = { 2, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1e1e1e","AccentColor":"7e48a3","BackgroundColor":"232323","OutlineColor":"141414"}') },
		['Fatality']    = { 3, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1e1842","AccentColor":"c50754","BackgroundColor":"191335","OutlineColor":"3c355d"}') },
		['Jester']      = { 4, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"242424","AccentColor":"db4467","BackgroundColor":"1c1c1c","OutlineColor":"373737"}') },
		['Mint']        = { 5, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"242424","AccentColor":"3db488","BackgroundColor":"1c1c1c","OutlineColor":"373737"}') },
		['Tokyo Night'] = { 6, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"191925","AccentColor":"6759b3","BackgroundColor":"16161f","OutlineColor":"323232"}') },
		['Ubuntu']      = { 7, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"3e3e3e","AccentColor":"e2581e","BackgroundColor":"323232","OutlineColor":"191919"}') },
		['Quartz']      = { 8, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"232330","AccentColor":"426e87","BackgroundColor":"1d1b26","OutlineColor":"27232f"}') },
	}

	function ThemeManager:BuildFolderTree()
		local function ensure(path)
			if not isfolder(path) then
				makefolder(path)
			end
		end

		local current = ''
		for part in self.Folder:gmatch('[^/\\]+') do
			current = (current == '' and part) or (current .. '/' .. part)
			ensure(current)
		end

		ensure(self.Folder .. '/themes')
		ensure(self.Folder .. '/settings')
	end

	function ThemeManager:SetFolder(folder)
		self.Folder = folder
		self:BuildFolderTree()
	end

	function ThemeManager:SetLibrary(lib)
		self.Library = lib
	end

	function ThemeManager:ApplyTheme(theme)
		local customThemeData = self:GetCustomTheme(theme)
		local data = customThemeData or self.BuiltInThemes[theme]

		if not data then return end

		local scheme = data[2]
		for idx, col in next, customThemeData or scheme do
			self.Library[idx] = Color3.fromHex(col)

			if Options[idx] then
				Options[idx]:SetValueRGB(Color3.fromHex(col))
			end
		end

		self:ThemeUpdate()
	end

	function ThemeManager:ThemeUpdate()
		local options = { "FontColor", "MainColor", "AccentColor", "BackgroundColor", "OutlineColor" }
		for i, field in next, options do
			if Options and Options[field] then
				self.Library[field] = Options[field].Value
			end
		end

		self.Library.AccentColorDark = self.Library:GetDarkerColor(self.Library.AccentColor)
		self.Library:UpdateColorsUsingRegistry()
	end

	function ThemeManager:LoadDefault()
		local theme = 'Default'
		local content = isfile(self.Folder .. '/themes/default.txt') and readfile(self.Folder .. '/themes/default.txt')

		local isDefault = true
		if content then
			if self.BuiltInThemes[content] then
				theme = content
			elseif self:GetCustomTheme(content) then
				theme = content
				isDefault = false
			end
		elseif self.DefaultTheme and self.BuiltInThemes[self.DefaultTheme] then
			theme = self.DefaultTheme
		end

		if isDefault then
			if Options.ThemeManager_ThemeList then
				Options.ThemeManager_ThemeList:SetValue(theme)
			end
		else
			self:ApplyTheme(theme)
		end
	end

	function ThemeManager:SaveDefault(theme)
		writefile(self.Folder .. '/themes/default.txt', theme)
	end

	function ThemeManager:CreateThemeManager(groupbox)
		groupbox:AddLabel('Background color'):AddColorPicker('BackgroundColor', { Default = self.Library.BackgroundColor })
		groupbox:AddLabel('Main color')      :AddColorPicker('MainColor',     { Default = self.Library.MainColor })
		groupbox:AddLabel('Accent color')    :AddColorPicker('AccentColor',   { Default = self.Library.AccentColor })
		groupbox:AddLabel('Outline color')   :AddColorPicker('OutlineColor',  { Default = self.Library.OutlineColor })
		groupbox:AddLabel('Font color')      :AddColorPicker('FontColor',     { Default = self.Library.FontColor })

		local ThemesArray = {}
		for Name, _ in next, self.BuiltInThemes do
			table.insert(ThemesArray, Name)
		end
		table.sort(ThemesArray, function(a, b)
			return self.BuiltInThemes[a][1] < self.BuiltInThemes[b][1]
		end)

		groupbox:AddDivider()
		groupbox:AddDropdown('ThemeManager_ThemeList', { Text = 'Theme list', Values = ThemesArray, Default = 1 })

		groupbox:AddButton('Set as default', function()
			local chosen = Options.ThemeManager_ThemeList.Value
			self:SaveDefault(chosen)
			self.Library:Notify(string.format('Set default theme to %q', chosen))
		end)

		Options.ThemeManager_ThemeList:OnChanged(function()
			self:ApplyTheme(Options.ThemeManager_ThemeList.Value)
		end)

		groupbox:AddDivider()
		groupbox:AddInput('ThemeManager_CustomThemeName', { Text = 'Custom theme name' })
		groupbox:AddDropdown('ThemeManager_CustomThemeList', { Text = 'Custom themes', Values = self:ReloadCustomThemes(), AllowNull = true, Default = 1 })
		groupbox:AddDivider()

		groupbox:AddButton('Save theme', function()
			self:SaveCustomTheme(Options.ThemeManager_CustomThemeName.Value)

			Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			Options.ThemeManager_CustomThemeList:SetValue(nil)
		end):AddButton('Load theme', function()
			local chosen = Options.ThemeManager_CustomThemeList.Value
			if chosen then
				self:ApplyTheme(chosen)
			end
		end)

		groupbox:AddButton('Refresh list', function()
			Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			Options.ThemeManager_CustomThemeList:SetValue(nil)
		end)

		groupbox:AddButton('Set as default', function()
			local chosen = Options.ThemeManager_CustomThemeList.Value
			if chosen ~= nil and chosen ~= '' then
				self:SaveDefault(chosen)
				self.Library:Notify(string.format('Set default theme to %q', chosen))
			end
		end)

		ThemeManager:LoadDefault()

		local function UpdateTheme()
			self:ThemeUpdate()
		end

		Options.BackgroundColor:OnChanged(UpdateTheme)
		Options.MainColor:OnChanged(UpdateTheme)
		Options.AccentColor:OnChanged(UpdateTheme)
		Options.OutlineColor:OnChanged(UpdateTheme)
		Options.FontColor:OnChanged(UpdateTheme)
	end

	function ThemeManager:GetCustomTheme(file)
		if not file or file == '' then return nil end
		local path = self.Folder .. '/themes/' .. sanitize(file)
		if not isfile(path) then
			return nil
		end

		local data = readfile(path)
		local success, decoded = pcall(httpService.JSONDecode, httpService, data)

		if not success then
			return nil
		end

		return decoded
	end

	function ThemeManager:SaveCustomTheme(file)
		if not file or file:gsub(' ', '') == '' then
			return self.Library:Notify('Invalid file name for theme (empty)', 3)
		end

		local theme = {}
		local fields = { "FontColor", "MainColor", "AccentColor", "BackgroundColor", "OutlineColor" }

		for _, field in next, fields do
			local cp = Options[field]
			if cp then
				theme[field] = cp.Value:ToHex()
			end
		end

		writefile(self.Folder .. '/themes/' .. sanitize(file) .. '.json', httpService:JSONEncode(theme))
		self.Library:Notify(string.format('Saved theme %q', file))
	end

	function ThemeManager:ReloadCustomThemes()
		local list = listfiles(self.Folder .. '/themes')

		local out = {}
		for i = 1, #list do
			local file = list[i]
			if file:sub(-5) == '.json' then
				local name = file:match('([^/\\]+)%.json$')
				if name then
					table.insert(out, name)
				end
			end
		end

		table.sort(out)
		return out
	end

	-- Pass the SubTab returned by Tab:AddSubTab(...) to ApplyToTab.
	function ThemeManager:CreateGroupBox(subtab)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		return subtab:AddGroupbox({ Name = 'Themes', Side = 1 })
	end

	function ThemeManager:ApplyToTab(subtab)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		local groupbox = self:CreateGroupBox(subtab)
		self:CreateThemeManager(groupbox)
	end

	ThemeManager.ApplyToSubTab = ThemeManager.ApplyToTab

	function ThemeManager:ApplyToGroupbox(groupbox)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		self:CreateThemeManager(groupbox)
	end

	ThemeManager:BuildFolderTree()
end

return ThemeManager