-- fake game for web_swing: a street between two rows of towers, runs swings and checks the numbers
local clock = 1000.0
local K, G, LOG, PLAY = {}, { x = 0, y = 0, z = 1, vx = 0, vy = 0, vz = 0, h = 0 }, {}, {}
local ME, OBJ = string.rep("\1", 16), string.rep("\2", 16)
local cam = { x = 0, y = -4, z = 2.5, pitch = 0.35, yaw = 0 }
-- boxes: x0,y0,z0,x1,y1,z1
local BOX = { { -500, -500, -5, 500, 900, 0 } }
for i = 0, 20 do local y = i * 40; BOX[#BOX + 1] = { -42, y, 0, -12, y + 34, 40 + (i * 37) % 50 }; BOX[#BOX + 1] = { 12, y, 0, 42, y + 34, 35 + (i * 23) % 60 } end
BOX[#BOX + 1] = { -12, 800, 0, 12, 830, 60 }
local rays, car, attached, lastHit = 0, nil, false, nil
local function trace(a, b)
    local best, n = 1, nil
    for _, q in BOX do
        local t0, t1, ax, sg = 0, 1, 0, 0; local ok = true
        for k = 1, 3 do
            local d = b[k] - a[k]
            if math.abs(d) < 1e-9 then if a[k] < q[k] or a[k] > q[k + 3] then ok = false; break end
            else
                local u, v = (q[k] - a[k]) / d, (q[k + 3] - a[k]) / d; local s = -1; if u > v then u, v = v, u; s = 1 end
                if u > t0 then t0 = u; ax = k; sg = s end; if v < t1 then t1 = v end
                if t0 > t1 then ok = false; break end
            end
        end
        if ok and ax > 0 and t0 < best then best = t0; n = { 0, 0, 0 }; n[ax] = sg end
    end
    if not n then return nil end
    return { a[1] + (b[1] - a[1]) * best, a[2] + (b[2] - a[2]) * best, a[3] + (b[3] - a[3]) * best }, n
end
local MADE, PIECE = {}, {}
local N = {}
N["PLAYER::PLAYER_PED_ID"] = function() return ME end
N["PLAYER::PLAYER_ID"] = function() return 0 end
N["PLAYER::SET_PLAYER_INVINCIBLE"] = function(_, b) G.inv = b end
N["PED::SET_PED_CAN_RAGDOLL"] = function(_, b) G.rag = b end
N["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"] = function(a, b, c, d, e, f, _, _, skip) rays += 1; local p, n = trace({ a, b, c }, { d, e, f })
    if GRATE and (skip // 2) % 2 == 0 and c >= GRATE and f < GRATE then -- a floor of see-through beams, 0.1 m wide every 0.4 m
        local k = (c - GRATE) / (c - f); local x = a + (d - a) * k; if x % 0.4 < 0.1 and (not p or p[3] < GRATE) then p, n = { x, b + (e - b) * k, GRATE }, { 0, 0, 1 } end end; lastHit = p and { p, n }; return 1 end
N["SHAPETEST::GET_SHAPE_TEST_RESULT"] = function(_, h, p, n) buffer.writeu8(h, 0, lastHit and 1 or 0); if lastHit then for k = 0, 2 do buffer.writef32(p, k * 4, lastHit[1][k + 1]); buffer.writef32(n, k * 4, lastHit[2][k + 1]) end end return 2 end
N["CAMERA::GET_FINAL_RENDERED_CAM_ROT"] = function() return cam.pitch, 0, cam.yaw end
N["CAMERA::GET_FINAL_RENDERED_CAM_COORD"] = function() return cam.x, cam.y, cam.z end
N["CAMERA::GET_FINAL_RENDERED_CAM_FOV"] = function() return 50 end
N["CAMERA::GET_GAMEPLAY_CAM_ROT"] = N["CAMERA::GET_FINAL_RENDERED_CAM_ROT"]; N["CAMERA::GET_GAMEPLAY_CAM_COORD"] = N["CAMERA::GET_FINAL_RENDERED_CAM_COORD"]; N["CAMERA::GET_GAMEPLAY_CAM_FOV"] = N["CAMERA::GET_FINAL_RENDERED_CAM_FOV"]
N["CAMERA::CREATE_CAMERA"] = function() return 7 end
N["CAMERA::SET_CAM_COORD"] = function(_, x, y, z) assert(x == x and y == y and z == z); G.cam = { x, y, z }; G.camFar = math.max(G.camFar or 0, math.sqrt((x - G.x) ^ 2 + (y - G.y) ^ 2 + (z - G.z) ^ 2)) end
N["CAMERA::SET_CAM_FOV"] = function(_, f) assert(f == f and f > 20 and f < 120, f); G.fov = math.max(G.fov or 0, f) end
N["CAMERA::RENDER_SCRIPT_CAMS"] = function(on) G.render = on end
N["PED::IS_PED_MALE"] = function() return false end
for _, n in { "CAMERA::SET_CAM_ROT", "CAMERA::SET_CAM_ACTIVE", "CAMERA::DESTROY_CAM" } do N[n] = function() end end
N["ENTITY::GET_ENTITY_COORDS"] = function() return G.x, G.y, G.z end
N["ENTITY::GET_ENTITY_VELOCITY"] = function() return G.vx, G.vy, G.vz end
N["ENTITY::SET_ENTITY_VELOCITY"] = function(_, x, y, z) G.vx, G.vy, G.vz = x, y, z end
N["ENTITY::GET_ENTITY_HEADING"] = function() return G.h end
N["ENTITY::SET_ENTITY_HEADING"] = function(_, h) G.h = h end
N["ENTITY::DOES_ENTITY_EXIST"] = function(h) return h == ME or PIECE[h] ~= nil or (h == OBJ and car ~= nil) end
N["ENTITY::IS_ENTITY_DEAD"] = function() return false end
WATER = -99; N["ENTITY::IS_ENTITY_IN_WATER"] = function() return G.z - 1 < WATER end
N["ENTITY::GET_ENTITY_SUBMERGED_LEVEL"] = function() return math.clamp((WATER - (G.z - 1)) / 1.8, 0, 1) end
N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = function(h, x, y, z) assert(x == x and z == z, "nan"); if PIECE[h] then PIECE[h].x, PIECE[h].y, PIECE[h].z = x, y, z; return end if h == ME or attached then G.x, G.y, G.z = x, y, z end end
N["ENTITY::SET_ENTITY_ROTATION"] = function(h, x, y, z) assert(x == x and y == y and z == z, "nan rotation"); if PIECE[h] then PIECE[h].r = { x, y, z }; return end G.rot = { x, y, z } end
N["ENTITY::ATTACH_ENTITY_TO_ENTITY"] = function() attached = true end
N["ENTITY::DETACH_ENTITY"] = function() attached = false end
DIVE = false; CHUTEST = -1; VIS = true; LADDERTEST = false; N["PED::_IS_PED_CLIMBING_LADDER"] = function() return LADDERTEST end; N["PED::GET_PED_PARACHUTE_STATE"] = function() return CHUTEST end; N["PED::IS_PED_IN_PARACHUTE_FREE_FALL"] = function() return DIVE end
N["TASK::CLEAR_PED_TASKS_IMMEDIATELY"] = function() if CHUTEST > 0 then VIS = false end DIVE = false; CHUTEST = -1 end; N["ENTITY::IS_ENTITY_ATTACHED"] = function() return false end; N["ENTITY::IS_ENTITY_VISIBLE"] = function() return VIS end
N["PED::IS_PED_IN_ANY_VEHICLE"] = function() return false end
-- a hand with a place on the body (right 0.3, forward 0.2, up 0.6) that turns with it
local function bodyM() local r = G.rot or { 0, 0, G.h or 0 }; local a, b, c = r[1], r[2], r[3]; local sa, ca, sb, cb, sc, cc = math.sin(a), math.cos(a), math.sin(b), math.cos(b), math.sin(c), math.cos(c)
    return { { cc * cb - sc * sa * sb, -sc * ca, cc * sb + sc * sa * cb }, { sc * cb + cc * sa * sb, cc * ca, sc * sb - cc * sa * cb }, { -ca * sb, sa, ca * cb } } end -- Rz * Rx * Ry
function HANDAT(x, y, z) local m = bodyM(); x, y, z = x or 0.3, y or 0.2, z or 0.6; return G.x + m[1][1] * x + m[1][2] * y + m[1][3] * z, G.y + m[2][1] * x + m[2][2] * y + m[2][3] * z, G.z + m[3][1] * x + m[3][2] * y + m[3][3] * z end
N["PED::GET_PED_BONE_COORDS"] = function() if SNAP then return SNAP[1], SNAP[2], SNAP[3] end return HANDAT() end -- where the hand was in the last picture
GIVEN = function(x, y, z) local m = bodyM(); x -= G.x; y -= G.y; z -= G.z; return m[1][1] * x + m[2][1] * y + m[3][1] * z, m[1][2] * x + m[2][2] * y + m[3][2] * z, m[1][3] * x + m[2][3] * y + m[3][3] * z end
N["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"] = function(_, x, y, z) return GIVEN(x, y, z) end

N["STREAMING::HAS_ANIM_DICT_LOADED"] = function() return true end
N["STREAMING::HAS_MODEL_LOADED"] = function() return true end
N["VISE::_CREATE_OBJECT"] = function(m, x, y, z) if string.find(m, "clown") then car = true; return 1 end MADE[#MADE + 1] = { m = m, x = x, y = y, z = z, h = string.rep(string.char(40 + #MADE), 16) }; PIECE[MADE[#MADE].h] = MADE[#MADE]; return 1 end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function(x, y, z, _, m) if string.find(m, "clown") then return OBJ end for _, o in MADE do if o.m == m and math.abs(o.x - x) + math.abs(o.y - y) + math.abs(o.z - z) < 1 then return o.h end end return string.rep("\0", 16) end
N["TASK::PLAY_ENTITY_SCRIPTED_ANIM"] = function(_, b) G.anim = buffer.readu32(b, 12); PLAY[#PLAY + 1] = G.anim end
N["ENTITY::IS_ENTITY_PLAYING_ANIM"] = function(_, _, c) return G.anim == c end
N["TASK::STOP_ANIM_TASK"] = function() G.anim = nil end
N["PAD::IS_CONTROL_PRESSED"] = function() return false end
N["PAD::GET_CONTROL_NORMAL"] = function() return 0 end
for _, n in { "PAD::DISABLE_CONTROL_ACTION", "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "ENTITY::SET_ENTITY_COLLISION", "ENTITY::FREEZE_ENTITY_POSITION", "STREAMING::REQUEST_MODEL", "STREAMING::REQUEST_ANIM_DICT" } do N[n] = function() end end
N["ENTITY::SET_ENTITY_VISIBLE"] = function(h, v) if h == ME then VIS = v; return end if PIECE[h] then PIECE[h].on = v end end
for _, n in { "STREAMING::REQUEST_NAMED_PTFX_ASSET", "GRAPHICS::USE_PARTICLE_FX_ASSET", "GRAPHICS::SET_PARTICLE_FX_NON_LOOPED_COLOUR" } do N[n] = function() end end
N["STREAMING::HAS_NAMED_PTFX_ASSET_LOADED"] = function() return true end
FXN = {}; N["GRAPHICS::_TRIGGER_PARTICLE_FX_NON_LOOPED_AT_COORD"] = function(n, x, y, z, a, b, c, s) assert(x == x and a == a and b == b and c == c); FXN[n] = (FXN[n] or 0) + 1; return 1 end
local ticks, huds, sounds, draws = {}, {}, 0, 0
vise = {
    log = function(s) LOG[#LOG + 1] = string.format("%7.2f %s", clock - 1000, s) end,
    joaat = function(s) local h = 0; for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end return h end, mm3_64 = function(s) return s end,
    native = { call = function(n, _, ...) local f = N[n]; if not f then error("no native " .. n) end return f(...) end },
    time = { clock = function() return clock end },
    audio = { play_at = function() sounds += 1; return sounds end, stop = function() return true end, playing = function() return true end, move = function() return true end, listener = function() end },
    input = { is_down = function(k) return K[k] or false end, is_key_down = function(v) return K[v] or false end, just_pressed = function(k) local v = K["!" .. k]; K["!" .. k] = nil; return v or false end },
    ui = { on_hud = function(f) huds[#huds + 1] = f end, viewport_size = function() return 1920, 1080 end, draw_line = function(a, b, c, d) draws += 1; assert(a == a and b == b and c == c and d == d) end, draw_rect = function() draws += 1 end },
    on_tick = function(f) ticks[#ticks + 1] = f end, on_unload = function() end,
}
--SCRIPT--
local function axisOf(o, k) local x, y, z = o.r[1], o.r[2], o.r[3]; local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z) -- Rz * Rx * Ry, column k
    local v = k == 1 and { cy, 0, -sy } or k == 2 and { 0, 1, 0 } or { sy, 0, cy }; v = { v[1], v[2] * cx - v[3] * sx, v[2] * sx + v[3] * cx }; return { v[1] * cz - v[2] * sz, v[1] * sz + v[2] * cz, v[3] } end
WORST = 0; LENS = {}
function checkWeb() if not W.web or obj.phase ~= "ready" or now() - W.web.t < 0.15 then return end -- the visible pieces must cover hand .. wall exactly
    do local x, y, z = HANDAT(); HANDGAP = HANDGAP or { 0, 0, 0 }; local g = len(add(W.handPos, { x, y, z }, -1)); HANDGAP[1] = math.max(HANDGAP[1], g); HANDGAP[2] += g; HANDGAP[3] += 1 end
    local a, b = W.handPos, W.web.p; local L = len(add(b, a, -1)); local near, far = false, false
    for _, o in obj.all do local q = PIECE[o.h]; if o.strand and q.on then
        local d = axisOf(q, o.m.axis == "x" and 1 or o.m.axis == "y" and 2 or 3); local s = add({ q.x, q.y, q.z }, d, o.m.from); local e = add(s, d, o.m.len)
        if o.k <= 2 then WORST = math.max(WORST, len(add(s, o.k == 1 and a or b, -1)), math.abs(len(cross(add(e, a, -1), unit(add(b, a, -1)))))); if o.k == 1 then near = o.m.len else far = o.m.len end; LENS[o.m.len] = true end end end
    if near and L > 0.5 then assert(near <= L + 0.05 or L < 2.5, near .. " too long for " .. L); assert(L <= near + (far or 0) + 0.05, "gap at " .. L .. " near " .. near) elseif L > 0.5 then error("no strand at " .. L) end end
local top, fast, path = 0, 0, {}
local function step(sec)
    local e = clock + sec
    while clock < e do
        local dt = 1 / 30; clock += dt
        SNAP = { HANDAT() }; for _, f in ticks do f(dt) end
        if not attached and not W.held then -- the game's own gravity
            G.vz -= 9.8 * dt; G.x += G.vx * dt; G.y += G.vy * dt; G.z += G.vz * dt; if G.z < 1 then G.z = 1; G.vz = 0; G.vx *= 0.8; G.vy *= 0.8 end
        end
        local b = { math.cos(cam.yaw), math.sin(cam.yaw) }; cam.x = G.x + b[2] * 4; cam.y = G.y - b[1] * 4; cam.z = G.z + 1.5 - math.sin(cam.pitch) * 3
        for _, f in huds do f() end; checkWeb()
        top = math.max(top, G.z); fast = math.max(fast, W.held and len(W.v) or 0)
        for i, q in BOX do if G.x > q[1] + .05 and G.x < q[4] - .05 and G.y > q[2] + .05 and G.y < q[5] - .05 and G.z > q[3] + .05 and G.z < q[6] - .05 then error("inside box " .. i .. " at " .. G.x .. " " .. G.y .. " " .. G.z) end end
    end
end
local function show(t) print("== " .. t); for _, l in LOG do print(l) end; table.clear(LOG) end
step(22); K["!F8"] = true; step(1.5); show("equip")
K.W = true; cam.pitch = 0.5; cam.yaw = 0.35; K[1] = true; step(1.2); K[1] = nil; step(0.4); show("first swing")
for i = 1, 8 do cam.yaw = (i % 2 == 0) and 0.35 or -0.35; cam.pitch = 0.45; K[1] = true; step(1.3); K[1] = nil; step(0.45) end
show("chain of 8"); print(string.format("travelled %.0f m, top %.0f m, fastest %.1f m/s, rays per tick %.0f", G.y, top, fast, rays / (clock - 1000) / 30))
K.W = nil; step(6); show("coming down"); print("held", W.held, "invincible", G.inv, "attached", attached, "z", G.z)
cam.yaw = 0.8; cam.pitch = 0.6; K[1] = true; step(7); show("hold without input"); K[1] = nil; step(5); show("after"); print("draw calls", draws, "anims", #PLAY, "camera furthest", G.camFar, "widest fov", G.fov, "still rendering", G.render)
local used, U = {}, {}; for id, c in CLIP do U[c.clip] = id end; for _, c in PLAY do used[U[c] or "?"] = (used[U[c] or "?"] or 0) + 1 end; local l = {}; for k, n in used do l[#l + 1] = k .. " " .. n end; table.sort(l); print("clips used:", table.concat(l, ", "))

local l = {}; for k in LENS do l[#l + 1] = k end; table.sort(l); print("web pieces", #MADE, "worst end / line error", string.format("%.4f m", WORST), "lengths used", table.concat(l, " ")); for n, c in FXN do print("fx", n, c) end
print(string.format("web end to hand: worst %.3f m, mean %.3f m", HANDGAP[1], HANDGAP[2] / HANDGAP[3]))
for _, l in game and game.logs or {} do if string.find(l, "correction") then print(l) end end
-- HANG TEST: hold = swing, then rest under the point; taps = height
local function go(yaw, pitch) K[1] = nil; K.W = nil; step(8); G.x, G.y, G.z, G.vx, G.vy, G.vz = 0, 0, 1, 0, 0, 0; step(0.2); cam.yaw = yaw; cam.pitch = pitch end
for _, q in { { 0.35, 0.55 }, { 0.35, 1.0 }, { -0.35, 0.8 }, { 0.8, 0.6 } } do
    go(q[1], q[2]); K.W = true; K[1] = true; step(1.0); K.W = nil; local z = {}; for i = 1, 14 do step(1); z[i] = W.web and string.format("%.1f/%.1f", G.z, len(W.v)) or "off" end
    print("hold (height/speed each second):", table.concat(z, " "))
    if W.web then local o = flat(add(W.web.c, W.p, -1)); local q2 = flat(add(W.web.p, W.p, -1)); print("  at rest:", W.mode, string.format("speed %.2f, %.1f m beside the place it sticks, web %.1f, clip %s, body lean %.0f deg", len(W.v), len(q2), W.web.r, tostring(A.id), math.deg(math.acos(math.clamp(W.up[3], -1, 1))))) end
    K.W = true; step(3); print("  stick forward 3 s:", W.mode, string.format("speed %.1f, %.1f m off", len(W.v), W.web and len(flat(add(W.web.c, W.p, -1))) or -1)); K.W = nil; step(4); print("  again at rest:", string.format("speed %.2f", len(W.v)), A.id)
end
go(0.35, 0.55); local z0 = G.z; local s = {}; for i = 1, 5 do K[1] = true; step(0.12); K[1] = nil; step(0.45); s[i] = string.format("%.1f", G.z - z0) end; print("taps, height gained:", table.concat(s, " ")); show("taps")
print(string.format("web end to hand: worst %.3f m", HANDGAP[1]))
for _, w in { 0.5, 1.7 } do -- standing in knee-high water, then nearly under
    WATER = -99; go(0.35, 0.55); WATER = w; K[1] = true; step(1); local a = W.mode; step(3); print(string.format("water %.1f m deep: after 1 s %s, after 4 s %s at height %.1f", w, a, W.mode, G.z)); K[1] = nil; step(6); print("  let go:", W.held and "still flying" or "on foot")
end; WATER = -99
for _, q in { "skydive", "parachute" } do
    go(0.35, 0.55); G.z = 30; G.vz = -20; if q == "skydive" then DIVE = true else CHUTEST = 2 end; K[1] = true; step(0.4)
    print(q .. ":", "web", W.web ~= nil, "still in it", DIVE or CHUTEST > 0, "visible", VIS, "mode", W.mode, "clip", tostring(A.id)); DIVE = true; step(0.5); print("  game starts one on the web:", DIVE, W.mode); K[1] = nil; step(1)
end
go(0.35, 0.55); LADDERTEST = true; K[1] = true; step(0.6); local a = W.web ~= nil or W.held; LADDERTEST = false; step(0.6); local b = W.web ~= nil; K[1] = nil; step(0.2); K[1] = true; step(0.3)
print("ladder: shot on it", a, "button still held after it", b, "new press after it", W.web ~= nil, "(false, false, true)"); K[1] = nil; step(1)
local fell = 0; for i = 1, 12 do go(0.35, 0.55); GRATE = 20; G.x = i * 0.037; G.z = 34; K[1] = true; step(0.1); K[1] = nil; step(0.05); W.mode = "air"; W.v = { 0, 3, -8 - 2 * i }; W.p = { i * 0.037, 5, 32 }; local low = 99
    for _ = 1, 60 do step(1 / 30); if not W.held then low = G.z; break end end; if low < 20.5 or low == 99 then fell += 1 end; GRATE = nil end
print("landing on a grating from 12 spots, fell through:", fell)
go(0.35, 0.55); local z0, best, n0 = G.z, 0, 0; local was = nil -- SPAM: ten seconds of hammering the button
for _ = 1, 50 do K[1] = true; step(0.1); if W.shotT ~= was then was = W.shotT; n0 += 1 end; best = math.max(best, G.z - z0); K[1] = nil; step(0.1); if W.shotT ~= was then was = W.shotT; n0 += 1 end; best = math.max(best, G.z - z0) end
print(string.format("hammering the button for 10 s: %d webs, highest %.1f m", n0, best))
