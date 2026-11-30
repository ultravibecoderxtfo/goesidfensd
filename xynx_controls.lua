        -- xynx Atlas controls. These replace the library's rows with the small
        -- grey controls the rest of xynx uses, and add the three shapes the
        -- Bee Swarm menu needs: a slider with a handle, a dropdown, and a live
        -- label. Everything is parented to workareamain so the top-tab grouper
        -- can bucket rows by section.
        local function xynxCorner(instance, radius)
            local ui = Instance.new("UICorner")
            ui.CornerRadius = UDim.new(0, radius)
            ui.Parent = instance
            return ui
        end

        local function xynxStroke(instance, color, thickness)
            local stroke = Instance.new("UIStroke")
            stroke.Color = color
            stroke.Thickness = thickness or 1
            stroke.Parent = instance
            return stroke
        end

        local function xynxCloseMenu()
            local open = rawget(_G, "XYNX_POPUP")
            if open then pcall(function() open:Destroy() end) end
            rawset(_G, "XYNX_POPUP", nil)
        end

        local xynxFont = Enum.Font.Gotham
        local xynxFontMedium = Enum.Font.GothamMedium
        local xynxPaper = Color3.fromRGB(198, 198, 203)
        local xynxInk = Color3.fromRGB(78, 78, 82)
        local xynxDim = Color3.fromRGB(128, 128, 132)
        local xynxDark = Color3.fromRGB(38, 38, 41)

        local function xynxRow(class, name, height)
            local row = Instance.new(class)
            row.Name = name
            row.Parent = workareamain
            row.BackgroundColor3 = xynxPaper
            row.BackgroundTransparency = 1
            row.BorderSizePixel = 0
            row.Size = UDim2.new(0, 320, 0, height)
            if class == "TextButton" then
                row.Text = ""
                row.AutoButtonColor = false
            end
            return row
        end

        function sec:Switch(name, defaultmode, callback)
            local mode = defaultmode == true
            local row = xynxRow("TextButton", "toggleswitch", 24)

            local label = Instance.new("TextLabel")
            label.Parent = row
            label.BackgroundTransparency = 1
            label.Position = UDim2.new(0, 0, 0, 0)
            label.Size = UDim2.new(0, 274, 0, 24)
            label.Font = xynxFont
            label.Text = name
            label.TextColor3 = xynxInk
            label.TextSize = 12
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.TextXAlignment = Enum.TextXAlignment.Left

            local track = Instance.new("Frame")
            track.Parent = row
            track.AnchorPoint = Vector2.new(1, 0.5)
            track.Position = UDim2.new(1, 0, 0.5, 0)
            track.Size = UDim2.new(0, 36, 0, 18)
            track.BackgroundColor3 = Color3.fromRGB(196, 196, 201)
            track.BorderSizePixel = 0
            xynxCorner(track, 9)

            local knob = Instance.new("Frame")
            knob.Parent = track
            knob.Position = UDim2.new(0, 2, 0.5, -7)
            knob.Size = UDim2.new(0, 14, 0, 14)
            knob.BackgroundColor3 = Color3.fromRGB(248, 248, 250)
            knob.BorderSizePixel = 0
            xynxCorner(knob, 7)

            local function paint()
                track.BackgroundColor3 = mode and Color3.fromRGB(104, 104, 109) or Color3.fromRGB(196, 196, 201)
                knob.Position = mode and UDim2.new(0, 20, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
            end
            paint()

            local handle = {}
            function handle:Set(value)
                local nextMode = value == true
                if nextMode == mode then return end
                mode = nextMode
                paint()
            end
            function handle:Get() return mode end

            row.MouseButton1Click:Connect(function()
                mode = not mode
                paint()
                if callback then callback(mode) end
            end)

            return handle
        end

        function sec:Slider(name, value, step, lo, hi, suffix, callback)
            step = tonumber(step) or 1
            if step <= 0 then step = 1 end
            lo = tonumber(lo) or 0
            hi = tonumber(hi) or 100
            if hi <= lo then hi = lo + step end
            local current = math.clamp(tonumber(value) or lo, lo, hi)

            local base = xynxRow("TextButton", "slider", 30)

            local label = Instance.new("TextLabel")
            label.Parent = base
            label.BackgroundTransparency = 1
            label.Position = UDim2.new(0, 0, 0, -2)
            label.Size = UDim2.new(0, 218, 0, 16)
            label.Font = xynxFont
            label.Text = name
            label.TextColor3 = xynxInk
            label.TextSize = 12
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.TextXAlignment = Enum.TextXAlignment.Left

            local valueLabel = Instance.new("TextLabel")
            valueLabel.Parent = base
            valueLabel.AnchorPoint = Vector2.new(1, 0)
            valueLabel.BackgroundTransparency = 1
            valueLabel.Position = UDim2.new(1, 0, 0, -2)
            valueLabel.Size = UDim2.new(0, 96, 0, 16)
            valueLabel.Font = xynxFontMedium
            valueLabel.TextColor3 = xynxDark
            valueLabel.TextSize = 11
            valueLabel.TextXAlignment = Enum.TextXAlignment.Right

            local track = Instance.new("Frame")
            track.Parent = base
            track.BackgroundColor3 = Color3.fromRGB(176, 176, 181)
            track.BorderSizePixel = 0
            track.Position = UDim2.new(0, 0, 0, 21)
            track.Size = UDim2.new(1, 0, 0, 3)
            xynxCorner(track, 2)

            local fill = Instance.new("Frame")
            fill.Parent = track
            fill.BackgroundColor3 = Color3.fromRGB(64, 64, 68)
            fill.BorderSizePixel = 0
            fill.Size = UDim2.new(0, 0, 1, 0)
            xynxCorner(fill, 2)

            local knob = Instance.new("Frame")
            knob.Parent = track
            knob.AnchorPoint = Vector2.new(0.5, 0.5)
            knob.Position = UDim2.new(0, 0, 0.5, 0)
            knob.Size = UDim2.new(0, 9, 0, 9)
            knob.BackgroundColor3 = Color3.fromRGB(52, 52, 56)
            knob.BorderSizePixel = 0
            xynxCorner(knob, 5)

            local function display(v)
                local text
                if step >= 1 then
                    text = tostring(math.floor(v + 0.5))
                else
                    text = string.format("%.1f", v)
                end
                return text .. (suffix or "")
            end

            local function setValue(v, fire)
                v = math.clamp(tonumber(v) or lo, lo, hi)
                v = lo + math.floor((v - lo) / step + 0.5) * step
                v = math.clamp(v, lo, hi)
                current = v
                local alpha = (v - lo) / (hi - lo)
                fill.Size = UDim2.new(alpha, 0, 1, 0)
                knob.Position = UDim2.new(alpha, 0, 0.5, 0)
                valueLabel.Text = display(v)
                if fire and callback then callback(v) end
            end

            setValue(current, false)

            local dragging = false
            local function applyAt(x)
                local width = math.max(track.AbsoluteSize.X, 1)
                local alpha = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
                setValue(lo + alpha * (hi - lo), true)
            end

            base.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = true
                    applyAt(input.Position.X)
                end
            end)
            game:GetService("UserInputService").InputChanged:Connect(function(input)
                if not dragging then return end
                if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                    applyAt(input.Position.X)
                end
            end)
            game:GetService("UserInputService").InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = false
                end
            end)

            local handle = {}
            function handle:Set(v) setValue(v, false) end
            function handle:Get() return current end
            return handle
        end

        function sec:Dropdown(name, selected, choices, multi, callback)
            local options = {}
            for _, choice in ipairs(choices or {}) do
                options[#options + 1] = tostring(choice)
            end

            local picks = {}
            if type(selected) == "table" then
                for _, choice in ipairs(selected) do picks[tostring(choice)] = true end
            elseif selected ~= nil then
                picks[tostring(selected)] = true
            end

            local row = xynxRow("TextButton", "dropdown", 24)

            local label = Instance.new("TextLabel")
            label.Parent = row
            label.BackgroundTransparency = 1
            label.Position = UDim2.new(0, 0, 0, 0)
            label.Size = UDim2.new(0, 158, 0, 24)
            label.Font = xynxFont
            label.Text = name
            label.TextColor3 = xynxInk
            label.TextSize = 12
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.TextXAlignment = Enum.TextXAlignment.Left

            local valueLabel = Instance.new("TextLabel")
            valueLabel.Parent = row
            valueLabel.AnchorPoint = Vector2.new(1, 0.5)
            valueLabel.BackgroundTransparency = 1
            valueLabel.Position = UDim2.new(1, 0, 0.5, 0)
            valueLabel.Size = UDim2.new(0, 154, 0, 24)
            valueLabel.Font = xynxFontMedium
            valueLabel.TextColor3 = xynxDark
            valueLabel.TextSize = 11
            valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
            valueLabel.TextXAlignment = Enum.TextXAlignment.Right

            local function selectionList()
                local list = {}
                for _, option in ipairs(options) do
                    if picks[option] then list[#list + 1] = option end
                end
                return list
            end

            local function paint()
                local list = selectionList()
                local text
                if #list == 0 then
                    text = "None"
                elseif #list <= 2 then
                    text = table.concat(list, ", ")
                else
                    text = tostring(#list) .. " selected"
                end
                valueLabel.Text = text .. "  v"
            end
            paint()

            local function openMenu()
                xynxCloseMenu()
                if not main then return end

                local scale = 1
                if main.AbsoluteSize.X > 0 and main.Size.X.Offset > 0 then
                    scale = main.AbsoluteSize.X / main.Size.X.Offset
                end
                if scale <= 0 then scale = 1 end

                local rowX = (row.AbsolutePosition.X - main.AbsolutePosition.X) / scale
                local rowY = (row.AbsolutePosition.Y - main.AbsolutePosition.Y) / scale
                local width = 260
                local height = math.min(#options * 20 + 8, 188)
                local x = math.clamp(rowX, 6, math.max(6, main.Size.X.Offset - width - 6))
                local y = rowY + 26
                if y + height > main.Size.Y.Offset - 8 then
                    y = math.max(6, rowY - height - 4)
                end

                local container = Instance.new("Frame")
                container.Name = "xynxMenu"
                container.BackgroundTransparency = 1
                container.Size = main.Size
                container.Position = UDim2.new(0, 0, 0, 0)
                container.ZIndex = 50
                container.Parent = main
                rawset(_G, "XYNX_POPUP", container)

                local overlay = Instance.new("TextButton")
                overlay.Name = "dismiss"
                overlay.BackgroundTransparency = 1
                overlay.BorderSizePixel = 0
                overlay.Size = UDim2.new(1, 0, 1, 0)
                overlay.Text = ""
                overlay.AutoButtonColor = false
                overlay.ZIndex = 49
                overlay.Parent = container
                overlay.MouseButton1Click:Connect(xynxCloseMenu)

                local panel = Instance.new("Frame")
                panel.AnchorPoint = Vector2.new(0, 0)
                panel.Position = UDim2.new(0, x, 0, y)
                panel.Size = UDim2.new(0, width, 0, height)
                panel.BackgroundColor3 = Color3.fromRGB(236, 236, 240)
                panel.BorderSizePixel = 0
                panel.ZIndex = 51
                panel.Parent = container
                xynxCorner(panel, 7)
                xynxStroke(panel, Color3.fromRGB(176, 176, 181), 1)

                local list = Instance.new("ScrollingFrame")
                list.Name = "items"
                list.BackgroundTransparency = 1
                list.BorderSizePixel = 0
                list.Position = UDim2.new(0, 4, 0, 4)
                list.Size = UDim2.new(1, -8, 1, -8)
                list.ScrollBarThickness = 2
                list.CanvasSize = UDim2.new(0, 0, 0, 0)
                list.AutomaticCanvasSize = Enum.AutomaticSize.Y
                list.ZIndex = 52
                list.Parent = panel

                local layout = Instance.new("UIListLayout")
                layout.Padding = UDim.new(0, 1)
                layout.SortOrder = Enum.SortOrder.LayoutOrder
                layout.Parent = list

                for index, option in ipairs(options) do
                    local item = Instance.new("TextButton")
                    item.Name = "item"
                    item.LayoutOrder = index
                    item.Size = UDim2.new(1, 0, 0, 19)
                    item.BackgroundColor3 = Color3.fromRGB(214, 214, 219)
                    item.BackgroundTransparency = picks[option] and 0 or 1
                    item.BorderSizePixel = 0
                    item.AutoButtonColor = false
                    item.Font = xynxFont
                    item.Text = (picks[option] and "> " or "   ") .. option
                    item.TextColor3 = picks[option] and Color3.fromRGB(44, 44, 47) or Color3.fromRGB(88, 88, 92)
                    item.TextSize = 11
                    item.TextXAlignment = Enum.TextXAlignment.Left
                    item.ZIndex = 53
                    item.Parent = list

                    item.MouseButton1Click:Connect(function()
                        if multi then
                            if option == "All enabled" then
                                picks = { ["All enabled"] = true }
                            else
                                picks["All enabled"] = nil
                                if picks[option] then picks[option] = nil else picks[option] = true end
                            end
                            paint()
                            local listOut = selectionList()
                            if callback then callback(listOut) end
                            xynxCloseMenu()
                        else
                            picks = { [option] = true }
                            paint()
                            if callback then callback({ option }) end
                            xynxCloseMenu()
                        end
                    end)
                end
            end

            row.MouseButton1Click:Connect(function()
                local open = rawget(_G, "XYNX_POPUP")
                if open and open.Parent then
                    xynxCloseMenu()
                else
                    openMenu()
                end
            end)

            workareamain:GetPropertyChangedSignal("CanvasPosition"):Connect(xynxCloseMenu)
            workareamain:GetPropertyChangedSignal("Visible"):Connect(function()
                if not workareamain.Visible then xynxCloseMenu() end
            end)

            local handle = {}
            function handle:Set(value)
                picks = {}
                if type(value) == "table" then
                    for _, choice in ipairs(value) do picks[tostring(choice)] = true end
                elseif value ~= nil then
                    picks[tostring(value)] = true
                end
                paint()
            end
            function handle:Get() return selectionList() end
            return handle
        end

        function sec:Divider(name)
            local label = xynxRow("TextLabel", "section", 18)
            label.BackgroundTransparency = 1
            label.Font = xynxFontMedium
            label.Text = string.upper(tostring(name or ""))
            label.TextColor3 = xynxDim
            label.TextSize = 9
            label.TextXAlignment = Enum.TextXAlignment.Left
            return label
        end

        function sec:Info(text)
            local label = xynxRow("TextLabel", "info", 64)
            label.BackgroundTransparency = 1
            label.Font = xynxFont
            label.Text = tostring(text or "")
            label.TextColor3 = xynxDim
            label.TextSize = 10
            label.TextWrapped = true
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.TextYAlignment = Enum.TextYAlignment.Top
            return label
        end

        function sec:Live(fn)
            local label = xynxRow("TextLabel", "live", 20)
            label.BackgroundTransparency = 1
            label.Font = xynxFont
            label.Text = "-"
            label.TextColor3 = Color3.fromRGB(106, 106, 110)
            label.TextSize = 10
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.TextXAlignment = Enum.TextXAlignment.Left

            if type(fn) == "function" then
                local list = rawget(_G, "XYNX_LIVE")
                if type(list) ~= "table" then
                    list = {}
                    rawset(_G, "XYNX_LIVE", list)
                end
                list[#list + 1] = { label = label, fn = fn }
            else
                label.Text = tostring(fn)
            end
            return label
        end

        function sec:Button(name, callback)
            local row = xynxRow("TextButton", "button", 24)
            row.Text = tostring(name or "")
            row.Font = xynxFontMedium
            row.TextColor3 = xynxInk
            row.TextSize = 11
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.MouseButton1Click:Connect(function()
                if callback then callback() end
            end)
            return row
        end
