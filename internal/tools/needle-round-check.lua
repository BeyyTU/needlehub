-- Passive round observer. Run once in the live client before a hand-in.
-- Click normally when ready. Only click timing during ownership is recorded.
-- No simulated inputs, network calls, position changes or persistent storage.
local player = game:GetService("Players").LocalPlayer
local input = game:GetService("UserInputService")
local started = os.clock()
local last, owned, clickAt, lostAt = nil, false, nil, nil
local connections = {}
local function report(label)
    print(("[NeedleCheck +%.2fs] %s"):format(os.clock()-started, label))
end
local function resultsVisible()
    local gui = player:FindFirstChildOfClass("PlayerGui")
    local ending = gui and gui:FindFirstChild("NeedleEndingUI")
    local node = ending and ending:FindFirstChild("ReturnToLobby", true)
    if not node or not node:IsA("GuiObject") then return false end
    while node and node ~= gui do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("ScreenGui") and not node.Enabled then return false end
        node = node.Parent
    end
    return node == gui
end
local function sample(initial)
    local current = player:GetAttribute("NeedleOwned")
    local completed = player:GetAttribute("NeedleRoundComplete")
    local results = resultsVisible()
    if current == true and not owned then
        owned, lostAt, clickAt = true, nil, nil
    elseif owned and current ~= true then
        owned, lostAt = false, os.clock()
    end
    local status = ("owned=%s roundComplete=%s resultsVisible=%s"):format(
        tostring(current), tostring(completed), tostring(results))
    if status ~= last then
        last = status
        report(status)
    end
    if completed == true or results then
        if not initial and (owned or lostAt) then
            report("Round completion observed" .. (clickAt and
                (" %.2fs after last click/tap"):format(os.clock()-clickAt) or
                " without a recorded click/tap"))
        else
            report("Round already ending or pickup not observed. Repeat in a fresh round.")
        end
        return true
    end
    if lostAt and os.clock()-lostAt >= 10 then
        report("Ownership cleared. No completion observed within 10s.")
        return true
    end
    return false
end
local function run()
    report("Watching for up to 120s. Click timing alone does not establish success.")
    if sample(true) then return end
    connections[1] = input.InputBegan:Connect(function(event)
        if not owned then return end
        if event.UserInputType == Enum.UserInputType.MouseButton1 or
            event.UserInputType == Enum.UserInputType.Touch then
            clickAt = os.clock()
            report("Click/tap while holding needle")
        end
    end)
    while os.clock()-started < 120 do
        task.wait(0.1)
        if sample() then return end
    end
    report("Timed out without observed completion.")
end
local ok, err = pcall(run)
for _, connection in ipairs(connections) do connection:Disconnect() end
if not ok then warn("[NeedleCheck] "..tostring(err)) end
