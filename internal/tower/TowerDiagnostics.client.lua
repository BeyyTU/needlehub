-- Standalone LocalScript for StarterPlayerScripts in a Tower test place.
-- Set boolean attribute TowerDiagnostics=true on the Tower HUD ScreenGui
-- in StarterGui. Mark only game-owned HUDs without chat or private text.
-- Published test setup: add Number attributes TestPlaceId and TesterUserId
-- to THIS LocalScript, then publish to the named test place. Use the place
-- ID (not the universe ID) and the tester's numeric Roblox account ID.
-- Studio playtests work without these attributes. This filter controls
-- display only; keep access to the test place restricted in Roblox.
-- Click Tower report, press Ctrl+A then Ctrl+C, and close the preview.
-- Copy before teleporting or leaving; history exists only in this session.
local player = game:GetService("Players").LocalPlayer
if not game:GetService("RunService"):IsStudio() then
    local place = script:GetAttribute("TestPlaceId")
    local tester = script:GetAttribute("TesterUserId")
    if type(place) ~= "number" or place <= 0 or place ~= game.PlaceId then return end
    if type(tester) ~= "number" or tester <= 0 or tester ~= player.UserId then return end
end

local gui = player:WaitForChild("PlayerGui")
local http = game:GetService("HttpService")
local input = game:GetService("UserInputService")
if gui:FindFirstChild("TowerDiagnosticPanel") then return end

local panel = Instance.new("ScreenGui")
panel.Name = "TowerDiagnosticPanel"
panel.ResetOnSpawn = false
panel.DisplayOrder = 10000
panel.Parent = gui

local function button(title, x)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(110, 30)
    b.Position = UDim2.new(1, x, 0, 8)
    b.BackgroundColor3 = Color3.fromRGB(31, 41, 55)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 14
    b.Text = title
    b.Parent = panel
    return b
end
local report = button("Tower report", -234)
local stop = button("Stop", -118)
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.8, 0, 0, 72)
box.Position = UDim2.new(0.1, 0, 0, 46)
box.ClearTextOnFocus = false
box.TextEditable = true -- editable copy only; reopening regenerates it from history
box.ClipsDescendants = true
box.Visible = false
box.Parent = panel

local started = os.clock()
local events, previous = {}, {}
local dropped, lastBeat = 0, -15
local function record(kind, path, value)
    local entry = {s=math.floor((os.clock()-started)*10)/10, kind=kind, path=path, value=value}
    table.insert(events, entry)
    if #events > 120 then
        table.remove(events, 1)
        dropped = dropped + 1
    end
    if kind == "heartbeat" then print("[Tower]", http:JSONEncode(entry)) end
end

local function visit(node, path, state)
    if node:IsA("GuiObject") and not node.Visible then return end
    if node:IsA("TextBox") then return end
    if node:IsA("TextLabel") or node:IsA("TextButton") then
        local text = node.ContentText
        if text ~= "" and node.TextTransparency < 1 then
            state[path] = text
        end
    end
    local counts = {}
    for _, child in ipairs(node:GetChildren()) do
        local name = child.Name
        counts[name] = (counts[name] or 0) + 1
        visit(child, path .. "/" .. name .. "#" .. counts[name], state)
    end
end

local function sample()
    local state, marked, active = {}, 0, 0
    for _, hud in ipairs(gui:GetChildren()) do
        if hud:IsA("ScreenGui") and hud:GetAttribute("TowerDiagnostics") == true then
            marked = marked + 1
            if hud.Enabled then
                active = active + 1
                visit(hud, hud.Name .. "#" .. marked, state)
            end
        end
    end
    for path, value in pairs(state) do
        if previous[path] ~= value then record("shown_or_changed", path, value) end
    end
    for path in pairs(previous) do
        if not state[path] then record("hidden", path) end
    end
    previous = state
    if os.clock() - lastBeat >= 15 then
        lastBeat = os.clock()
        record("heartbeat", nil, {marked=marked, enabled=active})
    end
    report.Text = box.Visible and "Close" or (marked == 0 and "No HUD marked" or "Tower report")
end

local running = true
local function show()
    box.Text = http:JSONEncode({placeId=game.PlaceId, version=game.PlaceVersion,
        capturedAt=os.time(), current=previous, events=events, dropped=dropped})
    box.Visible = true
    report.Text = "Close"
    box:CaptureFocus()
    box.CursorPosition = #box.Text + 1
    box.SelectionStart = 1
end
local keys
local function finish()
    if not running then return end
    running = false
    keys:Disconnect()
    sample()
    record("stop")
    show()
    stop.Text = "Dismiss"
end
report.Activated:Connect(function()
    if box.Visible then
        box:ReleaseFocus()
        box.Visible = false
        report.Text = "Tower report"
    else
        show()
    end
end)
stop.Activated:Connect(function()
    if running then finish() else panel:Destroy() end
end)
keys = input.InputBegan:Connect(function(key, processed)
    if processed and not box:IsFocused() then return end
    if key.KeyCode == Enum.KeyCode.F10 then show()
    elseif key.KeyCode == Enum.KeyCode.F11 then finish() end
end)
panel.Destroying:Connect(function()
    running = false
    keys:Disconnect()
end)
while running do
    sample()
    task.wait(0.5)
end
