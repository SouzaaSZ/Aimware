local function CheckForUpdates()
    print("[SwitzerHook] Checking for updates from GitHub...")
    local script_url = "https://raw.githubusercontent.com/SouzaaSZ/Aimware/refs/heads/main/Lua/%5BHELPER%5D%20SwitzerHook%20.lua"
    local remote_code = http.Get(script_url)

    if remote_code and remote_code ~= "" then
        local current_file = GetScriptName()
        local local_code = file.Read(current_file)

        local safe_remote = remote_code:gsub("\r", "")
        local safe_local = local_code and local_code:gsub("\r", "") or ""

        if safe_local ~= safe_remote then
            file.Write(current_file, remote_code)
            print("[SwitzerHook] Auto-update detected and downloaded!")
            print("[SwitzerHook] Please Unload and Load the script again to apply changes.")
            return true
        end
    end

    print("[SwitzerHook] Script is up to date! Loading SwitzerHook...")
    return false
end

if CheckForUpdates() then
    return
end

-- Constants & Config
local gui_get, gui_set = gui.GetValue, gui.SetValue
local WEAPONS_ALL = {"asniper", "hpistol", "lmg", "pistol", "rifle", "scout", "smg", "shotgun", "sniper", "shared"}
local AIR_FLAGS = {[65664] = true, [65666] = true, [65668] = true, [65670] = true}
local SCOPED_WEAPONS = {
    [9]  = true, -- AWP
    [11] = true, -- G3SG1
    [38] = true, -- SCAR-20
    [40] = true  -- SSG 08
}
local ZEUS_WEAPON_ID = 31

local xview = client.GetConVar("viewmodel_offset_x")
local yview = client.GetConVar("viewmodel_offset_y")
local zview = client.GetConVar("viewmodel_offset_z")

local font_water = draw.CreateFont("Calibri Bold", 12.5)
local font_ind = draw.CreateFont("Calibri Bold", 26)

local uid = cheat.GetUserID()
local user = ({
    [354692] = {name = "Souza", register = "3/04/2021", id = "1", build = "(Beta)", title = "Administrator"}
})[uid] or {name = cheat.GetUserName(), title = "User", register = "N/A", id = uid, build = "Live"}

local CACHE, ui, v = {}, {}, {}
local disconnected = false
local wt_text = ""

-- Helpers
local function Changed(key, val)
    if CACHE[key] == val then return false end
    CACHE[key] = val
    return true
end

local function SetWeapons(list, fmt, val)
    for i = 1, #list do
        pcall(gui_set, fmt:format(list[i]), val)
    end
end

local function DrawInd(sy, idx, clr, text)
    local _, th = draw.GetTextSize(text)
    draw.Color(clr:GetValue())
    draw.TextShadow(26, math.floor(sy - 350 - 38 * idx + (26 - th) * 0.5), text)
    return idx + 1
end

-- Menu
ui.root = gui.Reference("Miscellaneous", "Features")

ui.sep = gui.Text(ui.root, " ")
ui.tabs = gui.Combobox(ui.root, "TABS_SWITZER", "SwitzerHook Menu", "General", "Aimbot/Indicators", "Miscellaneous")

-- General
ui.gen_items = {
    gui.Text(ui.root, " "),
    gui.Text(ui.root, ("Welcome Back: %s (%s)"):format(user.name, user.title)),
    gui.Text(ui.root, " "),
    gui.Text(ui.root, ("Joined: %s | Update: 11/29/2026"):format(user.register)),
    gui.Text(ui.root, " "),
    gui.Text(ui.root, "Support: Discord.gg/AV4SNyx54y")
}

-- Aimbot/Indicators
v.anti_vac = gui.Checkbox(ui.root, "check_antispread_state", "Safe No Spread", false)
v.anti_vac:SetDescription("Prevent VAC Detect, have fun.")

v.zeus_rbot = gui.Checkbox(ui.root, "zeus_rbot_toggle", "Rage on Zeus", false)
v.zeus_rbot:SetDescription("Enable Rage Bot only with Knife and Zeus.")

v.aw = gui.Checkbox(ui.root, "ap_toggler", "Through Wall", false)
v.aw:SetDescription("Shoot enemies through walls (Legit & Trigger).")

v.smk = gui.Checkbox(ui.root, "smk_toggler", "Through Smoke", false)
v.smk:SetDescription("Target enemies even through smoke.")

v.reactiontime = gui.Slider(ui.root, "DLY_TGR_SLIDER", "Trigger Reaction Time", 0, 0, 500, 5)
v.reactiontime:SetDescription("Delay before the triggerbot fires (ms).")

v.ind_box = gui.Multibox(ui.root, "Indicators")
v.ind_box:SetDescription("Pick which active features show on your screen.")
v.ind_reactiontime = gui.Checkbox(v.ind_box, "deft_dly_trg", "Trigger Reaction Time", false)
v.ind_reactiontime_c = gui.ColorPicker(v.ind_reactiontime, "deft_dly_trg_clr", "Color", 255, 255, 255, 255)
v.ind_smk = gui.Checkbox(v.ind_box, "deft_smk", "Through Smoke", false)
v.ind_smk_c = gui.ColorPicker(v.ind_smk, "deft_smk_clr", "Color", 255, 255, 255, 255)
v.ind_aw = gui.Checkbox(v.ind_box, "deft_ap", "Through Wall", false)
v.ind_aw_c = gui.ColorPicker(v.ind_aw, "deft_ap_clr", "Color", 150, 200, 60, 255)

-- Miscellaneous
v.auto_dc = gui.Checkbox(ui.root, "check_disconnect", "Auto Disconnect", false)
v.auto_dc:SetDescription("Leave the match automatically once it ends.")

v.mark_dev = gui.Checkbox(ui.root, "mark_switzer_dev", "Watermark", true)
v.mark_dev:SetDescription("Display the SwitzerHook watermark on your HUD.")

v.wt_mode = gui.Combobox(ui.root, "water_mode_sw", "Watermark Style", "Old", "Modern")
v.wt_mode:SetDescription("Switch between classic and modern watermark styles.")

v.wt_pos = gui.Combobox(ui.root, "mark_switzer", "Watermark Position", "Left", "Right")
v.wt_pos:SetDescription("Choose which corner to place the watermark.")
v.wt_clr = gui.ColorPicker(v.wt_pos, "COLOR_SWT", "Watermark Color", 155, 155, 155, 255)
v.wt_bg = gui.ColorPicker(v.wt_pos, "COLOR_SWTBG", "Watermark BG Color", 45, 45, 55, 255)

v.wt_opt = gui.Multibox(ui.root, "Watermark Info")
v.wt_opt:SetDescription("Choose what details appear on the watermark.")
v.wt_uid = gui.Checkbox(v.wt_opt, "mark_switzer_uid", "Uid", true)
v.wt_build = gui.Checkbox(v.wt_opt, "mark_switzer_build", "Build", true)

v.view = gui.Checkbox(ui.root, "VIEW_CUSTOM", "Custom Viewmodel", false)
v.view:SetDescription("Override your weapon position on screen.")

v.vx = gui.Slider(ui.root, "VIEWX_SLIDER", "Viewmodel Offset X", xview, -2, 2.5, 0.1)
v.vx:SetDescription("Move weapon left or right.")

v.vy = gui.Slider(ui.root, "VIEWY_SLIDER", "Viewmodel Offset Y", yview, -2, 2, 0.1)
v.vy:SetDescription("Move weapon forward or backward.")

v.vz = gui.Slider(ui.root, "VIEWZ_SLIDER", "Viewmodel Offset Z", zview, -2, 2, 0.1)
v.vz:SetDescription("Move weapon up or down.")

local is_admin = user.title == "Administrator"
if not is_admin then
    v.mark_dev:SetValue(true)
end

-- Event Listeners
client.AllowListener("cs_win_panel_match")
client.AllowListener("round_announce_match_start")
client.AllowListener("game_newmap")

-- Callbacks
callbacks.Register("FireGameEvent", "Switzer_AutoDisconnect", function(event)
    if not event then return end
    local name = event:GetName()

    if name == "round_announce_match_start" or name == "game_newmap" then
        disconnected = false
        return
    end

    if name == "cs_win_panel_match" and not disconnected and v.auto_dc:GetValue() then
        disconnected = true
        client.Command("disconnect", true)
    end
end)

callbacks.Register("Draw", "Switzer_Draw", function()
    local tab, dev, view = ui.tabs:GetValue(), v.mark_dev:GetValue(), v.view:GetValue()
    if Changed("menu", tab * 4 + (dev and 2 or 0) + (view and 1 or 0)) then
        local is_gen, is_aim, is_misc = tab == 0, tab == 1, tab == 2

        for i = 1, #ui.gen_items do
            ui.gen_items[i]:SetInvisible(not is_gen)
        end

        v.anti_vac:SetInvisible(not is_aim)
        v.zeus_rbot:SetInvisible(not is_aim)
        v.aw:SetInvisible(not is_aim)
        v.smk:SetInvisible(not is_aim)
        v.reactiontime:SetInvisible(not is_aim)
        v.ind_box:SetInvisible(not is_aim)

        v.auto_dc:SetInvisible(not is_misc)
        v.mark_dev:SetInvisible(not is_misc or not is_admin)
        v.wt_mode:SetInvisible(not is_misc or not dev)
        v.wt_pos:SetInvisible(not is_misc or not dev)
        v.wt_opt:SetInvisible(not is_misc or not dev)

        v.view:SetInvisible(not is_misc)
        v.vx:SetInvisible(not is_misc or not view)
        v.vy:SetInvisible(not is_misc or not view)
        v.vz:SetInvisible(not is_misc or not view)
    end

    local sx, sy = draw.GetScreenSize()

    if dev then
        local show_uid, show_build = v.wt_uid:GetValue(), v.wt_build:GetValue()
        if Changed("wt_txt", (show_uid and 2 or 0) + (show_build and 1 or 0)) then
            wt_text = "SwitzerHook | " .. user.name
                .. (show_uid and (" | Uid: " .. user.id) or "")
                .. (show_build and (" | " .. user.build) or "")
        end

        local modern = v.wt_mode:GetValue() == 1
        draw.SetFont(font_water)
        local w, h = draw.GetTextSize(wt_text)
        local wp, hp = modern and 20 or 10, modern and 15 or 10
        local x = v.wt_pos:GetValue() == 0 and 0 or (sx - wp - w - (modern and 3 or 12))
        local y = sy * (modern and 0.0050 or 0.0130)
        local rl, rr = x + (modern and 13 or 7), x + wp + w + (modern and 0 or 5)

        draw.Color(v.wt_bg:GetValue())
        draw.FilledRect(rl, y, rr, y - 5 + h + hp + (modern and 0 or 7))
        draw.Color(255, 255, 255, 255)
        draw.Text(x + wp * 0.5 + 6, y + hp * 0.5 - (modern and 3 or 1), wt_text)
        draw.Color(v.wt_clr:GetValue())
        draw.FilledRect(rl, y, rr, y + (modern and 1 or -4))
    end

    local lp = entities.GetLocalPlayer()
    if not lp or not lp:IsAlive() or not gui_get("lbot.master") then return end

    local idx = 0
    draw.SetFont(font_ind)
    if v.ind_aw:GetValue() and v.aw:GetValue() then idx = DrawInd(sy, idx, v.ind_aw_c, "AW") end
    if v.ind_reactiontime:GetValue() then idx = DrawInd(sy, idx, v.ind_reactiontime_c, v.reactiontime:GetValue() .. "ms") end
    if v.ind_smk:GetValue() and v.smk:GetValue() then idx = DrawInd(sy, idx, v.ind_smk_c, "TS") end
end)

callbacks.Register("CreateMove", "Switzer_CreateMove", function()
    local lp = entities.GetLocalPlayer()
    if not lp then return end

    local custom = v.view:GetValue()
    if Changed("vx", custom and v.vx:GetValue() or xview) then client.SetConVar("viewmodel_offset_x", CACHE.vx, true) end
    if Changed("vy", custom and v.vy:GetValue() or yview) then client.SetConVar("viewmodel_offset_y", CACHE.vy, true) end
    if Changed("vz", custom and v.vz:GetValue() or zview) then client.SetConVar("viewmodel_offset_z", CACHE.vz, true) end

    local alive = lp:IsAlive()
    local wid = alive and lp:GetWeaponID() or nil

    -- Ragebot (only when rbot.master is ON)
    if gui_get("rbot.master") and v.zeus_rbot:GetValue() then
        local rbot_state = alive and (wid == ZEUS_WEAPON_ID)
        if Changed("rbot_enable", rbot_state) then
            pcall(gui_set, "rbot.enable", rbot_state)
        end
    else
        CACHE.rbot_enable = nil
    end

    -- Legitbot (only when lbot.master is ON)
    if not alive or not gui_get("lbot.master") then
        CACHE.antispread = nil
        return
    end

    if not v.anti_vac:GetValue() then
        CACHE.antispread = nil
    else
        local in_air = AIR_FLAGS[lp:GetFieldInt("m_fFlags")] == true
        local unscoped_sniper = (wid ~= nil and SCOPED_WEAPONS[wid] == true) and (lp:GetFieldInt("m_bIsScoped") ~= 1)
        local mode = (in_air or unscoped_sniper) and 0 or 1

        if Changed("antispread", mode) then
            SetWeapons(WEAPONS_ALL, "lbot.trg.weapon.%s.antispreadtype", mode)
        end
    end

    if Changed("aw", v.aw:GetValue()) then
        local val = CACHE.aw and 1 or 0
        SetWeapons(WEAPONS_ALL, "lbot.weapon.vis.%s.autowall", val)
        SetWeapons(WEAPONS_ALL, "lbot.trg.vis.%s.autowall", val)
    end

    if Changed("smk", v.smk:GetValue()) then
        local val = CACHE.smk and 1 or 0
        SetWeapons(WEAPONS_ALL, "lbot.weapon.vis.%s.smoke", val)
        SetWeapons(WEAPONS_ALL, "lbot.trg.vis.%s.smoke", val)
    end

    if Changed("reactiontime", v.reactiontime:GetValue()) then
        SetWeapons(WEAPONS_ALL, "lbot.trg.weapon.%s.reactiontime", CACHE.reactiontime)
    end
end)

callbacks.Register("Unload", "Switzer_Unload", function()
    client.SetConVar("viewmodel_offset_x", xview, true)
    client.SetConVar("viewmodel_offset_y", yview, true)
    client.SetConVar("viewmodel_offset_z", zview, true)
    if gui_get("rbot.master") then
        pcall(gui_set, "rbot.enable", false)
    end
end)
