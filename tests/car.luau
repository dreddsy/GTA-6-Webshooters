-- fake game for web_swing: a street between two rows of towers, runs swings and checks the numbers
local clock = 1000.0
local K, G, LOG, PLAY = {}, { x = 0, y = 0, z = 1, vx = 0, vy = 0, vz = 0, h = 0 }, {}, {}
local ME, OBJ = string.rep("\1", 16), string.rep("\2", 16)
local cam = { x = 0, y = -4, z = 2.5, pitch = 0.35, yaw = 0 }
-- boxes: x0,y0,z0,x1,y1,z1
local BOX = { { -500, -500, -5, 500, 900, 0 } }
BOX[2] = { 0, 0, -99, 0, 0, -99 }
for i = 0, 20 do local y = i * 40; BOX[#BOX + 1] = { -42, y, 0, -12, y + 34, 40 + (i * 37) % 50 }; BOX[#BOX + 1] = { 12, y, 0, 42, y + 34, 35 + (i * 23) % 60 } end
BOX[#BOX + 1] = { -12, 800, 0, 12, 830, 60 }
local CAR = string.rep('\3', 16); local V = { x = 0, y = 14, z = 1, h = 0, s = 0 }; local lastBox = 0
local rays, car, attached, lastHit = 0, nil, false, nil
local function trace(a, b)
    local best, n = 1, nil
    if SKIPCAR then BOX[2] = { 0, 0, -99, 0, 0, -99 } else BOX[2] = { V.x - 1, V.y - 1.8, 0.3, V.x + 1, V.y + 1.8, 1.5 } end
    for bi, q in BOX do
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
        if ok and ax > 0 and t0 < best then best = t0; n = { 0, 0, 0 }; n[ax] = sg; lastBox = bi end
    end
    if not n then return nil end
    return { a[1] + (b[1] - a[1]) * best, a[2] + (b[2] - a[2]) * best, a[3] + (b[3] - a[3]) * best }, n
end
local N = {}
N["PLAYER::PLAYER_PED_ID"] = function() return ME end
N["PLAYER::PLAYER_ID"] = function() return 0 end
N["PLAYER::SET_PLAYER_INVINCIBLE"] = function(_, b) G.inv = b end
N["PED::SET_PED_CAN_RAGDOLL"] = function(_, b) G.rag = b end
N["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"] = function(a, b, c, d, e, f) rays += 1; local p, n = trace({ a, b, c }, { d, e, f }); lastHit = p and { p, n }; return 1 end
N["SHAPETEST::GET_SHAPE_TEST_RESULT"] = function(_, h, p, n, e) buffer.writestring(e, 0, lastHit and lastBox == 2 and CAR or string.rep("\0", 16), 16); buffer.writeu8(h, 0, lastHit and 1 or 0); if lastHit then for k = 0, 2 do buffer.writef32(p, k * 4, lastHit[1][k + 1]); buffer.writef32(n, k * 4, lastHit[2][k + 1]) end end return 2 end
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
N["ENTITY::GET_ENTITY_VELOCITY"] = function(h) if h == CAR then return -math.sin(V.h) * V.s, math.cos(V.h) * V.s, 0 end return G.vx, G.vy, G.vz end
N["ENTITY::SET_ENTITY_VELOCITY"] = function(_, x, y, z) G.vx, G.vy, G.vz = x, y, z end
N["ENTITY::GET_ENTITY_HEADING"] = function() return G.h end
N["ENTITY::SET_ENTITY_HEADING"] = function(_, h) G.h = h end
N["ENTITY::DOES_ENTITY_EXIST"] = function(h) return h == ME or (h == CAR and not V.gone) or (h == OBJ and car ~= nil) end
N["ENTITY::IS_ENTITY_DEAD"] = function() return false end
N["ENTITY::IS_ENTITY_IN_WATER"] = function() return false end
N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = function(h, x, y, z) assert(x == x and z == z, "nan"); if h == ME or attached then G.x, G.y, G.z = x, y, z end end
N["ENTITY::SET_ENTITY_ROTATION"] = function(_, x, y, z) assert(x == x and y == y and z == z, "nan rotation"); G.rot = { x, y, z } end
N["ENTITY::ATTACH_ENTITY_TO_ENTITY"] = function() attached = true end
N["ENTITY::DETACH_ENTITY"] = function() attached = false end
N["PED::IS_PED_IN_ANY_VEHICLE"] = function() return false end
-- a hand with a place on the body (right 0.3, forward 0.2, up 0.6) that turns with it
local function bodyM() local r = G.rot or { 0, 0, G.h or 0 }; local a, b, c = r[1], r[2], r[3]; local sa, ca, sb, cb, sc, cc = math.sin(a), math.cos(a), math.sin(b), math.cos(b), math.sin(c), math.cos(c)
    return { { cc * cb - sc * sa * sb, -sc * ca, cc * sb + sc * sa * cb }, { sc * cb + cc * sa * sb, cc * ca, sc * sb - cc * sa * cb }, { -ca * sb, sa, ca * cb } } end -- Rz * Rx * Ry
function HANDAT(x, y, z) local m = bodyM(); x, y, z = x or 0.3, y or 0.2, z or 0.6; return G.x + m[1][1] * x + m[1][2] * y + m[1][3] * z, G.y + m[2][1] * x + m[2][2] * y + m[2][3] * z, G.z + m[3][1] * x + m[3][2] * y + m[3][3] * z end
N["PED::GET_PED_BONE_COORDS"] = function() return HANDAT() end
GIVEN = function(x, y, z) local m = bodyM(); x -= G.x; y -= G.y; z -= G.z; return m[1][1] * x + m[2][1] * y + m[3][1] * z, m[1][2] * x + m[2][2] * y + m[3][2] * z, m[1][3] * x + m[2][3] * y + m[3][3] * z end

N["STREAMING::HAS_ANIM_DICT_LOADED"] = function() return true end
N["STREAMING::HAS_MODEL_LOADED"] = function() return true end
N["VISE::_CREATE_OBJECT"] = function() car = true; return 1 end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function() return OBJ end
N["TASK::PLAY_ENTITY_SCRIPTED_ANIM"] = function(_, b) G.anim = buffer.readu32(b, 12); PLAY[#PLAY + 1] = G.anim end
N["ENTITY::IS_ENTITY_PLAYING_ANIM"] = function(_, _, c) return G.anim == c end
N["TASK::STOP_ANIM_TASK"] = function() G.anim = nil end
N["PAD::IS_CONTROL_PRESSED"] = function() return false end
N["PAD::GET_CONTROL_NORMAL"] = function() return 0 end
for _, n in { "PAD::DISABLE_CONTROL_ACTION", "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "ENTITY::SET_ENTITY_VISIBLE", "ENTITY::SET_ENTITY_COLLISION", "ENTITY::FREEZE_ENTITY_POSITION", "STREAMING::REQUEST_MODEL", "STREAMING::REQUEST_ANIM_DICT" } do N[n] = function() end end
N["ENTITY::IS_ENTITY_A_VEHICLE"] = function(h) return h == CAR end
N["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"] = function(h, x, y, z) if h == ME then return GIVEN(x, y, z) end local c, s = math.cos(V.h), math.sin(V.h); x -= V.x; y -= V.y; return x * c + y * s, -x * s + y * c, z - V.z end
N["ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"] = function(_, x, y, z) local c, s = math.cos(V.h), math.sin(V.h); return V.x + x * c - y * s, V.y + x * s + y * c, V.z + z end
local MADE2 = {}
N["VISE::_CREATE_OBJECT"] = function(m, x, y, z) if string.find(m, "clown") then car = true; return 1 end MADE2[#MADE2 + 1] = { m = m, x = x, y = y, z = z, h = string.rep(string.char(40 + #MADE2), 16) }; return 1 end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function(x, y, z, _, m) if string.find(m, "clown") then return OBJ end for _, o in MADE2 do if o.m == m and math.abs(o.x - x) + math.abs(o.y - y) + math.abs(o.z - z) < 1 then return o.h end end return string.rep("\0", 16) end
local oldE, oldC = N["ENTITY::DOES_ENTITY_EXIST"], N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]; local ISP = function(h) for _, o in MADE2 do if o.h == h then return true end end end
N["ENTITY::DOES_ENTITY_EXIST"] = function(h) return ISP(h) or oldE(h) end; N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = function(h, x, y, z) if not ISP(h) then oldC(h, x, y, z) end end
for _, n in { "STREAMING::REQUEST_NAMED_PTFX_ASSET", "GRAPHICS::USE_PARTICLE_FX_ASSET", "GRAPHICS::SET_PARTICLE_FX_NON_LOOPED_COLOUR" } do N[n] = function() end end
N["STREAMING::HAS_NAMED_PTFX_ASSET_LOADED"] = function() return true end; N["GRAPHICS::_TRIGGER_PARTICLE_FX_NON_LOOPED_AT_COORD"] = function() return 1 end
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
local top, fast, path = 0, 0, {}
local function step(sec)
    local e = clock + sec
    while clock < e do
        local dt = 1 / 30; clock += dt; V.s += math.clamp(V.want and V.want - V.s or 0, -9 * dt, 6 * dt); V.h += (V.turn or 0) * dt; V.x -= math.sin(V.h) * V.s * dt; V.y += math.cos(V.h) * V.s * dt
        for _, f in ticks do f(dt) end
        if not attached and not W.held then -- the game's own gravity
            G.vz -= 9.8 * dt; G.x += G.vx * dt; G.y += G.vy * dt; G.z += G.vz * dt; if G.z < 1 then G.z = 1; G.vz = 0; G.vx *= 0.8; G.vy *= 0.8 end
        end
        local b = { math.cos(cam.yaw), math.sin(cam.yaw) }; cam.x = G.x + b[2] * 4; cam.y = G.y - b[1] * 4; cam.z = G.z + 1.5 - math.sin(cam.pitch) * 3
        for _, f in huds do f() end
        top = math.max(top, G.z); fast = math.max(fast, W.held and len(W.v) or 0)
        for i, q in BOX do if G.x > q[1] + .05 and G.x < q[4] - .05 and G.y > q[2] + .05 and G.y < q[5] - .05 and G.z > q[3] + .05 and G.z < q[6] - .05 then error("inside box " .. i .. " at " .. G.x .. " " .. G.y .. " " .. G.z) end end
    end
end
local function show(t) print("== " .. t); for _, l in LOG do print(l) end; table.clear(LOG) end

step(6); K["!F8"] = true; step(1); V.want = 0; cam.pitch = -0.1
local function run(name, sec, f) local e = clock + sec; while clock < e do if f then f() end step(0.5); print(string.format("%-9s car %5.1f,%5.1f %4.1f m/s   me %5.1f,%5.1f z %4.2f speed %4.1f  dist %4.1f  %s %s %s", name, V.x, V.y, V.s, G.x, G.y, G.z, W.held and len(W.v) or 0, math.sqrt((V.x - G.x) ^ 2 + (V.y - G.y) ^ 2), W.mode, tostring(A.id), W.drag and "feet down" or "")) end end
K[1] = true; step(0.2); V.want = 18; run("drive off", 5); K.D = true; run("steer", 2); K.D = nil; run("straight", 2); V.want = 32; run("fast", 4)
V.want = 0; run("brakes", 5); V.want = 10; V.turn = 0.25; run("turning", 2); V.turn = -0.25; run("turning", 2); V.turn = 0; K[1] = nil; run("let go", 3)
V.x, V.y, V.h, V.s = G.x, G.y + 15, 0, 25; V.want = 25; step(0.1); K[1] = true; run("grab 25", 3); V.gone = true; run("car gone", 2)
for _, l in LOG do print(l) end