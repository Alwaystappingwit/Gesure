--[[
    UI Library - Source
    Desktop UI library with a built-in "Settings" category (Configs + Playerlist).
    Based on the Milenium-style UI layout. Credit to the original UI authors (i77lhm).

    Usage: see example.lua
]]

-- Unload a previous copy instead of silently failing
if getgenv().library and getgenv().library.unload_menu then
    pcall(function() getgenv().library:unload_menu() end)
end

-- Services
local uis          = game:GetService("UserInputService")
local players      = game:GetService("Players")
local ws           = game:GetService("Workspace")
local http_service = game:GetService("HttpService")
local gui_service  = game:GetService("GuiService")
local tween_service= game:GetService("TweenService")
local run_service  = game:GetService("RunService")
local teleport_service = game:GetService("TeleportService")

local vec2, vec3, dim2, dim, rect = Vector2.new, Vector3.new, UDim2.new, UDim.new, Rect.new
local dim_offset = UDim2.fromOffset
local color, rgb, hex, hsv = Color3.new, Color3.fromRGB, Color3.fromHex, Color3.fromHSV
local rgbseq, rgbkey = ColorSequence.new, ColorSequenceKeypoint.new
local numseq, numkey = NumberSequence.new, NumberSequenceKeypoint.new

local camera = ws.CurrentCamera
local lp = players.LocalPlayer
local mouse = lp:GetMouse()
local gui_offset = gui_service:GetGuiInset().Y

local floor, clamp = math.floor, math.clamp
local insert, find, remove, concat = table.insert, table.find, table.remove, table.concat

local function get_gui_parent()
    return (gethui and gethui()) or game:GetService("CoreGui")
end

local function viewport()
    camera = ws.CurrentCamera or camera
    return camera.ViewportSize
end

-- Library table
local library = {
    directory = (getgenv().UILibraryDirectory or "ui_example"),
    priority = {},
    whitelist = {},
    flags = {},
    config_flags = {},
    connections = {},
    notifications = { notifs = {} },
    current_open = nil,
}
library.__index = library
getgenv().library = library

-- One folder only: configs (.cfg) and cached font files all live in library.directory
if not isfolder(library.directory) then
    makefolder(library.directory)
end

local flags = library.flags
local config_flags = library.config_flags
local notifications = library.notifications

local themes = {
    preset = { accent = rgb(128, 0, 255) },
    utility = {
        accent = {
            BackgroundColor3 = {}, TextColor3 = {}, ImageColor3 = {}, ScrollBarImageColor3 = {},
        },
    },
}

local keys = {
    [Enum.KeyCode.LeftShift] = "LS", [Enum.KeyCode.RightShift] = "RS",
    [Enum.KeyCode.LeftControl] = "LC", [Enum.KeyCode.RightControl] = "RC",
    [Enum.KeyCode.Insert] = "INS", [Enum.KeyCode.Backspace] = "BS",
    [Enum.KeyCode.Return] = "Ent", [Enum.KeyCode.LeftAlt] = "LA",
    [Enum.KeyCode.RightAlt] = "RA", [Enum.KeyCode.CapsLock] = "CAPS",
    [Enum.KeyCode.One] = "1", [Enum.KeyCode.Two] = "2", [Enum.KeyCode.Three] = "3",
    [Enum.KeyCode.Four] = "4", [Enum.KeyCode.Five] = "5", [Enum.KeyCode.Six] = "6",
    [Enum.KeyCode.Seven] = "7", [Enum.KeyCode.Eight] = "8", [Enum.KeyCode.Nine] = "9",
    [Enum.KeyCode.Zero] = "0", [Enum.KeyCode.Minus] = "-", [Enum.KeyCode.Equals] = "=",
    [Enum.KeyCode.Tilde] = "~", [Enum.KeyCode.LeftBracket] = "[", [Enum.KeyCode.RightBracket] = "]",
    [Enum.KeyCode.Quote] = "'", [Enum.KeyCode.BackSlash] = "\\", [Enum.KeyCode.Comma] = ",",
    [Enum.KeyCode.Period] = ".", [Enum.KeyCode.Slash] = "/", [Enum.KeyCode.Backquote] = "`",
    [Enum.UserInputType.MouseButton1] = "MB1", [Enum.UserInputType.MouseButton2] = "MB2",
    [Enum.UserInputType.MouseButton3] = "MB3", [Enum.KeyCode.Escape] = "ESC",
    [Enum.KeyCode.Space] = "SPC", [Enum.KeyCode.End] = "END",
}

-- Fonts
local fonts = {}
do
    local function register_font(name, weight, style, asset)
        local path = library.directory .. "/" .. asset.Id
        if not isfile(path) then writefile(path, asset.Font) end
        local data = {
            name = name,
            faces = { { name = "Normal", weight = weight, style = style, assetId = getcustomasset(path) } },
        }
        local font_path = library.directory .. "/" .. name .. ".font"
        writefile(font_path, http_service:JSONEncode(data))
        return getcustomasset(font_path)
    end

    local medium = register_font("Medium", 200, "Normal", {
        Id = "Medium.ttf",
        Font = game:HttpGet("https://github.com/i77lhm/storage/raw/refs/heads/main/fonts/Inter_28pt-Medium.ttf"),
    })
    local semibold = register_font("SemiBold", 200, "Normal", {
        Id = "SemiBold.ttf",
        Font = game:HttpGet("https://github.com/i77lhm/storage/raw/refs/heads/main/fonts/Inter_28pt-SemiBold.ttf"),
    })
    fonts.small = Font.new(medium, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    fonts.font = Font.new(semibold, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
end

-- Misc helpers
function library:tween(obj, properties, easing_style, time)
    local tween = tween_service:Create(obj, TweenInfo.new(time or 0.25, easing_style or Enum.EasingStyle.Quint, Enum.EasingDirection.InOut, 0, false, 0), properties)
    tween:Play()
    return tween
end

function library:connection(signal, callback)
    local connection = signal:Connect(callback)
    insert(library.connections, connection)
    return connection
end

function library:create(instance, options)
    local ins = Instance.new(instance)
    for prop, value in options do ins[prop] = value end
    return ins
end

local function count(tbl)
    local n = 0
    for _ in tbl do n += 1 end
    return n
end

function library:next_flag()
    return string.format("flagnumber%s", count(library.flags) + 1)
end

function library:round(number, float)
    local multiplier = 1 / (float or 1)
    return floor(number * multiplier + 0.5) / multiplier
end

function library:apply_theme(instance, theme, property)
    insert(themes.utility[theme][property], instance)
end

function library:update_theme(theme, new_color)
    for prop, objects in themes.utility[theme] do
        for _, object in objects do
            if object[prop] == themes.preset[theme] then object[prop] = new_color end
        end
    end
    themes.preset[theme] = new_color
end

function library:close_element(new_path)
    local open_element = library.current_open
    if open_element and new_path ~= open_element then
        open_element.set_visible(false)
        open_element.open = false
    end
    if new_path ~= open_element then library.current_open = new_path or nil end
end

function library:convert(str)
    local values = {}
    for value in string.gmatch(str, "[^,]+") do insert(values, tonumber(value)) end
    if #values == 4 then return unpack(values) end
end

function library:convert_enum(enum)
    local parts = {}
    for part in string.gmatch(enum, "[%w_]+") do insert(parts, part) end
    local t = Enum
    for i = 2, #parts do t = t[parts[i]] end
    return t
end

-- Converts a frame to a plain top-left offset position, keeping it exactly where it is on screen
local function normalize_frame(frame)
    if frame.AnchorPoint ~= vec2(0, 0) or frame.Position.X.Scale ~= 0 or frame.Position.Y.Scale ~= 0 then
        local abs = frame.AbsolutePosition
        frame.AnchorPoint = vec2(0, 0)
        frame.Position = dim_offset(abs.X, abs.Y)
    end
end

-- handles: list of GuiObjects that start a drag (defaults to the frame itself)
function library:draggify(frame, on_click, handles)
    handles = handles or { frame }
    local dragging, start, start_abs, moved = false, nil, nil, false

    local function is_press(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
    end
    local function is_move(input)
        return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
    end

    -- Position limits: strict (whole frame on screen) or free (only a small grab area stays visible)
    local function bounds()
        local vp, size = viewport(), frame.AbsoluteSize
        if library.keep_on_screen then
            return 0, math.max(vp.X - size.X, 0), 0, math.max(vp.Y - size.Y, 0)
        end
        local m = library.min_visible or 0
        return -(size.X - m), vp.X - m, -(size.Y - m), vp.Y - m
    end

    local function clamp_to_screen()
        if not library.keep_on_screen then return end
        normalize_frame(frame)
        local min_x, max_x, min_y, max_y = bounds()
        local abs = frame.AbsolutePosition
        local x, y = clamp(abs.X, min_x, max_x), clamp(abs.Y, min_y, max_y)
        if x ~= abs.X or y ~= abs.Y then frame.Position = dim_offset(x, y) end
    end

    for _, handle in handles do
        handle.InputBegan:Connect(function(input)
            if is_press(input) and not library._resizing then
                normalize_frame(frame)
                dragging, moved = true, false
                start, start_abs = input.Position, frame.AbsolutePosition
            end
        end)
    end

    -- Global release so the drag always ends, even when the cursor leaves the handle
    library:connection(uis.InputEnded, function(input)
        if dragging and is_press(input) then
            dragging = false
            if not moved and on_click then on_click() end
        end
    end)

    library:connection(uis.WindowFocusReleased, function() dragging = false end)

    library:connection(uis.InputChanged, function(input)
        if dragging and not library._resizing and is_move(input) then
            local dx, dy = input.Position.X - start.X, input.Position.Y - start.Y
            if not moved and (dx * dx + dy * dy) > 16 then moved = true end
            if not moved then return end

            local min_x, max_x, min_y, max_y = bounds()
            local x = clamp(start_abs.X + dx, min_x, max_x)
            local y = clamp(start_abs.Y + dy, min_y, max_y)
            frame.Position = dim_offset(x, y)
            library:close_element()
        end
    end)

    library:connection(camera:GetPropertyChangedSignal("ViewportSize"), clamp_to_screen)

    return clamp_to_screen
end

function library:resizify(frame)
    local handle = Instance.new("TextButton")
    handle.Position = dim2(1, -10, 1, -10)
    handle.Size = dim2(0, 10, 0, 10)
    handle.BorderSizePixel = 0
    handle.BackgroundTransparency = 1
    handle.Text = ""
    handle.Parent = frame

    local resizing, start_size, start = false, nil, nil
    local og_size = frame.Size

    local function is_press(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
    end
    handle.InputBegan:Connect(function(input)
        if is_press(input) then
            normalize_frame(frame)
            resizing, start, start_size = true, input.Position, frame.Size
            library._resizing = true
        end
    end)
    library:connection(uis.InputEnded, function(input)
        if resizing and is_press(input) then resizing = false; library._resizing = false end
    end)
    library:connection(uis.WindowFocusReleased, function() resizing = false; library._resizing = false end)
    library:connection(uis.InputChanged, function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local scale_obj = frame:FindFirstChildOfClass("UIScale")
            local ui_scale = scale_obj and scale_obj.Scale or 1
            local vp = viewport()
            local abs = frame.AbsolutePosition
            local max_x = library.keep_on_screen and math.max((vp.X - abs.X) / ui_scale, og_size.X.Offset) or vp.X / ui_scale
            local max_y = library.keep_on_screen and math.max((vp.Y - abs.Y) / ui_scale, og_size.Y.Offset) or vp.Y / ui_scale
            local size = dim2(start_size.X.Scale,
                clamp(start_size.X.Offset + (input.Position.X - start.X) / ui_scale, og_size.X.Offset, max_x),
                start_size.Y.Scale,
                clamp(start_size.Y.Offset + (input.Position.Y - start.Y) / ui_scale, og_size.Y.Offset, max_y))
            library:tween(frame, { Size = size }, Enum.EasingStyle.Linear, 0.05)
        end
    end)
end

-- Config helpers
local config_holder

local function config_path(name)
    return library.directory .. "/" .. name .. ".cfg"
end

local function clean_name(name)
    return (tostring(name or ""):gsub("[^%w_%- ]", ""))
end

function library:update_config_list()
    if not config_holder then return end
    local list = {}
    for _, file in listfiles(library.directory) do
        local name = file:match("([^/\\]+)%.cfg$")
        if name then list[#list + 1] = name end
    end
    table.sort(list)
    config_holder.refresh_options(list)
end

function library:get_config()
    local cfg = {}
    for k, v in next, flags do
        if type(v) == "table" and v.key then
            cfg[k] = { active = v.active, mode = v.mode, key = tostring(v.key) }
        elseif type(v) == "table" and v["Transparency"] and v["Color"] then
            cfg[k] = { Transparency = v["Transparency"], Color = v["Color"]:ToHex() }
        else
            cfg[k] = v
        end
    end
    return http_service:JSONEncode(cfg)
end

function library:load_config(config_json)
    local config = http_service:JSONDecode(config_json)
    for k, v in config do
        local set = library.config_flags[k]
        if k ~= "config_name_list" and set then
            if type(v) == "table" and v["Transparency"] and v["Color"] then
                set(hex(v["Color"]), v["Transparency"])
            else
                set(v)
            end
        end
    end
end

function library:unload_menu()
    if library.items then library.items:Destroy() end
    if library.other then library.other:Destroy() end
    for _, c in library.connections do c:Disconnect() end
    
end

-- Window
function library:window(properties)
    if properties.accent then themes.preset.accent = properties.accent end
    local is_mobile = properties.mobile
    if is_mobile == nil then is_mobile = uis.TouchEnabled end
    library.is_mobile = is_mobile
    library.mobile_scale = properties.mobile_scale or 0.5
    library.keep_on_screen = properties.keep_on_screen == true      -- default: free movement, can go off-screen
    library.min_visible = properties.min_visible or 20              -- px that always stay on screen when free (0 = fully free)
    local cfg = {
        suffix = properties.suffix or "tech",
        name = properties.name or "nebula",
        game_name = properties.gameInfo or "UI Example",
        size = properties.size or dim2(0, 700, 0, 565),
        selected_tab = nil,
        items = {},
    }

    library.items = library:create("ScreenGui", { Parent = get_gui_parent(), Name = "\0", Enabled = true, ZIndexBehavior = Enum.ZIndexBehavior.Global, IgnoreGuiInset = true })
    library.other = library:create("ScreenGui", { Parent = get_gui_parent(), Name = "\0", Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true })

    local items = cfg.items

    -- Centered on the screen (the crosshair) through anchor + scale; converted to offsets on first drag
    items.main = library:create("Frame", {
        Parent = library.items, Size = cfg.size, Name = "\0",
        AnchorPoint = vec2(0.5, 0.5), Position = dim2(0.5, 0, 0.5, 0),
        Active = true, BorderSizePixel = 0, BackgroundColor3 = rgb(14, 14, 16),
    })

    if is_mobile then
        library:create("UIScale", { Parent = items.main, Scale = library.mobile_scale })
    end

    library:create("UICorner", { Parent = items.main, CornerRadius = dim(0, 10) })
    library:create("UIStroke", { Color = rgb(23, 23, 29), Parent = items.main, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

    -- Drag handle behind the header (created first so every other element draws above it)
    items.drag_handle = library:create("TextButton", { Parent = items.main, Name = "\0", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = dim2(1, 0, 0, 70), BorderSizePixel = 0 })

    items.side_frame = library:create("Frame", { Parent = items.main, BackgroundTransparency = 1, Name = "\0", Size = dim2(0, 196, 1, -25), BorderSizePixel = 0 })
    library:create("Frame", { AnchorPoint = vec2(1, 0), Parent = items.side_frame, Position = dim2(1, 0, 0, 0), Size = dim2(0, 1, 1, 0), BorderSizePixel = 0, BackgroundColor3 = rgb(21, 21, 23) })

    items.button_holder = library:create("Frame", { Parent = items.side_frame, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 0, 0, 60), Size = dim2(1, 0, 1, -60), BorderSizePixel = 0 })
    cfg.button_holder = items.button_holder
    library:create("UIListLayout", { Parent = items.button_holder, Padding = dim(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
    library:create("UIPadding", { PaddingTop = dim(0, 16), PaddingBottom = dim(0, 36), Parent = items.button_holder, PaddingRight = dim(0, 11), PaddingLeft = dim(0, 10) })

    items.title = library:create("TextLabel", {
        FontFace = fonts.font, Parent = items.side_frame, Name = "\0",
        Text = string.format('<u>%s</u><font color = "rgb(255, 255, 255)">%s</font>', cfg.name, cfg.suffix),
        BackgroundTransparency = 1, Size = dim2(1, 0, 0, 70), TextColor3 = themes.preset.accent,
        BorderSizePixel = 0, RichText = true, TextSize = 30,
    })
    library:apply_theme(items.title, "accent", "TextColor3")

    items.multi_holder = library:create("Frame", { Parent = items.main, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 196, 0, 0), Size = dim2(1, -196, 0, 56), BorderSizePixel = 0 })
    cfg.multi_holder = items.multi_holder
    library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = items.multi_holder, Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 1), BorderSizePixel = 0, BackgroundColor3 = rgb(21, 21, 23) })

    items.shadow = library:create("ImageLabel", {
        ImageColor3 = rgb(0, 0, 0), ScaleType = Enum.ScaleType.Slice, Parent = items.main, Name = "\0",
        Size = dim2(1, 75, 1, 75), AnchorPoint = vec2(0.5, 0.5), Image = "rbxassetid://112971167999062",
        BackgroundTransparency = 1, Position = dim2(0.5, 0, 0.5, 0), SliceScale = 0.75, ZIndex = -100,
        BorderSizePixel = 0, SliceCenter = rect(vec2(112, 112), vec2(147, 147)),
    })
    library:create("UICorner", { Parent = items.shadow, CornerRadius = dim(0, 5) })

    items.global_fade = library:create("Frame", { Parent = items.main, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 196, 0, 56), Size = dim2(1, -196, 1, -81), BorderSizePixel = 0, BackgroundColor3 = rgb(14, 14, 16), ZIndex = 2 })

    items.info = library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = items.main, Name = "\0", Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 25), BorderSizePixel = 0, BackgroundColor3 = rgb(23, 23, 25) })
    library:create("UICorner", { Parent = items.info, CornerRadius = dim(0, 10) })
    library:create("Frame", { Name = "\0", Parent = items.info, Size = dim2(1, 0, 0, 6), BorderSizePixel = 0, BackgroundColor3 = rgb(23, 23, 25) })

    items.game = library:create("TextLabel", {
        FontFace = fonts.font, Parent = items.info, TextColor3 = rgb(72, 72, 73), Text = cfg.game_name, Name = "\0",
        Size = dim2(1, 0, 0, 0), AnchorPoint = vec2(0, 0.5), Position = dim2(0, 10, 0.5, -1), BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14,
    })

    items.other_info = library:create("TextLabel", {
        Parent = items.info, RichText = true, Name = "\0", TextColor3 = themes.preset.accent,
        Text = '<font color="rgb(72, 72, 73)">open source, </font>' .. cfg.name:lower() .. cfg.suffix:lower(),
        Size = dim2(1, 0, 0, 0), Position = dim2(0, -10, 0.5, -1), AnchorPoint = vec2(0, 0.5), BorderSizePixel = 0,
        BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right, AutomaticSize = Enum.AutomaticSize.XY,
        FontFace = fonts.font, TextSize = 14,
    })
    library:apply_theme(items.other_info, "accent", "TextColor3")

    -- Drag from the header and the bottom info bar
    library:draggify(items.main, nil, { items.drag_handle, items.info })
    library:resizify(items.main)

    function cfg.toggle_menu(bool)
        if is_mobile then
            items.main.Visible = bool
        else
            library.items.Enabled = bool
        end
    end

    -- Mobile toggle button (bottom-left)
    if is_mobile then
        items.close_button = library:create("TextButton", {
            Parent = library.items, Name = "\0", Position = dim2(0, 20, 1, -20), AnchorPoint = vec2(0, 1),
            Size = dim2(0, 75, 0, 50), BorderSizePixel = 0, Text = "", AutoButtonColor = false,
            Visible = true, BackgroundColor3 = rgb(25, 25, 29),
        })
        library:create("TextLabel", {
            Parent = items.close_button, RichText = true, Name = "\0", TextColor3 = rgb(245, 245, 245),
            Text = "toggle ui", Size = dim2(1, 0, 1, 0), BorderSizePixel = 0, BackgroundTransparency = 1,
            TextXAlignment = Enum.TextXAlignment.Center, FontFace = fonts.font, ZIndex = 2, TextSize = 14,
        })
        library:create("UICorner", { Parent = items.close_button, CornerRadius = dim(0, 10) })
        library:create("UIStroke", { Color = rgb(23, 23, 29), Parent = items.close_button, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

        -- Draggable (and kept on screen); a tap without moving toggles the menu
        local open = true
        library:draggify(items.close_button, function()
            open = not open
            cfg.toggle_menu(open)
        end)
    end

    run_service.RenderStepped:Connect(function()
        if library.items and library.items.Enabled and not uis.MouseIconEnabled then
            uis.MouseIconEnabled = true
        end
    end)

    return setmetatable(cfg, library)
end

-- Tabs
function library:tab(properties)
    local cfg = {
        name = properties.name or "visuals",
        icon = properties.icon or "http://www.roblox.com/asset/?id=6034767608",
        tabs = properties.tabs or { "Main", "Misc.", "Settings" },
        pages = {},
        current_multi = nil,
        items = {},
    }
    local items = cfg.items

    items.tab_holder = library:create("Frame", { Parent = library.cache, Name = "\0", Visible = false, BackgroundTransparency = 1, Position = dim2(0, 196, 0, 56), Size = dim2(1, -216, 1, -101), BorderSizePixel = 0 })

    items.button = library:create("TextButton", { FontFace = fonts.font, Text = "", Parent = self.items.button_holder, AutoButtonColor = false, BackgroundTransparency = 1, Name = "\0", Size = dim2(1, 0, 0, 35), BorderSizePixel = 0, TextSize = 16, BackgroundColor3 = rgb(29, 29, 29) })
    items.icon = library:create("ImageLabel", { ImageColor3 = rgb(72, 72, 73), Parent = items.button, AnchorPoint = vec2(0, 0.5), Image = cfg.icon, BackgroundTransparency = 1, Position = dim2(0, 10, 0.5, 0), Name = "\0", Size = dim2(0, 22, 0, 22), BorderSizePixel = 0 })
    library:apply_theme(items.icon, "accent", "ImageColor3")
    items.name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(72, 72, 73), Text = cfg.name, Parent = items.button, Name = "\0", Size = dim2(0, 0, 1, 0), Position = dim2(0, 40, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, TextSize = 16 })
    library:create("UIPadding", { Parent = items.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
    library:create("UICorner", { Parent = items.button, CornerRadius = dim(0, 7) })

    items.multi_section_button_holder = library:create("Frame", { Parent = library.cache, BackgroundTransparency = 1, Name = "\0", Visible = false, Size = dim2(1, 0, 1, 0), BorderSizePixel = 0 })
    library:create("UIListLayout", { Parent = items.multi_section_button_holder, Padding = dim(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal })
    library:create("UIPadding", { PaddingTop = dim(0, 8), PaddingBottom = dim(0, 7), Parent = items.multi_section_button_holder, PaddingRight = dim(0, 7), PaddingLeft = dim(0, 7) })

    for _, section in cfg.tabs do
        local data = { items = {} }
        local mi = data.items

        mi.button = library:create("TextButton", { FontFace = fonts.font, AutoButtonColor = false, Text = "", Parent = items.multi_section_button_holder, Name = "\0", Size = dim2(0, 0, 0, 39), BackgroundTransparency = 1, ClipsDescendants = true, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, TextSize = 16, BackgroundColor3 = rgb(25, 25, 29) })
        mi.name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(62, 62, 63), Text = section, Parent = mi.button, Name = "\0", Size = dim2(0, 0, 1, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16 })
        library:create("UIPadding", { Parent = mi.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
        mi.accent = library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = mi.button, BackgroundTransparency = 1, Position = dim2(0, 10, 1, 4), Name = "\0", Size = dim2(1, -20, 0, 6), BorderSizePixel = 0, BackgroundColor3 = themes.preset.accent })
        library:apply_theme(mi.accent, "accent", "BackgroundColor3")
        library:create("UICorner", { Parent = mi.accent, CornerRadius = dim(0, 999) })
        library:create("UIPadding", { Parent = mi.button, PaddingRight = dim(0, 10), PaddingLeft = dim(0, 10) })
        library:create("UICorner", { Parent = mi.button, CornerRadius = dim(0, 7) })

        mi.tab = library:create("Frame", { Parent = library.cache, BackgroundTransparency = 1, Name = "\0", Size = dim2(1, -20, 1, -20), BorderSizePixel = 0, Visible = false })
        library:create("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalFlex = Enum.UIFlexAlignment.Fill, Parent = mi.tab, Padding = dim(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, VerticalFlex = Enum.UIFlexAlignment.Fill })
        library:create("UIPadding", { PaddingTop = dim(0, 7), PaddingBottom = dim(0, 7), Parent = mi.tab, PaddingRight = dim(0, 7), PaddingLeft = dim(0, 7) })

        data.text, data.accent, data.button, data.page = mi.name, mi.accent, mi.button, mi.tab
        data.parent = setmetatable(data, library):sub_tab({}).items.tab_parent

        function data.open_page()
            local page = cfg.current_multi
            if page and page.text ~= data.text then
                self.items.global_fade.BackgroundTransparency = 0
                library:tween(self.items.global_fade, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, 0.4)
                page.page.Size = dim2(1, -20, 1, -20)
            end
            if page then
                library:tween(page.text, { TextColor3 = rgb(62, 62, 63) })
                library:tween(page.accent, { BackgroundTransparency = 1 })
                library:tween(page.button, { BackgroundTransparency = 1 })
                page.page.Visible = false
                page.page.Parent = library.cache
            end
            library:tween(data.text, { TextColor3 = rgb(255, 255, 255) })
            library:tween(data.accent, { BackgroundTransparency = 0 })
            library:tween(data.button, { BackgroundTransparency = 0 })
            library:tween(data.page, { Size = dim2(1, 0, 1, 0) }, Enum.EasingStyle.Quad, 0.4)
            data.page.Visible = true
            data.page.Parent = items.tab_holder
            cfg.current_multi = data
            library:close_element()
        end

        mi.button.MouseButton1Down:Connect(function() data.open_page() end)
        cfg.pages[#cfg.pages + 1] = setmetatable(data, library)
    end

    cfg.pages[1].open_page()

    function cfg.open_tab()
        local selected = self.selected_tab
        if selected then
            if selected[4] ~= items.tab_holder then
                self.items.global_fade.BackgroundTransparency = 0
                library:tween(self.items.global_fade, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, 0.4)
                selected[4].Size = dim2(1, -216, 1, -101)
            end
            library:tween(selected[1], { BackgroundTransparency = 1 })
            library:tween(selected[2], { ImageColor3 = rgb(72, 72, 73) })
            library:tween(selected[3], { TextColor3 = rgb(72, 72, 73) })
            selected[4].Visible = false
            selected[4].Parent = library.cache
            selected[5].Visible = false
            selected[5].Parent = library.cache
        end

        library:tween(items.button, { BackgroundTransparency = 0 })
        library:tween(items.icon, { ImageColor3 = themes.preset.accent })
        library:tween(items.name, { TextColor3 = rgb(255, 255, 255) })
        library:tween(items.tab_holder, { Size = dim2(1, -196, 1, -81) }, Enum.EasingStyle.Quad, 0.4)

        items.tab_holder.Visible = true
        items.tab_holder.Parent = self.items.main
        items.multi_section_button_holder.Visible = true
        items.multi_section_button_holder.Parent = self.items.multi_holder

        self.selected_tab = { items.button, items.icon, items.name, items.tab_holder, items.multi_section_button_holder }
        library:close_element()
    end

    items.button.MouseButton1Down:Connect(function() cfg.open_tab() end)
    if not self.selected_tab then cfg.open_tab() end

    return unpack(cfg.pages)
end

function library:seperator(properties)
    local cfg = { items = {}, name = properties.Name or properties.name or "General" }
    cfg.items.name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(72, 72, 73), Text = cfg.name, Parent = self.items.button_holder, Name = "\0", Size = dim2(1, 0, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16 })
    library:create("UIPadding", { Parent = cfg.items.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
    return setmetatable(cfg, library)
end

function library:column(properties)
    local cfg = { items = {}, size = properties.size or 1 }
    cfg.items.column = library:create("Frame", { Parent = self.parent or self.items.tab_parent, BackgroundTransparency = 1, Name = "\0", Size = dim2(0, 0, cfg.size, 0), BorderSizePixel = 0 })
    library:create("UIPadding", { PaddingBottom = dim(0, 10), Parent = cfg.items.column })
    library:create("UIListLayout", { Parent = cfg.items.column, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = dim(0, 10), FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder })
    return setmetatable(cfg, library)
end

function library:sub_tab(properties)
    local cfg = { items = {}, order = properties.order or 0, size = properties.size or 1 }
    cfg.items.tab_parent = library:create("Frame", { Parent = self.items.tab, BackgroundTransparency = 1, Name = "\0", Size = dim2(0, 0, cfg.size, 0), BorderSizePixel = 0, Visible = true })
    library:create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, VerticalFlex = Enum.UIFlexAlignment.Fill, Parent = cfg.items.tab_parent, Padding = dim(0, 7), SortOrder = Enum.SortOrder.LayoutOrder })
    return setmetatable(cfg, library)
end

function library:section(properties)
    local cfg = {
        name = properties.name or properties.Name or "section",
        default = properties.default or false,
        size = properties.size or properties.Size or self.size or 0.5,
        icon = properties.icon or properties.Icon or "http://www.roblox.com/asset/?id=6022668898",
        items = {},
    }
    local items = cfg.items

    items.outline = library:create("Frame", { Name = "\0", Parent = self.items.column, Size = dim2(0, 0, cfg.size, -3), BorderSizePixel = 0, BackgroundColor3 = rgb(25, 25, 29) })
    library:create("UICorner", { Parent = items.outline, CornerRadius = dim(0, 7) })
    items.inline = library:create("Frame", { Parent = items.outline, Name = "\0", Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 1, -2), BorderSizePixel = 0, BackgroundColor3 = rgb(22, 22, 24) })
    library:create("UICorner", { Parent = items.inline, CornerRadius = dim(0, 7) })

    items.scrolling = library:create("ScrollingFrame", { ScrollBarImageColor3 = rgb(44, 44, 46), Active = true, AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, Parent = items.inline, Name = "\0", Size = dim2(1, 0, 1, -40), BackgroundTransparency = 1, Position = dim2(0, 0, 0, 35), BorderSizePixel = 0, CanvasSize = dim2(0, 0, 0, 0) })
    items.elements = library:create("Frame", { Parent = items.scrolling, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 10, 0, 10), Size = dim2(1, -20, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y })
    library:create("UIListLayout", { Parent = items.elements, Padding = dim(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })
    library:create("UIPadding", { PaddingBottom = dim(0, 15), Parent = items.elements })

    items.button = library:create("TextButton", { FontFace = fonts.font, Text = "", AutoButtonColor = false, Parent = items.outline, Name = "\0", Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 0, 35), BorderSizePixel = 0, TextSize = 16, BackgroundColor3 = rgb(19, 19, 21) })
    library:create("UICorner", { Parent = items.button, CornerRadius = dim(0, 7) })
    items.Icon = library:create("ImageLabel", { ImageColor3 = themes.preset.accent, Parent = items.button, AnchorPoint = vec2(0, 0.5), Image = cfg.icon, BackgroundTransparency = 1, Position = dim2(0, 10, 0.5, 0), Name = "\0", Size = dim2(0, 22, 0, 22), BorderSizePixel = 0 })
    library:apply_theme(items.Icon, "accent", "ImageColor3")
    items.section_title = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(255, 255, 255), Text = cfg.name, Parent = items.button, Name = "\0", Size = dim2(0, 0, 1, 0), Position = dim2(0, 40, 0, -1), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, TextSize = 16 })
    library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = items.button, Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 1), BorderSizePixel = 0, BackgroundColor3 = rgb(36, 36, 37) })

    return setmetatable(cfg, library)
end

-- Elements
local function add_separator(self)
    library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = self.items.elements, Position = dim2(0, 0, 1, 0), Size = dim2(1, 1, 0, 1), BorderSizePixel = 0, BackgroundColor3 = rgb(36, 36, 37) })
end

function library:label(options)
    local cfg = { name = options.name or "Label", wrapped = options.wrapped or false, seperator = options.seperator or false, info = options.info, items = {} }
    local items = cfg.items

    items.label = library:create("TextButton", { FontFace = fonts.small, Text = "", Parent = self.items.elements, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14 })
    items.name = library:create("TextLabel", { FontFace = fonts.small, TextColor3 = rgb(245, 245, 245), Text = cfg.name, TextWrapped = cfg.wrapped, Parent = items.label, Name = "\0", Size = dim2(1, 0, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16, RichText = true })
    if cfg.info then
        items.info = library:create("TextLabel", { FontFace = fonts.small, TextColor3 = rgb(130, 130, 130), TextWrapped = true, Text = cfg.info, Parent = items.label, Name = "\0", Position = dim2(0, 5, 0, 17), Size = dim2(1, -10, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16 })
    end
    library:create("UIPadding", { Parent = items.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
    items.right_components = library:create("Frame", { Parent = items.label, Name = "\0", Position = dim2(1, 0, 0, 0), Size = dim2(0, 0, 1, 0), BorderSizePixel = 0 })
    library:create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = items.right_components, Padding = dim(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })

    if cfg.seperator then add_separator(self) end
    function cfg.set(text) items.name.Text = text end
    return setmetatable(cfg, library)
end

function library:button(options)
    local cfg = { name = options.name or "Button", callback = options.callback or function() end, items = {} }
    local items = cfg.items

    items.button_element = library:create("Frame", { Parent = self.items.elements, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y })
    items.button = library:create("TextButton", { FontFace = fonts.font, Text = "", AutoButtonColor = false, AnchorPoint = vec2(1, 0), Parent = items.button_element, Name = "\0", Position = dim2(1, -4, 0, 0), Size = dim2(1, -8, 0, 30), BorderSizePixel = 0, TextSize = 14, BackgroundColor3 = rgb(33, 33, 35) })
    library:create("UICorner", { Parent = items.button, CornerRadius = dim(0, 3) })
    items.name = library:create("TextLabel", { FontFace = fonts.small, TextColor3 = rgb(245, 245, 245), Text = cfg.name, Parent = items.button, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 1, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })

    items.button.MouseButton1Click:Connect(function()
        cfg.callback()
        items.name.TextColor3 = themes.preset.accent
        library:tween(items.name, { TextColor3 = rgb(245, 245, 245) })
    end)
    return setmetatable(cfg, library)
end

function library:textbox(options)
    local cfg = { name = options.name or "TextBox", default = options.default or "", flag = options.flag or library:next_flag(), callback = options.callback or function() end, items = {} }
    flags[cfg.flag] = cfg.default
    local items = cfg.items

    items.textbox = library:create("TextButton", { LayoutOrder = -1, FontFace = fonts.font, Text = "", Parent = self.items.elements, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14 })
    items.name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(245, 245, 245), Text = cfg.name, Parent = items.textbox, Name = "\0", Size = dim2(1, 0, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16 })
    library:create("UIPadding", { Parent = items.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
    items.right_components = library:create("Frame", { Parent = items.textbox, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 4, 0, 19), Size = dim2(1, 0, 0, 12), BorderSizePixel = 0 })
    library:create("UIListLayout", { Parent = items.right_components, Padding = dim(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal })
    items.input = library:create("TextBox", { FontFace = fonts.font, Text = "", Parent = items.right_components, Name = "\0", TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0, PlaceholderColor3 = rgb(255, 255, 255), ClearTextOnFocus = false, TextSize = 14, TextColor3 = rgb(72, 72, 72), Position = dim2(1, 0, 0, 0), Size = dim2(1, -4, 0, 30), BackgroundColor3 = rgb(33, 33, 35) })
    library:create("UICorner", { Parent = items.input, CornerRadius = dim(0, 3) })
    library:create("UIPadding", { Parent = items.right_components, PaddingTop = dim(0, 4), PaddingRight = dim(0, 4) })

    function cfg.set(text)
        flags[cfg.flag] = text
        items.input.Text = text
        cfg.callback(text)
    end

    items.input:GetPropertyChangedSignal("Text"):Connect(function() cfg.set(items.input.Text) end)
    items.input.Focused:Connect(function() library:tween(items.input, { TextColor3 = rgb(245, 245, 245) }) end)
    items.input.FocusLost:Connect(function() library:tween(items.input, { TextColor3 = rgb(72, 72, 72) }) end)

    cfg.set(cfg.default)
    config_flags[cfg.flag] = cfg.set
    return setmetatable(cfg, library)
end

function library:list(properties)
    local cfg = { items = {}, options = properties.options or { "1", "2", "3" }, flag = properties.flag or library:next_flag(), callback = properties.callback or function() end, data_store = {}, current_element = nil }
    local items = cfg.items

    items.list = library:create("Frame", { Parent = self.items.elements, BackgroundTransparency = 1, Name = "\0", Size = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY })
    library:create("UIListLayout", { Parent = items.list, Padding = dim(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })
    library:create("UIPadding", { Parent = items.list, PaddingRight = dim(0, 4), PaddingLeft = dim(0, 4) })

    function cfg.refresh_options(options_to_refresh)
        local old_selected = flags[cfg.flag]
        cfg.current_element = nil
        for _, option in cfg.data_store do option:Destroy() end
        cfg.data_store = {}

        for _, option_data in options_to_refresh do
            local button = library:create("TextButton", { FontFace = fonts.small, Text = "", AutoButtonColor = false, AnchorPoint = vec2(1, 0), Parent = items.list, Name = "\0", Position = dim2(1, 0, 0, 0), Size = dim2(1, 0, 0, 30), BorderSizePixel = 0, TextSize = 14, BackgroundColor3 = rgb(33, 33, 35) })
            cfg.data_store[#cfg.data_store + 1] = button
            local name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(72, 72, 73), Text = option_data, Parent = button, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 1, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })
            library:create("UICorner", { Parent = button, CornerRadius = dim(0, 3) })

            if option_data == old_selected then
                library:tween(name, { TextColor3 = rgb(245, 245, 245) })
                cfg.current_element = name
            end

            button.MouseButton1Click:Connect(function()
                local current = cfg.current_element
                if current and current ~= name then library:tween(current, { TextColor3 = rgb(72, 72, 72) }) end
                flags[cfg.flag] = option_data
                cfg.callback(option_data)
                library:tween(name, { TextColor3 = rgb(245, 245, 245) })
                cfg.current_element = name
            end)
            name.MouseEnter:Connect(function()
                if cfg.current_element ~= name then library:tween(name, { TextColor3 = rgb(140, 140, 140) }) end
            end)
            name.MouseLeave:Connect(function()
                if cfg.current_element ~= name then library:tween(name, { TextColor3 = rgb(72, 72, 72) }) end
            end)
        end
    end

    cfg.refresh_options(cfg.options)
    return setmetatable(cfg, library)
end

function library:keybind(options)
    local cfg = {
        flag = options.flag or library:next_flag(), callback = options.callback or function() end,
        name = options.name, seperator = options.seperator or false,
        key = options.key, mode = options.mode or "Toggle", active = options.default or false,
        open = false, binding = nil, hold_instances = {}, items = {},
    }
    flags[cfg.flag] = { mode = cfg.mode, key = cfg.key, active = cfg.active }
    local items = cfg.items

    items.keybind_element = library:create("TextButton", { FontFace = fonts.font, Text = "", Parent = self.items.elements, Name = "\0", BackgroundTransparency = 1, Size = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14 })
    items.name = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(245, 245, 245), Text = cfg.name, Parent = items.keybind_element, Name = "\0", Size = dim2(1, 0, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 16 })
    library:create("UIPadding", { Parent = items.name, PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
    items.right_components = library:create("Frame", { Parent = items.keybind_element, Name = "\0", Position = dim2(1, 0, 0, 0), Size = dim2(0, 0, 1, 0), BorderSizePixel = 0 })
    library:create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = items.right_components, Padding = dim(0, 7), SortOrder = Enum.SortOrder.LayoutOrder })
    items.keybind_holder = library:create("TextButton", { FontFace = fonts.font, Text = "", Parent = items.right_components, AutoButtonColor = false, AnchorPoint = vec2(1, 0), Size = dim2(0, 0, 0, 16), Name = "\0", Position = dim2(1, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, TextSize = 14, BackgroundColor3 = rgb(33, 33, 35) })
    library:create("UICorner", { Parent = items.keybind_holder, CornerRadius = dim(0, 4) })
    items.key = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(86, 86, 87), Text = "NONE", Parent = items.keybind_holder, Name = "\0", Size = dim2(1, -12, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })
    library:create("UIPadding", { Parent = items.key, PaddingTop = dim(0, 1), PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })

    items.dropdown = library:create("Frame", { Parent = library.items, Name = "\0", BackgroundTransparency = 1, Size = dim2(0, 0, 0, 0), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X })
    items.inline = library:create("Frame", { Parent = items.dropdown, Size = dim2(1, 0, 1, 0), Name = "\0", ClipsDescendants = true, BorderSizePixel = 0, BackgroundColor3 = rgb(22, 22, 24) })
    library:create("UIPadding", { PaddingBottom = dim(0, 6), PaddingTop = dim(0, 3), PaddingLeft = dim(0, 3), Parent = items.inline })
    library:create("UIListLayout", { Parent = items.inline, Padding = dim(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
    library:create("UICorner", { Parent = items.inline, CornerRadius = dim(0, 4) })

    cfg.y_size = 20
    for _, option in { "Hold", "Toggle", "Always" } do
        local btn = library:create("TextButton", { FontFace = fonts.font, TextColor3 = rgb(72, 72, 73), Text = option, Parent = items.inline, Name = "\0", Size = dim2(0, 0, 0, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })
        cfg.hold_instances[option] = btn
        library:apply_theme(btn, "accent", "TextColor3")
        cfg.y_size += btn.AbsoluteSize.Y
        library:create("UIPadding", { Parent = btn, PaddingTop = dim(0, 1), PaddingRight = dim(0, 5), PaddingLeft = dim(0, 5) })
        btn.MouseButton1Click:Connect(function()
            cfg.set(option)
            cfg.set_visible(false)
            cfg.open = false
        end)
    end

    if cfg.seperator then add_separator(self) end

    function cfg.modify_mode_color(path)
        for _, v in cfg.hold_instances do v.TextColor3 = rgb(72, 72, 72) end
        cfg.hold_instances[path].TextColor3 = themes.preset.accent
    end

    function cfg.set_mode(mode)
        cfg.mode = mode
        if mode == "Always" then cfg.set(true) elseif mode == "Hold" then cfg.set(false) end
        flags[cfg.flag].mode = mode
        cfg.modify_mode_color(mode)
    end

    function cfg.set(input)
        if type(input) == "boolean" then
            cfg.active = input
            if cfg.mode == "Always" then cfg.active = true end
        elseif tostring(input):find("Enum") then
            input = input.Name == "Escape" and "NONE" or input
            cfg.key = input or "NONE"
        elseif find({ "Toggle", "Hold", "Always" }, input) then
            if input == "Always" then cfg.active = true end
            cfg.mode = input
            cfg.set_mode(cfg.mode)
        elseif type(input) == "table" then
            input.key = type(input.key) == "string" and input.key ~= "NONE" and library:convert_enum(input.key) or input.key
            input.key = input.key == Enum.KeyCode.Escape and "NONE" or input.key
            cfg.key = input.key or "NONE"
            cfg.mode = input.mode or "Toggle"
            if input.active then cfg.active = input.active end
            cfg.set_mode(cfg.mode)
        end

        cfg.callback(cfg.active)

        local text = tostring(cfg.key) ~= "Enums" and (keys[cfg.key] or tostring(cfg.key):gsub("Enum.", "")) or nil
        items.key.Text = text and (tostring(text):gsub("KeyCode.", ""):gsub("UserInputType.", "")) or "NONE"
        flags[cfg.flag] = { mode = cfg.mode, key = cfg.key, active = cfg.active }
    end

    function cfg.set_visible(bool)
        local size = bool and cfg.y_size or 0
        library:tween(items.dropdown, { Size = dim_offset(items.keybind_holder.AbsoluteSize.X, size) })
        items.dropdown.Position = dim_offset(items.keybind_holder.AbsolutePosition.X, items.keybind_holder.AbsolutePosition.Y + items.keybind_holder.AbsoluteSize.Y + 60)
    end

    items.keybind_holder.MouseButton1Down:Connect(function()
        task.wait()
        items.key.Text = "..."
        cfg.binding = library:connection(uis.InputBegan, function(keycode)
            cfg.set(keycode.KeyCode ~= Enum.KeyCode.Unknown and keycode.KeyCode or keycode.UserInputType)
            cfg.binding:Disconnect()
            cfg.binding = nil
        end)
    end)

    items.keybind_holder.MouseButton2Down:Connect(function()
        cfg.open = not cfg.open
        cfg.set_visible(cfg.open)
    end)

    library:connection(uis.InputBegan, function(input, game_event)
        if game_event then return end
        local selected = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
        if selected == cfg.key then
            if cfg.mode == "Toggle" then
                cfg.active = not cfg.active
                cfg.set(cfg.active)
            elseif cfg.mode == "Hold" then
                cfg.set(true)
            end
        end
    end)

    library:connection(uis.InputEnded, function(input, game_event)
        if game_event then return end
        local selected = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
        if selected == cfg.key and cfg.mode == "Hold" then cfg.set(false) end
    end)

    cfg.set({ mode = cfg.mode, active = cfg.active, key = cfg.key })
    config_flags[cfg.flag] = cfg.set
    return setmetatable(cfg, library)
end

function library:colorpicker(options)
    local cfg = {
        name = options.name or "Color", flag = options.flag or library:next_flag(),
        color = options.color or color(1, 1, 1), alpha = options.alpha and 1 - options.alpha or 0,
        open = false, callback = options.callback or function() end, items = {},
        seperator = options.seperator or false,
    }

    local dragging_sat, dragging_hue, dragging_alpha = false, false, false
    local h, s, v = cfg.color:ToHSV()
    local a = cfg.alpha
    flags[cfg.flag] = { Color = cfg.color, Transparency = cfg.alpha }

    local label
    if not self.items.right_components then
        label = self:label({ name = cfg.name, seperator = cfg.seperator })
    end

    local items = cfg.items
    items.colorpicker = library:create("TextButton", { FontFace = fonts.small, Text = "", AutoButtonColor = false, AnchorPoint = vec2(1, 0), Parent = label and label.items.right_components or self.items.right_components, Name = "\0", Position = dim2(1, 0, 0, 0), Size = dim2(0, 16, 0, 16), BorderSizePixel = 0, TextSize = 14, BackgroundColor3 = rgb(54, 31, 184) })
    library:create("UICorner", { Parent = items.colorpicker, CornerRadius = dim(0, 4) })
    items.colorpicker_inline = library:create("Frame", { Parent = items.colorpicker, Size = dim2(1, -2, 1, -2), Name = "\0", BorderMode = Enum.BorderMode.Inset, Position = dim2(0, 1, 0, 1), BorderSizePixel = 0, BackgroundColor3 = rgb(54, 31, 184) })
    library:create("UICorner", { Parent = items.colorpicker_inline, CornerRadius = dim(0, 4) })
    library:create("UIGradient", { Color = rgbseq { rgbkey(0, rgb(211, 211, 211)), rgbkey(1, rgb(211, 211, 211)) }, Parent = items.colorpicker_inline })

    items.colorpicker_holder = library:create("Frame", { Parent = library.other, Name = "\0", Position = dim2(0.2, 20, 0.297, 0), Size = dim2(0, 166, 0, 197), BorderSizePixel = 0, Visible = true, BackgroundColor3 = rgb(25, 25, 29) })
    items.colorpicker_fade = library:create("Frame", { Parent = items.colorpicker_holder, Name = "\0", BackgroundTransparency = 0, Size = dim2(1, 0, 1, 0), BorderSizePixel = 0, ZIndex = 100, BackgroundColor3 = rgb(25, 25, 29) })
    items.colorpicker_components = library:create("Frame", { Parent = items.colorpicker_holder, Name = "\0", Position = dim2(0, 1, 0, 1), Size = dim2(1, -2, 1, -2), BorderSizePixel = 0, BackgroundColor3 = rgb(22, 22, 24) })
    library:create("UICorner", { Parent = items.colorpicker_components, CornerRadius = dim(0, 6) })

    items.saturation_holder = library:create("Frame", { Parent = items.colorpicker_components, Name = "\0", Position = dim2(0, 7, 0, 7), Size = dim2(1, -14, 1, -80), BorderSizePixel = 0, BackgroundColor3 = rgb(255, 39, 39) })
    items.sat = library:create("TextButton", { Parent = items.saturation_holder, Name = "\0", Size = dim2(1, 0, 1, 0), Text = "", AutoButtonColor = false, ZIndex = 2, BorderSizePixel = 0, BackgroundColor3 = rgb(255, 255, 255) })
    library:create("UICorner", { Parent = items.sat, CornerRadius = dim(0, 4) })
    library:create("UIGradient", { Rotation = 270, Transparency = numseq { numkey(0, 0), numkey(1, 1) }, Parent = items.sat, Color = rgbseq { rgbkey(0, rgb(0, 0, 0)), rgbkey(1, rgb(0, 0, 0)) } })
    items.val = library:create("Frame", { Name = "\0", Parent = items.saturation_holder, Size = dim2(1, 0, 1, 0), BorderSizePixel = 0, BackgroundColor3 = rgb(255, 255, 255) })
    library:create("UIGradient", { Parent = items.val, Transparency = numseq { numkey(0, 0), numkey(1, 1) } })
    library:create("UICorner", { Parent = items.val, CornerRadius = dim(0, 4) })
    library:create("UICorner", { Parent = items.saturation_holder, CornerRadius = dim(0, 4) })

    items.satvalpicker = library:create("TextButton", { AutoButtonColor = false, Text = "", AnchorPoint = vec2(0, 1), Parent = items.saturation_holder, Name = "\0", Position = dim2(0, 0, 4, 0), Size = dim2(0, 8, 0, 8), ZIndex = 5, BorderSizePixel = 0, BackgroundColor3 = rgb(255, 0, 0) })
    library:create("UICorner", { Parent = items.satvalpicker, CornerRadius = dim(0, 9999) })
    library:create("UIStroke", { Color = rgb(255, 255, 255), Parent = items.satvalpicker, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

    items.hue_gradient = library:create("TextButton", { Parent = items.colorpicker_components, Name = "\0", Position = dim2(0, 10, 1, -64), Size = dim2(1, -20, 0, 8), BorderSizePixel = 0, BackgroundColor3 = rgb(255, 255, 255), AutoButtonColor = false, Text = "" })
    library:create("UIGradient", { Color = rgbseq { rgbkey(0, rgb(255, 0, 0)), rgbkey(0.17, rgb(255, 255, 0)), rgbkey(0.33, rgb(0, 255, 0)), rgbkey(0.5, rgb(0, 255, 255)), rgbkey(0.67, rgb(0, 0, 255)), rgbkey(0.83, rgb(255, 0, 255)), rgbkey(1, rgb(255, 0, 0)) }, Parent = items.hue_gradient })
    library:create("UICorner", { Parent = items.hue_gradient, CornerRadius = dim(0, 6) })
    items.hue_picker = library:create("TextButton", { AutoButtonColor = false, Text = "", AnchorPoint = vec2(0, 0.5), Parent = items.hue_gradient, Name = "\0", Position = dim2(0, 0, 0.5, 0), Size = dim2(0, 8, 0, 8), ZIndex = 5, BorderSizePixel = 0, BackgroundColor3 = rgb(255, 0, 0) })
    library:create("UICorner", { Parent = items.hue_picker, CornerRadius = dim(0, 9999) })
    library:create("UIStroke", { Color = rgb(255, 255, 255), Parent = items.hue_picker, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

    items.alpha_gradient = library:create("TextButton", { Parent = items.colorpicker_components, Name = "\0", Position = dim2(0, 10, 1, -46), Size = dim2(1, -20, 0, 8), BorderSizePixel = 0, BackgroundColor3 = rgb(25, 25, 29), AutoButtonColor = false, Text = "" })
    library:create("UICorner", { Parent = items.alpha_gradient, CornerRadius = dim(0, 6) })
    items.alpha_picker = library:create("TextButton", { AutoButtonColor = false, Text = "", AnchorPoint = vec2(0, 0.5), Parent = items.alpha_gradient, Name = "\0", Position = dim2(1, 0, 0.5, 0), Size = dim2(0, 8, 0, 8), ZIndex = 5, BorderSizePixel = 0, BackgroundColor3 = rgb(255, 0, 0) })
    library:create("UICorner", { Parent = items.alpha_picker, CornerRadius = dim(0, 9999) })
    library:create("UIStroke", { Color = rgb(255, 255, 255), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = items.alpha_picker })
    library:create("UIGradient", { Color = rgbseq { rgbkey(0, rgb(0, 0, 0)), rgbkey(1, rgb(255, 255, 255)) }, Parent = items.alpha_gradient })
    items.alpha_indicator = library:create("ImageLabel", { ScaleType = Enum.ScaleType.Tile, Parent = items.alpha_gradient, Image = "rbxassetid://18274452449", BackgroundTransparency = 1, Name = "\0", Size = dim2(1, 0, 1, 0), TileSize = dim2(0, 6, 0, 6), BorderSizePixel = 0, BackgroundColor3 = rgb(0, 0, 0) })
    library:create("UIGradient", { Color = rgbseq { rgbkey(0, rgb(112, 112, 112)), rgbkey(1, rgb(255, 0, 0)) }, Transparency = numseq { numkey(0, 0.806), numkey(1, 0) }, Parent = items.alpha_indicator })
    library:create("UICorner", { Parent = items.alpha_indicator, CornerRadius = dim(0, 6) })
    library:create("UIGradient", { Rotation = 90, Parent = items.colorpicker_components, Color = rgbseq { rgbkey(0, rgb(255, 255, 255)), rgbkey(1, rgb(66, 66, 66)) } })

    items.input = library:create("TextBox", { FontFace = fonts.font, AnchorPoint = vec2(1, 1), Text = "", Parent = items.colorpicker_components, Name = "\0", TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0, PlaceholderColor3 = rgb(255, 255, 255), ClearTextOnFocus = false, TextSize = 14, TextColor3 = rgb(72, 72, 72), Position = dim2(1, -8, 1, -11), Size = dim2(1, -16, 0, 18), BackgroundColor3 = rgb(33, 33, 35) })
    library:create("UICorner", { Parent = items.input, CornerRadius = dim(0, 3) })
    library:create("UICorner", { Parent = items.colorpicker_holder, Name = "\0", CornerRadius = dim(0, 4) })

    function cfg.set_visible(bool)
        items.colorpicker_fade.BackgroundTransparency = 0
        items.colorpicker_holder.Parent = bool and library.items or library.other
        items.colorpicker_holder.Position = dim_offset(items.colorpicker.AbsolutePosition.X, items.colorpicker.AbsolutePosition.Y + items.colorpicker.AbsoluteSize.Y + 45)
        library:tween(items.colorpicker_fade, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, 0.4)
        library:tween(items.colorpicker_holder, { Position = items.colorpicker_holder.Position + dim_offset(0, 20) })
        if not (self.sanity and library.current_open == self and self.open) then library:close_element(cfg) end
    end

    function cfg.set(new_color, alpha)
        if type(new_color) == "boolean" then return end
        if new_color then h, s, v = new_color:ToHSV() end
        if alpha then a = alpha end
        local c = hsv(h, s, v)

        library:tween(items.hue_picker, { Position = dim2(0, (items.hue_gradient.AbsoluteSize.X - items.hue_picker.AbsoluteSize.X) * h, 0.5, 0) }, Enum.EasingStyle.Linear, 0.05)
        library:tween(items.alpha_picker, { Position = dim2(0, (items.alpha_gradient.AbsoluteSize.X - items.alpha_picker.AbsoluteSize.X) * (1 - a), 0.5, 0) }, Enum.EasingStyle.Linear, 0.05)
        library:tween(items.satvalpicker, { Position = dim2(0, s * (items.saturation_holder.AbsoluteSize.X - items.satvalpicker.AbsoluteSize.X), 1, 1 - v * (items.saturation_holder.AbsoluteSize.Y - items.satvalpicker.AbsoluteSize.Y)) }, Enum.EasingStyle.Linear, 0.05)

        items.alpha_indicator:FindFirstChildOfClass("UIGradient").Color = rgbseq { rgbkey(0, rgb(112, 112, 112)), rgbkey(1, hsv(h, 1, 1)) }
        items.colorpicker.BackgroundColor3 = c
        items.colorpicker_inline.BackgroundColor3 = c
        items.saturation_holder.BackgroundColor3 = hsv(h, 1, 1)
        items.hue_picker.BackgroundColor3 = hsv(h, 1, 1)
        items.alpha_picker.BackgroundColor3 = hsv(h, 1, 1 - a)
        items.satvalpicker.BackgroundColor3 = hsv(h, s, v)

        flags[cfg.flag] = { Color = c, Transparency = a }

        items.input.Text = string.format("%s, %s, %s, ", library:round(c.R * 255), library:round(c.G * 255), library:round(c.B * 255))
        items.input.Text ..= library:round(1 - a, 0.01)

        cfg.callback(c, a)
    end

    function cfg.update_color()
        local m = uis:GetMouseLocation()
        local offset = vec2(m.X, m.Y - gui_offset)
        if dragging_sat then
            s = clamp((offset - items.sat.AbsolutePosition).X / items.sat.AbsoluteSize.X, 0, 1)
            v = 1 - clamp((offset - items.sat.AbsolutePosition).Y / items.sat.AbsoluteSize.Y, 0, 1)
        elseif dragging_hue then
            h = clamp((offset - items.hue_gradient.AbsolutePosition).X / items.hue_gradient.AbsoluteSize.X, 0, 1)
        elseif dragging_alpha then
            a = 1 - clamp((offset - items.alpha_gradient.AbsolutePosition).X / items.alpha_gradient.AbsoluteSize.X, 0, 1)
        end
        cfg.set()
    end

    items.colorpicker.MouseButton1Click:Connect(function()
        cfg.open = not cfg.open
        cfg.set_visible(cfg.open)
    end)

    library:connection(uis.InputChanged, function(input)
        if (dragging_sat or dragging_hue or dragging_alpha) and input.UserInputType == Enum.UserInputType.MouseMovement then
            cfg.update_color()
        end
    end)
    library:connection(uis.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging_sat, dragging_hue, dragging_alpha = false, false, false
        end
    end)

    items.alpha_gradient.MouseButton1Down:Connect(function() dragging_alpha = true end)
    items.hue_gradient.MouseButton1Down:Connect(function() dragging_hue = true end)
    items.sat.MouseButton1Down:Connect(function() dragging_sat = true end)

    items.input.FocusLost:Connect(function()
        local r, g, b, al = library:convert(items.input.Text)
        if r and g and b and al then cfg.set(rgb(r, g, b), 1 - al) end
        library:tween(items.input, { TextColor3 = rgb(72, 72, 72) })
    end)
    items.input.Focused:Connect(function() library:tween(items.input, { TextColor3 = rgb(245, 245, 245) }) end)

    cfg.set(cfg.color, cfg.alpha)
    config_flags[cfg.flag] = cfg.set
    return setmetatable(cfg, library)
end

-- Notifications
function notifications:refresh_notifs()
    local offset = 50
    for _, v in notifications.notifs do
        library:tween(v, { Position = dim_offset(20, offset) }, Enum.EasingStyle.Quad, 0.4)
        offset += (v.AbsoluteSize.Y + 10)
    end
    return offset
end

function notifications:fade(path, is_fading)
    local fading = is_fading and 1 or 0
    library:tween(path, { BackgroundTransparency = fading }, Enum.EasingStyle.Quad, 1)
    for _, instance in path:GetDescendants() do
        if not instance:IsA("GuiObject") then
            if instance:IsA("UIStroke") then library:tween(instance, { Transparency = fading }, Enum.EasingStyle.Quad, 1) end
        elseif instance:IsA("TextLabel") then
            library:tween(instance, { TextTransparency = fading })
        elseif instance:IsA("Frame") then
            library:tween(instance, { BackgroundTransparency = is_fading and 1 or 0.6 }, Enum.EasingStyle.Quad, 1)
        end
    end
end

function notifications:create_notification(options)
    local cfg = { name = options.name or "Title", info = options.info or "Info", lifetime = options.lifetime or 3, items = {} }
    local items = cfg.items

    items.notification = library:create("Frame", { Parent = library.items, Size = dim2(0, 210, 0, 53), Name = "\0", BorderSizePixel = 0, BackgroundTransparency = 1, AnchorPoint = vec2(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = rgb(14, 14, 16) })
    if library.is_mobile then
        library:create("UIScale", { Parent = items.notification, Scale = library.mobile_scale })
    end
    library:create("UIStroke", { Color = rgb(23, 23, 29), Parent = items.notification, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
    items.title = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(255, 255, 255), Text = cfg.name, Parent = items.notification, Name = "\0", BackgroundTransparency = 1, Position = dim2(0, 7, 0, 6), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })
    library:create("UICorner", { Parent = items.notification, CornerRadius = dim(0, 3) })
    items.info = library:create("TextLabel", { FontFace = fonts.font, TextColor3 = rgb(145, 145, 145), Text = cfg.info, Parent = items.notification, Name = "\0", Position = dim2(0, 9, 0, 22), BorderSizePixel = 0, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.XY, TextSize = 14 })
    library:create("UIPadding", { PaddingBottom = dim(0, 17), PaddingRight = dim(0, 8), Parent = items.info })
    items.bar = library:create("Frame", { AnchorPoint = vec2(0, 1), Parent = items.notification, Name = "\0", Position = dim2(0, 8, 1, -6), Size = dim2(0, 0, 0, 5), BackgroundTransparency = 1, BorderSizePixel = 0, BackgroundColor3 = themes.preset.accent })
    library:create("UICorner", { Parent = items.bar, CornerRadius = dim(0, 999) })
    library:create("UIPadding", { PaddingRight = dim(0, 8), Parent = items.notification })

    local index = #notifications.notifs + 1
    notifications.notifs[index] = items.notification
    notifications:fade(items.notification, false)
    items.notification.Position = dim_offset(20, notifications:refresh_notifs())

    library:tween(items.notification, { AnchorPoint = vec2(0, 0) }, Enum.EasingStyle.Quad, 1)
    library:tween(items.bar, { Size = dim2(1, -8, 0, 5) }, Enum.EasingStyle.Quad, cfg.lifetime)

    task.spawn(function()
        task.wait(cfg.lifetime)
        notifications.notifs[index] = nil
        notifications:fade(items.notification, true)
        library:tween(items.notification, { AnchorPoint = vec2(1, 0) }, Enum.EasingStyle.Quad, 1)
        task.wait(1)
        items.notification:Destroy()
    end)
end

-- Settings category (Configs + Playerlist)
function library:init_config(window, opts)
    opts = opts or {}
    local menu_key = opts.menu_key or Enum.KeyCode.Insert
    local show_server = opts.show_server_buttons ~= false
    local show_playerlist = opts.show_playerlist ~= false
    local tab_names = show_playerlist and { "Main", "Playerlist" } or { "Main" }

    -- Preset configs: written once into the config folder if they don't exist yet
    -- format: { name = { flag_name = value, ... } }
    for name, data in next, (opts.default_configs or {}) do
        local path = config_path(clean_name(name))
        if not isfile(path) then
            writefile(path, http_service:JSONEncode(data))
        end
    end

    window:seperator({ name = opts.category_name or "Settings" })
    local main, playerlist = window:tab({ name = opts.tab_name or "Configs", tabs = tab_names })

    -- Configs tab
    local column = main:column({})
    local section = column:section({ name = "Configs", size = 1, icon = "rbxassetid://139628202576511" })
    config_holder = section:list({ options = {}, flag = "config_name_list", callback = function() end })
    library:update_config_list()

    local function selected_config()
        local name = flags["config_name_list"]
        if not name then
            notifications:create_notification({ name = "Configs", info = "Select a config first" })
        end
        return name
    end

    column = main:column({})
    section = column:section({ name = "Settings", size = 1, icon = "rbxassetid://129380150574313" })
    section:textbox({ name = "Config name:", flag = "config_name_text" })

    section:button({ name = "Save", callback = function()
        pcall(function()
            local name = clean_name(flags["config_name_text"])
            if name == "" then
                notifications:create_notification({ name = "Configs", info = "Type a config name first" })
                return
            end
            writefile(config_path(name), library:get_config())
            library:update_config_list()
            notifications:create_notification({ name = "Configs", info = "Saved config to:\n" .. name })
        end)
    end })

    section:button({ name = "Overwrite", callback = function()
        pcall(function()
            local name = selected_config()
            if not name then return end
            writefile(config_path(name), library:get_config())
            library:update_config_list()
            notifications:create_notification({ name = "Configs", info = "Overwrote config:\n" .. name })
        end)
    end })

    section:button({ name = "Load", callback = function()
        pcall(function()
            local name = selected_config()
            if not name then return end
            if not isfile(config_path(name)) then
                notifications:create_notification({ name = "Configs", info = "Config not found:\n" .. name })
                library:update_config_list()
                return
            end
            library:load_config(readfile(config_path(name)))
            library:update_config_list()
            notifications:create_notification({ name = "Configs", info = "Loaded config:\n" .. name })
        end)
    end })

    section:button({ name = "Delete", callback = function()
        pcall(function()
            local name = selected_config()
            if not name then return end
            delfile(config_path(name))
            flags["config_name_list"] = nil
            library:update_config_list()
            notifications:create_notification({ name = "Configs", info = "Deleted config:\n" .. name })
        end)
    end })

    section:colorpicker({ name = "Menu Accent", flag = "menu_accent", callback = function(c) library:update_theme("accent", c) end, color = themes.preset.accent })
    section:keybind({ name = "Menu Bind", flag = "menu_bind", key = menu_key, callback = function(bool) window.toggle_menu(bool) end, seperator = true, default = true })

    local _request = (http_request and http_request) or (request and request) or (http and http.request)

    if show_server then
        section:button({ name = "Join Lowest Server", callback = function()
            local url = string.format("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100", tostring(game.PlaceId))
            local server, cursor
            repeat
                local raw = game:HttpGet(url .. (cursor and ("&cursor=" .. cursor) or ""))
                local decoded = http_service:JSONDecode(raw)
                server = decoded.data[1]
                cursor = decoded.nextPageCursor
            until server or not cursor

            if not server then return end
            if server.id == game.JobId then
                notifications:create_notification({ name = "UI Example", info = "You are already in the smallest server!", lifetime = 10 })
                return
            end
            teleport_service:TeleportToPlaceInstance(game.PlaceId, server.id)
        end })

        section:button({ name = "Server Hop", callback = function()
            local servers = {}
            local response = _request({ Url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100&excludeFullGames=true", game.PlaceId) })
            local body = http_service:JSONDecode(response.Body)
            if body and body.data then
                for _, value in next, body.data do
                    if type(value) == "table" and tonumber(value.playing) and tonumber(value.maxPlayers) and value.playing < value.maxPlayers and value.id ~= game.JobId then
                        insert(servers, value.id)
                    end
                end
            end
            if #servers > 0 then
                teleport_service:TeleportToPlaceInstance(game.PlaceId, servers[math.random(1, #servers)])
            end
        end })

        section:button({ name = "Rejoin", callback = function()
            teleport_service:TeleportToPlaceInstance(game.PlaceId, game.JobId)
        end })
    end

    if show_playerlist then
        -- Playerlist tab
        local _column = playerlist:column({})
        local _section = _column:section({ name = "Players", size = 1 })
        local plr_list = _section:list({ options = {}, flag = "player_list" })

        _column = playerlist:column({})
        _section = _column:section({ name = "Player Options", size = 1 })

        local player_label = _section:label({ name = "Selected Player : None" })
        local status_label = _section:label({ name = "Status : None" })

        task.spawn(function()
            while task.wait(0.1) do
                if not library.items then break end
                local selected = library.flags["player_list"]
                player_label.set(string.format("Selected Player : %s", selected or "None"))

                local status = "None"
                if selected then
                    if find(library.priority, selected) then
                        status = "<font color='rgb(255,0,0)'>Priority</font>"
                    elseif find(library.whitelist, selected) then
                        status = "<font color='rgb(0,255,0)'>Whitelisted</font>"
                    end
                end
                status_label.set("Status : " .. status)
            end
        end)

        local function toggle_list(add_to, remove_from)
            local selected = library.flags["player_list"]
            if not selected then return end
            if find(remove_from, selected) then remove(remove_from, find(remove_from, selected)) end
            if find(add_to, selected) then
                remove(add_to, find(add_to, selected))
                return
            end
            insert(add_to, selected)
        end

        _section:button({ name = "Prioritise", callback = function() toggle_list(library.priority, library.whitelist) end })
        _section:button({ name = "Whitelist", callback = function() toggle_list(library.whitelist, library.priority) end })

        local function refresh_players()
            local cache = {}
            for _, v in players:GetPlayers() do
                if v ~= lp then insert(cache, v.Name) end
            end
            table.sort(cache)
            plr_list.refresh_options(cache)
        end

        task.spawn(refresh_players)
        players.PlayerAdded:Connect(refresh_players)
        players.PlayerRemoving:Connect(refresh_players)
    end
end

return library
