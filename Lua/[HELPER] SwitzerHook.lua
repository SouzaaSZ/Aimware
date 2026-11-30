local function CheckForUpdates()
    print("[SwitzerHook] Checking for updates from GitHub...")
    local script_url =
        "https://raw.githubusercontent.com/SouzaaSZ/Aimware/refs/heads/main/Lua/%5BHELPER%5D%20SwitzerHook.lua"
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

local math_floor, math_min, math_ceil = math.floor, math.min, math.ceil
local tostring, tonumber, type, pcall = tostring, tonumber, type, pcall
local gui_get, gui_set = gui.GetValue, gui.SetValue
local draw_Color, draw_FilledRect, draw_RoundedRectFill = draw.Color, draw.FilledRect, draw.RoundedRectFill
local draw_Triangle, draw_FilledCircle, draw_OutlinedCircle = draw.Triangle, draw.FilledCircle, draw.OutlinedCircle
local draw_Line, draw_Text, draw_TextShadow = draw.Line, draw.Text, draw.TextShadow
local draw_SetFont, draw_GetTextSize, draw_GetScreenSize = draw.SetFont, draw.GetTextSize, draw.GetScreenSize
local ent_GetLocalPlayer, ent_GetLocalPawn, ent_GetByIndex = entities.GetLocalPlayer, entities.GetLocalPawn,
    entities.GetByIndex
local globals_RealTime, client_SetConVar = globals.RealTime, client.SetConVar
local band = (bit and bit.band) or (bit32 and bit32.band)

local WEAPONS_ALL = {"asniper", "hpistol", "lmg", "pistol", "rifle", "scout", "smg", "shotgun", "sniper", "shared"}
local AIR_FLAGS = {
    [65664] = true,
    [65666] = true,
    [65668] = true,
    [65670] = true
}
local SCOPED_WEAPONS = {
    [9] = true,
    [11] = true,
    [38] = true,
    [40] = true
}
local WEAPON_GROUPS = {
    [1] = "hpistol",
    [64] = "hpistol",
    [2] = "pistol",
    [3] = "pistol",
    [4] = "pistol",
    [30] = "pistol",
    [32] = "pistol",
    [36] = "pistol",
    [61] = "pistol",
    [63] = "pistol",
    [17] = "smg",
    [19] = "smg",
    [23] = "smg",
    [24] = "smg",
    [26] = "smg",
    [33] = "smg",
    [34] = "smg",
    [7] = "rifle",
    [8] = "rifle",
    [10] = "rifle",
    [13] = "rifle",
    [16] = "rifle",
    [39] = "rifle",
    [60] = "rifle",
    [25] = "shotgun",
    [27] = "shotgun",
    [29] = "shotgun",
    [35] = "shotgun",
    [14] = "lmg",
    [28] = "lmg",
    [40] = "scout",
    [9] = "sniper",
    [11] = "asniper",
    [38] = "asniper"
}
local ZEUS_WEAPON_ID = 31
local IND_X, IND_H, IND_STEP = 12, 26, 34

local KEYS_ANTISPREAD, KEYS_ANTISPREAD_MAP = {}, {}
local KEYS_AUTOWALL, KEYS_SMOKE, KEYS_REACTION = {}, {}, {}
local KEYS_MINDMG, MINDMG_RESOLVED = {}, {}

for i = 1, #WEAPONS_ALL do
    local w = WEAPONS_ALL[i]
    local as_key = "lbot.trg.weapon." .. w .. ".antispreadtype"
    KEYS_ANTISPREAD[i] = as_key
    KEYS_ANTISPREAD_MAP[w] = as_key
    KEYS_REACTION[i] = "lbot.trg.weapon." .. w .. ".reactiontime"
    KEYS_AUTOWALL[#KEYS_AUTOWALL + 1] = "lbot.weapon.vis." .. w .. ".autowall"
    KEYS_AUTOWALL[#KEYS_AUTOWALL + 1] = "lbot.trg.vis." .. w .. ".autowall"
    KEYS_SMOKE[#KEYS_SMOKE + 1] = "lbot.weapon.vis." .. w .. ".smoke"
    KEYS_SMOKE[#KEYS_SMOKE + 1] = "lbot.trg.vis." .. w .. ".smoke"
    KEYS_MINDMG[w] = w == "shared" and {"lbot.trg.hitbox.shared.mindamage", "lbot.trg.hitbox.shared.mindmg"} or
                         {"lbot.trg.hitbox." .. w .. ".mindamage", "lbot.trg.hitbox." .. w .. ".mindmg",
                          "lbot.trg.hitbox.shared.mindamage", "lbot.trg.hitbox.shared.mindmg"}
end

local xview = client.GetConVar("viewmodel_offset_x")
local yview = client.GetConVar("viewmodel_offset_y")
local zview = client.GetConVar("viewmodel_offset_z")

local font_water_old = draw.CreateFont("Calibri Bold", 12.5)
local font_water_mod = draw.CreateFont("Segoe UI", 14, 500)
local font_water_mod_sm = draw.CreateFont("Segoe UI", 10, 500)
local font_ind = draw.CreateFont("Calibri Bold", 18)
local font_ind_dial = draw.CreateFont("Calibri Bold", 9)

local uid = cheat.GetUserID()
local user = ({
    [354692] = {
        name = "Souza",
        register = "3/04/2021",
        id = "1",
        build = "(Beta)",
        title = "Administrator"
    }
})[uid] or {
    name = cheat.GetUserName(),
    title = "User",
    register = "N/A",
    id = uid,
    build = "Live"
}

local USER_NAME = tostring(user.name)
local USER_ID = tostring(user.id)
local USER_BUILD = tostring(user.build):gsub("[%(%)]", "")
local is_admin = user.title == "Administrator"

local CACHE, ui, v = {}, {}, {}
local disconnected = false
local kd = {
    expire = 0.0,
    paused = false,
    orig_autofire = nil
}
local wt = {
    text = "",
    old_w = 0,
    old_h = 0,
    mod_init = false
}
local IND_METRICS = {}
local ind_bg_r, ind_bg_g, ind_bg_b, ind_bg_a = 28, 28, 28, 115
local kd_dial_sec, kd_dial_txt, kd_dial_ox, kd_dial_oy = 0, "", 0, 0

local function Changed(key, val)
    if CACHE[key] == val then
        return false
    end
    CACHE[key] = val
    return true
end

local function SetKeys(list, val)
    for i = 1, #list do
        pcall(gui_set, list[i], val)
    end
end

local function HandleToIndex(handle)
    local u = handle < 0 and (handle + 4294967296) or handle
    return band and band(u, 0x7FFF) or (u % 32768)
end

local function RestoreKillDelay()
    if not kd.paused then
        return
    end
    if kd.orig_autofire ~= nil then
        pcall(gui_set, "lbot.trg.autofire", kd.orig_autofire)
    end
    kd.paused, kd.orig_autofire = false, nil
end

local function DrawCleanText(x, y, r, g, b, a, text)
    draw_Color(0, 0, 0, math_floor(a * 0.85))
    draw_Text(x + 1, y + 1, text)
    draw_Color(r, g, b, a)
    draw_Text(x, y, text)
end

local function DrawFeatheredBar(x, y, w, h, a)
    if a <= 0 then
        return
    end
    local fade = math_min(34, math_floor(w * 0.28))
    local y1, y2, y3 = y + 1, y + 2, y + 3
    local yb1, yb2, yb3 = y + h - 1, y + h - 2, y + h - 3
    local yh = y + h

    for i = 0, fade - 1, 2 do
        local sw = math_min(2, fade - i)
        local t = (i + sw * 0.5) / fade
        local sa = math_floor(a * t * t * (3 - 2 * t))
        if sa > 0 then
            local lx1, lx2 = x + i, x + i + sw
            local rx1, rx2 = x + w - i - sw, x + w - i

            draw_Color(10, 10, 10, math_floor(sa * 0.22))
            draw_FilledRect(lx1, y, lx2, y1)
            draw_FilledRect(lx1, yb1, lx2, yh)
            draw_FilledRect(rx1, y, rx2, y1)
            draw_FilledRect(rx1, yb1, rx2, yh)

            draw_Color(10, 10, 10, math_floor(sa * 0.55))
            draw_FilledRect(lx1, y1, lx2, y2)
            draw_FilledRect(lx1, yb2, lx2, yb1)
            draw_FilledRect(rx1, y1, rx2, y2)
            draw_FilledRect(rx1, yb2, rx2, yb1)

            draw_Color(10, 10, 10, math_floor(sa * 0.85))
            draw_FilledRect(lx1, y2, lx2, y3)
            draw_FilledRect(lx1, yb3, lx2, yb2)
            draw_FilledRect(rx1, y2, rx2, y3)
            draw_FilledRect(rx1, yb3, rx2, yb2)

            draw_Color(10, 10, 10, sa)
            draw_FilledRect(lx1, y3, lx2, yb3)
            draw_FilledRect(rx1, y3, rx2, yb3)
        end
    end

    local cx1, cx2 = x + fade, x + w - fade
    draw_Color(10, 10, 10, math_floor(a * 0.22))
    draw_FilledRect(cx1, y, cx2, y1)
    draw_FilledRect(cx1, yb1, cx2, yh)

    draw_Color(10, 10, 10, math_floor(a * 0.55))
    draw_FilledRect(cx1, y1, cx2, y2)
    draw_FilledRect(cx1, yb2, cx2, yb1)

    draw_Color(10, 10, 10, math_floor(a * 0.85))
    draw_FilledRect(cx1, y2, cx2, y3)
    draw_FilledRect(cx1, yb3, cx2, yb2)

    draw_Color(10, 10, 10, a)
    draw_FilledRect(cx1, y3, cx2, yb3)
end

local function DrawWatermark(sx, sy)
    local show_uid, show_build = v.wt_uid:GetValue(), v.wt_build:GetValue()
    local is_right = v.wt_pos:GetValue() == 1

    if v.wt_mode:GetValue() == 0 then
        draw_SetFont(font_water_old)
        if Changed("wt_old", (show_uid and 2 or 0) + (show_build and 1 or 0)) then
            wt.text = "SwitzerHook | " .. USER_NAME .. (show_uid and (" | Uid: " .. USER_ID) or "") ..
                          (show_build and (" | " .. user.build) or "")
            wt.old_w, wt.old_h = draw_GetTextSize(wt.text)
        end

        local x = is_right and (sx - wt.old_w - 22) or 0
        local y = sy * 0.0130
        local rl, rr = x + 7, x + wt.old_w + 15

        draw_Color(v.wt_bg:GetValue())
        draw_FilledRect(rl, y, rr, y + wt.old_h + 12)
        draw_Color(255, 255, 255, 255)
        draw_Text(x + 11, y + 4, wt.text)
        draw_Color(v.wt_clr:GetValue())
        draw_FilledRect(rl, y, rr, y - 4)
        return
    end

    draw_SetFont(font_water_mod)
    if not wt.mod_init then
        wt.w1, wt.th = draw_GetTextSize("Switzer")
        wt.brand_w = wt.w1 + draw_GetTextSize("Hook")
        wt.name_w = draw_GetTextSize(USER_NAME)
        wt.uid_vw = draw_GetTextSize(USER_ID)
        wt.build_w = draw_GetTextSize(USER_BUILD)
        draw_SetFont(font_water_mod_sm)
        wt.uid_lw, wt.uid_lh = draw_GetTextSize("UID")
        draw_SetFont(font_water_mod)
        wt.uid_w = wt.uid_vw + 2 + wt.uid_lw
        wt.bar_h = wt.th + 10
        wt.ty_off = math_floor((wt.bar_h - wt.th) * 0.5)
        wt.uid_ly_off = (wt.th - wt.uid_lh) - 1
        wt.mod_init = true
    end

    local ar, ag, ab, aa = v.wt_clr:GetValue()
    local _, _, _, ba = v.wt_bg:GetValue()
    local gap = 10
    local content_w = wt.brand_w + gap + wt.name_w + (show_uid and (gap + wt.uid_w) or 0) +
                          (show_build and (gap + wt.build_w) or 0)

    local total_w = content_w + 72
    local x = is_right and (sx - total_w - 8) or 8
    local y = 8

    DrawFeatheredBar(x, y, total_w, wt.bar_h, math_floor(ba * 0.64))

    local cx = x + 36
    local ty = y + wt.ty_off

    DrawCleanText(cx, ty, 222, 222, 222, 250, "Switzer")
    DrawCleanText(cx + wt.w1, ty, ar, ag, ab, aa, "Hook")
    cx = cx + wt.brand_w + gap

    DrawCleanText(cx, ty, 222, 222, 222, 250, USER_NAME)
    cx = cx + wt.name_w

    if show_uid then
        cx = cx + gap
        DrawCleanText(cx, ty, ar, ag, ab, aa, USER_ID)
        draw_SetFont(font_water_mod_sm)
        DrawCleanText(cx + wt.uid_vw + 2, ty + wt.uid_ly_off, 215, 215, 215, 240, "UID")
        draw_SetFont(font_water_mod)
        cx = cx + wt.uid_w
    end

    if show_build then
        DrawCleanText(cx + gap, ty, 222, 222, 222, 250, USER_BUILD)
    end
end

local function BeginInd(sy, idx, text)
    local m = IND_METRICS[text]
    if not m then
        local tw, th = draw_GetTextSize(text)
        m = {tw, math_floor((IND_H - th) * 0.5)}
        IND_METRICS[text] = m
    end

    local y = sy - 470 - IND_STEP * idx
    if ind_bg_a > 0 then
        draw_Color(ind_bg_r, ind_bg_g, ind_bg_b, ind_bg_a)
        draw_RoundedRectFill(IND_X - 4, y - 2, IND_X + 28 + m[1] + 6, y + IND_H + 2, 4)
    end
    return y, y + m[2]
end

local function IsValidAntiSpread(val)
    return val ~= nil and val ~= 0 and val ~= "Off" and val ~= false
end

local function GetAntiSpreadMode(rbot_on, lbot_on, grp)
    if rbot_on then
        local ok, rval = pcall(gui_get, "rbot.antispread")
        if ok and IsValidAntiSpread(rval) then
            if rval == 2 or (type(rval) == "string" and rval:lower():find("seed", 1, true) ~= nil) then
                return "seed"
            end
            return "nospread"
        end
    end

    if lbot_on then
        local ok, lval = pcall(gui_get, KEYS_ANTISPREAD_MAP[grp] or KEYS_ANTISPREAD_MAP.shared)
        if (not ok or lval == nil) and grp ~= "shared" then
            ok, lval = pcall(gui_get, KEYS_ANTISPREAD_MAP.shared)
        end
        if ok and IsValidAntiSpread(lval) then
            if lval == 1 or (type(lval) == "string" and lval:lower():find("seed", 1, true) ~= nil) then
                return "seed"
            end
            return "nospread"
        end
    end

    return nil
end

local function IsLethalActive(grp)
    local key = MINDMG_RESOLVED[grp]
    if key then
        local ok, val = pcall(gui_get, key)
        if ok and val ~= nil then
            local num = tonumber(val)
            return num ~= nil and num >= 100
        end
    end

    local list = KEYS_MINDMG[grp] or KEYS_MINDMG.shared
    for i = 1, #list do
        local k = list[i]
        local ok, val = pcall(gui_get, k)
        if ok and val ~= nil then
            MINDMG_RESOLVED[grp] = k
            local num = tonumber(val)
            return num ~= nil and num >= 100
        end
    end
    return false
end

local function DrawSecureMode(sy, idx, mode)
    local r, g, b = 245, 45, 35
    if mode == "Strict" or mode == 0 then
        r, g, b = 60, 215, 95
    elseif mode == "On" or mode == 1 then
        r, g, b = 245, 165, 25
    end

    local y, ty = BeginInd(sy, idx, "SM")
    local tx, ttop = IND_X + 11, y + 4

    draw_Color(r, g, b, 255)
    draw_Triangle(tx, ttop, tx - 10, ttop + 18, tx + 10, ttop + 18)

    draw_Color(18, 18, 18, 255)
    draw_FilledRect(tx - 1, ttop + 6, tx + 1, ttop + 13)
    draw_FilledRect(tx - 1, ttop + 15, tx + 1, ttop + 17)

    draw_Color(r, g, b, 255)
    draw_TextShadow(IND_X + 28, ty, "SM")
    return idx + 1
end

local function DrawNoSpread(sy, idx, mode)
    local is_seed = mode == "seed"
    local r, g, b = 245, 130, 30
    if is_seed then
        r, g, b = 170, 215, 45
    end

    local y, ty = BeginInd(sy, idx, "NS")
    local ix, iy = IND_X + 2, y + 3

    draw_Color(r, g, b, 255)
    if not is_seed then
        draw_Triangle(ix, iy + 1, ix + 8, iy + 5, ix + 5, iy + 7)
        draw_Triangle(ix + 1, iy + 4, ix + 7, iy + 7, ix + 4, iy + 9)
        draw_Triangle(ix + 3, iy + 7, ix + 7, iy + 9, ix + 5, iy + 10)
    end

    draw_Triangle(ix + 6, iy + 9, ix + 9, iy + 12, ix + 13, iy + 2)
    draw_Triangle(ix + 9, iy + 12, ix + 16, iy + 5, ix + 13, iy + 2)
    draw_Triangle(ix + 13, iy + 2, ix + 16, iy + 5, ix + 17, iy + 1)

    draw_FilledRect(ix + 6, iy + 14, ix + 16, iy + 18)
    draw_Triangle(ix + 6, iy + 14, ix + 6, iy + 18, ix + 1, iy + 16)

    draw_TextShadow(IND_X + 28, ty, "NS")
    return idx + 1
end

local function DrawLethal(sy, idx, clr)
    local r, g, b, a = clr:GetValue()
    local y, ty = BeginInd(sy, idx, "Lethal")
    local cx, cy = IND_X + 11, y + 13

    draw_Color(r, g, b, a)
    draw_Triangle(cx - 8, cy - 6, cx - 9, cy - 4, cx + 8, cy + 6)
    draw_Triangle(cx - 8, cy - 6, cx + 8, cy + 6, cx + 9, cy + 4)
    draw_Triangle(cx - 9, cy + 4, cx - 8, cy + 6, cx + 9, cy - 4)
    draw_Triangle(cx - 8, cy + 6, cx + 9, cy - 4, cx + 8, cy - 6)

    draw_FilledCircle(cx - 8, cy - 6, 2)
    draw_FilledCircle(cx - 9, cy - 4, 2)
    draw_FilledCircle(cx + 8, cy - 6, 2)
    draw_FilledCircle(cx + 9, cy - 4, 2)
    draw_FilledCircle(cx - 8, cy + 6, 2)
    draw_FilledCircle(cx - 9, cy + 4, 2)
    draw_FilledCircle(cx + 8, cy + 6, 2)
    draw_FilledCircle(cx + 9, cy + 4, 2)

    draw_FilledCircle(cx - 1, cy - 1, 5)
    draw_FilledCircle(cx + 1, cy - 1, 5)
    draw_RoundedRectFill(cx - 3, cy + 2, cx + 3, cy + 7, 2)

    draw_Color(18, 18, 18, 240)
    draw_FilledCircle(cx - 3, cy, 2)
    draw_FilledCircle(cx + 3, cy, 2)
    draw_Triangle(cx, cy + 2, cx - 2, cy + 4, cx + 2, cy + 4)

    draw_Color(r, g, b, a)
    draw_TextShadow(IND_X + 28, ty, "Lethal")
    return idx + 1
end

local function DrawThroughWall(sy, idx, clr)
    local r, g, b, a = clr:GetValue()
    local y, ty = BeginInd(sy, idx, "AW")
    local ix, iy = IND_X, y + 2

    draw_Color(r, g, b, a)
    draw_Triangle(ix + 1, iy + 3, ix + 9, iy, ix + 9, iy + 22)
    draw_Triangle(ix + 1, iy + 3, ix + 9, iy + 22, ix + 1, iy + 19)

    draw_Color(15, 15, 15, 240)
    draw_FilledCircle(ix + 5, iy + 7, 2)
    draw_FilledCircle(ix + 5, iy + 9, 2)

    draw_Color(r, g, b, a)
    draw_FilledRect(ix + 11, iy + 6, ix + 17, iy + 10)
    draw_Triangle(ix + 17, iy + 6, ix + 17, iy + 10, ix + 20, iy + 8)
    draw_Line(ix + 18, iy + 4, ix + 19, iy + 2)
    draw_Line(ix + 20, iy + 5, ix + 22, iy + 3)
    draw_Line(ix + 21, iy + 8, ix + 24, iy + 8)
    draw_Line(ix + 20, iy + 11, ix + 22, iy + 13)
    draw_Line(ix + 18, iy + 12, ix + 19, iy + 14)

    draw_TextShadow(IND_X + 28, ty, "AW")
    return idx + 1
end

local function DrawThroughSmoke(sy, idx, clr)
    local r, g, b, a = clr:GetValue()
    local y, ty = BeginInd(sy, idx, "TS")
    local ix, iy = IND_X, y + 2

    draw_Color(r, g, b, a)
    draw_FilledCircle(ix + 8, iy + 8, 5)
    draw_FilledCircle(ix + 11, iy + 9, 4)
    draw_FilledCircle(ix + 5, iy + 12, 4)
    draw_FilledCircle(ix + 4, iy + 15, 4)
    draw_FilledCircle(ix + 9, iy + 15, 4)
    draw_FilledCircle(ix + 13, iy + 15, 4)
    draw_FilledRect(ix + 4, iy + 11, ix + 13, iy + 19)

    draw_Color(22, 22, 22, 210)
    draw_Line(ix + 4, iy + 16, ix + 6, iy + 14)
    draw_Line(ix + 6, iy + 14, ix + 8, iy + 15)
    draw_Line(ix + 8, iy + 15, ix + 10, iy + 12)
    draw_Line(ix + 10, iy + 12, ix + 12, iy + 13)
    draw_Line(ix + 4, iy + 17, ix + 6, iy + 15)
    draw_Line(ix + 6, iy + 15, ix + 8, iy + 16)
    draw_Line(ix + 8, iy + 16, ix + 10, iy + 13)
    draw_Line(ix + 10, iy + 13, ix + 12, iy + 14)

    draw_FilledRect(ix + 11, iy + 6, ix + 15, iy + 10)

    draw_Color(r, g, b, a)
    draw_FilledRect(ix + 11, iy + 7, ix + 19, iy + 9)
    draw_Line(ix + 20, iy + 7, ix + 18, iy + 4)
    draw_Line(ix + 21, iy + 7, ix + 23, iy + 4)
    draw_Line(ix + 21, iy + 8, ix + 24, iy + 8)
    draw_Line(ix + 21, iy + 9, ix + 23, iy + 12)
    draw_Line(ix + 20, iy + 9, ix + 18, iy + 12)

    draw_TextShadow(IND_X + 28, ty, "TS")
    return idx + 1
end

local function DrawDelayBetweenKill(sy, idx, clr, left)
    local r, g, b, a = clr:GetValue()
    local y, ty = BeginInd(sy, idx, "DS")
    local cx, cy = IND_X + 10, y + 15

    draw_Color(r, g, b, a)
    draw_FilledRect(cx - 3, y + 3, cx + 4, y + 5)
    draw_FilledRect(cx - 1, y + 5, cx + 2, y + 8)
    draw_Triangle(cx - 7, cy - 4, cx - 5, cy - 6, cx - 7, cy - 8)
    draw_Triangle(cx - 7, cy - 4, cx - 7, cy - 8, cx - 9, cy - 6)
    draw_Triangle(cx + 7, cy - 4, cx + 5, cy - 6, cx + 7, cy - 8)
    draw_Triangle(cx + 7, cy - 4, cx + 7, cy - 8, cx + 9, cy - 6)
    draw_OutlinedCircle(cx, cy, 8)
    draw_OutlinedCircle(cx, cy, 7)

    draw_Color(r, g, b, math_floor(a * 0.35))
    draw_FilledCircle(cx, cy, 5)

    draw_Color(r, g, b, a)
    if left > 0 then
        local sec = math_ceil(left)
        if sec ~= kd_dial_sec then
            kd_dial_sec = sec
            kd_dial_txt = tostring(sec)
            draw_SetFont(font_ind_dial)
            local dw, dh = draw_GetTextSize(kd_dial_txt)
            kd_dial_ox = math_floor(dw * 0.5)
            kd_dial_oy = math_floor(dh * 0.5)
            draw_SetFont(font_ind)
        end
        draw_SetFont(font_ind_dial)
        draw_TextShadow(cx - kd_dial_ox, cy - kd_dial_oy, kd_dial_txt)
        draw_SetFont(font_ind)
    else
        draw_Line(cx - 3, cy, cx - 1, cy + 2)
        draw_Line(cx - 3, cy - 1, cx - 1, cy + 1)
        draw_Line(cx - 1, cy + 2, cx + 3, cy - 2)
        draw_Line(cx - 1, cy + 1, cx + 3, cy - 3)
    end

    draw_TextShadow(IND_X + 28, ty, "DS")
    return idx + 1
end

-- Menu
ui.root = gui.Reference("Miscellaneous", "Features")
ui.sep = gui.Text(ui.root, " ")
ui.tabs = gui.Combobox(ui.root, "TABS_SWITZER", "SwitzerHook Menu", "General", "Aimbot/Indicators", "Miscellaneous")

-- General
ui.gen_items = {gui.Text(ui.root, " "), gui.Text(ui.root, ("Welcome Back: %s (%s)"):format(USER_NAME, user.title)),
                gui.Text(ui.root, " "), gui.Text(ui.root, ("Joined: %s | Update: 11/30/2026"):format(user.register)),
                gui.Text(ui.root, " "), gui.Text(ui.root, "Support: Discord.gg/AV4SNyx54y")}

-- Aimbot/Indicators
v.anti_vac = gui.Combobox(ui.root, "safe_nospread_mode", "Safe No Spread", "Off", "Seed", "No-Spread")
v.anti_vac:SetDescription("Prevent VAC Detect, have fun.")

v.aim_box = gui.Multibox(ui.root, "Aimbot Options")
v.aim_box:SetDescription("Toggle Rage on Zeus, Auto Wall, and Through Smoke.")
v.zeus_rbot = gui.Checkbox(v.aim_box, "zeus_rbot_toggle", "Rage on Zeus", false)
v.aw = gui.Checkbox(v.aim_box, "ap_toggler", "Auto Wall", false)
v.smk = gui.Checkbox(v.aim_box, "smk_toggler", "Through Smoke", false)

v.reactiontime = gui.Slider(ui.root, "DLY_TGR_SLIDER", "Trigger Reaction Time", 0, 0, 500, 5)
v.reactiontime:SetDescription("Delay before the triggerbot fires (ms).")

v.kill_delay = gui.Slider(ui.root, "KILL_DELAY_SLIDER", "Delay Between Kill", 0, 0, 10, 0.1)
v.kill_delay:SetDescription("Pause trigger autofire after a kill in seconds (0 = off).")

v.ind_box = gui.Multibox(ui.root, "Indicators")
v.ind_box:SetDescription("Pick which active features show on your screen.")
v.ind_bg_c = gui.ColorPicker(v.ind_box, "deft_ind_bg_clr", "Background", 28, 28, 28, 115)
v.ind_sm = gui.Checkbox(v.ind_box, "deft_sm", "Secure Mode", false)
v.ind_ns = gui.Checkbox(v.ind_box, "deft_ns", "No Spread", false)
v.ind_kd = gui.Checkbox(v.ind_box, "deft_kd", "Delay Between Kill", false)
v.ind_kd_ready_c = gui.ColorPicker(v.ind_kd, "deft_kd_ready_clr", "Ready Color", 150, 200, 60, 255)
v.ind_kd_c = gui.ColorPicker(v.ind_kd, "deft_kd_clr", "Delay Color", 255, 190, 60, 255)
v.ind_smk = gui.Checkbox(v.ind_box, "deft_smk", "Through Smoke", false)
v.ind_smk_c = gui.ColorPicker(v.ind_smk, "deft_smk_clr", "Color", 255, 255, 255, 255)
v.ind_aw = gui.Checkbox(v.ind_box, "deft_ap", "Auto Wall", false)
v.ind_aw_c = gui.ColorPicker(v.ind_aw, "deft_ap_clr", "Color", 150, 200, 60, 255)
v.ind_lethal = gui.Checkbox(v.ind_box, "deft_lethal", "Lethal", false)
v.ind_lethal_c = gui.ColorPicker(v.ind_lethal, "deft_lethal_clr", "Color", 235, 30, 30, 255)

ui.aim_items = {v.anti_vac, v.aim_box, v.reactiontime, v.kill_delay, v.ind_box}

-- Miscellaneous
v.auto_dc = gui.Checkbox(ui.root, "check_disconnect", "Auto Disconnect", false)
v.auto_dc:SetDescription("Leave the match automatically once it ends.")

v.mark_dev = gui.Checkbox(ui.root, "mark_switzer_dev", "Watermark", true)
v.mark_dev:SetDescription("Display the SwitzerHook watermark on your HUD.")

v.wt_mode = gui.Combobox(ui.root, "water_mode_sw", "Watermark Style", "Old", "Modern")
v.wt_mode:SetDescription("Switch between classic and modern watermark styles.")

v.wt_pos = gui.Combobox(ui.root, "mark_switzer", "Watermark Position", "Left", "Right")
v.wt_pos:SetDescription("Choose which corner to place the watermark.")
v.wt_clr = gui.ColorPicker(v.wt_pos, "COLOR_SWT", "Watermark Color", 239, 85, 82, 255)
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

if not is_admin then
    v.mark_dev:SetValue(true)
end

-- Event Listeners
client.AllowListener("cs_win_panel_match")
client.AllowListener("round_announce_match_start")
client.AllowListener("game_newmap")
client.AllowListener("round_start")
client.AllowListener("player_death")

-- Callbacks
callbacks.Register("FireGameEvent", "Switzer_Events", function(event)
    if not event then
        return
    end
    local name = event:GetName()

    if name == "round_start" or name == "round_announce_match_start" or name == "game_newmap" then
        if name ~= "round_start" then
            disconnected = false
        end
        kd.expire = 0.0
        RestoreKillDelay()
        return
    end

    if name == "cs_win_panel_match" and not disconnected and v.auto_dc:GetValue() then
        disconnected = true
        client.Command("disconnect", true)
        return
    end

    if name == "player_death" then
        local dur = v.kill_delay:GetValue()
        if dur <= 0 or not gui_get("lbot.master") then
            return
        end

        local atk = event:GetInt("attacker_pawn")
        local vic = event:GetInt("userid_pawn")
        if atk == 0 or atk == 0xFFFFFFFF or atk == vic then
            return
        end

        local me = ent_GetLocalPawn()
        if not me or HandleToIndex(atk) ~= me:GetIndex() then
            return
        end

        local vic_pawn = ent_GetByIndex(HandleToIndex(vic))
        if vic_pawn and vic_pawn:GetTeamNumber() ~= me:GetTeamNumber() then
            kd.expire = globals_RealTime() + dur
        end
    end
end)

callbacks.Register("Draw", "Switzer_Draw", function()
    local tab, dev, view = ui.tabs:GetValue(), v.mark_dev:GetValue(), v.view:GetValue()
    if Changed("menu", tab * 4 + (dev and 2 or 0) + (view and 1 or 0)) then
        local is_gen, is_aim, is_misc = tab == 0, tab == 1, tab == 2
        local show_wt, show_vm = is_misc and dev, is_misc and view

        for i = 1, #ui.gen_items do
            ui.gen_items[i]:SetInvisible(not is_gen)
        end
        for i = 1, #ui.aim_items do
            ui.aim_items[i]:SetInvisible(not is_aim)
        end

        v.auto_dc:SetInvisible(not is_misc)
        v.mark_dev:SetInvisible(not is_misc or not is_admin)
        v.wt_mode:SetInvisible(not show_wt)
        v.wt_pos:SetInvisible(not show_wt)
        v.wt_opt:SetInvisible(not show_wt)
        v.view:SetInvisible(not is_misc)
        v.vx:SetInvisible(not show_vm)
        v.vy:SetInvisible(not show_vm)
        v.vz:SetInvisible(not show_vm)
    end

    local sx, sy = draw_GetScreenSize()
    if dev then
        DrawWatermark(sx, sy)
    end

    local lp = ent_GetLocalPlayer()
    if not lp or not lp:IsAlive() then
        return
    end

    ind_bg_r, ind_bg_g, ind_bg_b, ind_bg_a = v.ind_bg_c:GetValue()

    local idx = 0
    local rbot_on = gui_get("rbot.master")
    local lbot_on = gui_get("lbot.master")
    local show_lethal = lbot_on and v.ind_lethal:GetValue()
    local show_ns = (rbot_on or lbot_on) and v.ind_ns:GetValue()
    local grp
    if show_lethal or (show_ns and lbot_on) then
        local wid = lp:GetWeaponID()
        grp = (wid and WEAPON_GROUPS[wid]) or "shared"
    end

    draw_SetFont(font_ind)

    if show_lethal and IsLethalActive(grp) then
        idx = DrawLethal(sy, idx, v.ind_lethal_c)
    end

    if v.ind_sm:GetValue() then
        local ok, sm_val = pcall(gui_get, "misc.securemode")
        if ok and sm_val ~= nil then
            idx = DrawSecureMode(sy, idx, sm_val)
        end
    end

    if show_ns then
        local ns_mode = GetAntiSpreadMode(rbot_on, lbot_on, grp)
        if ns_mode then
            idx = DrawNoSpread(sy, idx, ns_mode)
        end
    end

    if not lbot_on then
        return
    end

    if v.ind_aw:GetValue() and v.aw:GetValue() then
        idx = DrawThroughWall(sy, idx, v.ind_aw_c)
    end

    if v.ind_kd:GetValue() then
        local left = (kd.expire > 0 and v.kill_delay:GetValue() > 0) and (kd.expire - globals_RealTime()) or 0
        idx = DrawDelayBetweenKill(sy, idx, left > 0 and v.ind_kd_c or v.ind_kd_ready_c, left)
    end

    if v.ind_smk:GetValue() and v.smk:GetValue() then
        idx = DrawThroughSmoke(sy, idx, v.ind_smk_c)
    end
end)

callbacks.Register("CreateMove", "Switzer_CreateMove", function()
    local lp = ent_GetLocalPlayer()
    if not lp then
        if kd.paused then
            RestoreKillDelay()
        end
        return
    end

    local custom = v.view:GetValue()
    if custom or CACHE.view_active then
        CACHE.view_active = custom
        if Changed("vx", custom and v.vx:GetValue() or xview) then
            client_SetConVar("viewmodel_offset_x", CACHE.vx, true)
        end
        if Changed("vy", custom and v.vy:GetValue() or yview) then
            client_SetConVar("viewmodel_offset_y", CACHE.vy, true)
        end
        if Changed("vz", custom and v.vz:GetValue() or zview) then
            client_SetConVar("viewmodel_offset_z", CACHE.vz, true)
        end
    end

    local alive = lp:IsAlive()
    local wid = alive and lp:GetWeaponID() or nil

    if gui_get("rbot.master") and v.zeus_rbot:GetValue() then
        if Changed("rbot_enable", alive and wid == ZEUS_WEAPON_ID) then
            pcall(gui_set, "rbot.enable", CACHE.rbot_enable)
        end
    else
        CACHE.rbot_enable = nil
    end

    if not alive or not gui_get("lbot.master") then
        CACHE.antispread = nil
        if kd.paused then
            RestoreKillDelay()
        end
        return
    end

    if kd.expire > 0 and v.kill_delay:GetValue() > 0 and kd.expire > globals_RealTime() then
        if not kd.paused then
            kd.orig_autofire = gui_get("lbot.trg.autofire")
            pcall(gui_set, "lbot.trg.autofire", false)
            kd.paused = true
        end
    else
        kd.expire = 0.0
        if kd.paused then
            RestoreKillDelay()
        end
    end

    local anti_vac_mode = v.anti_vac:GetValue()
    if anti_vac_mode == 0 then
        CACHE.antispread = nil
    else
        local in_air = AIR_FLAGS[lp:GetFieldInt("m_fFlags")] == true
        local unscoped_sniper = wid and SCOPED_WEAPONS[wid] and (lp:GetFieldInt("m_bIsScoped") ~= 1)
        local mode = (in_air or unscoped_sniper) and 0 or anti_vac_mode
        if Changed("antispread", mode) then
            SetKeys(KEYS_ANTISPREAD, mode)
        end
    end

    if Changed("aw", v.aw:GetValue()) then
        SetKeys(KEYS_AUTOWALL, CACHE.aw and 1 or 0)
    end

    if Changed("smk", v.smk:GetValue()) then
        SetKeys(KEYS_SMOKE, CACHE.smk and 1 or 0)
    end

    if Changed("reactiontime", v.reactiontime:GetValue()) then
        SetKeys(KEYS_REACTION, CACHE.reactiontime)
    end
end)

callbacks.Register("Unload", "Switzer_Unload", function()
    client_SetConVar("viewmodel_offset_x", xview, true)
    client_SetConVar("viewmodel_offset_y", yview, true)
    client_SetConVar("viewmodel_offset_z", zview, true)
    RestoreKillDelay()
    if gui_get("rbot.master") then
        pcall(gui_set, "rbot.enable", false)
    end
end)
