--[[
  LSG_Compat — compatibilidad opcional con otros mods.

  KnoxMap (https://github.com/spytheeuclidean-a11y/knoxmap) convierte lugares reales en
  mapas jugables de Build 42. Cada mapa que instala, y el mod KnoxMapTools del Workshop
  (id 3806764280), incluyen el archivo KnoxMapResetLoot.lua, que define la tabla global
  KnoxMapResetLoot con tres funciones públicas:

      KnoxMapResetLoot.inBuilding(square)          contenedores del edificio, o nil
      KnoxMapResetLoot.around(square, radius)       contenedores en un radio
      KnoxMapResetLoot.refill(containers, player)   rellena y devuelve cuántos

  Reglas de esta capa:
    * KnoxMap es OPCIONAL: LSGMod no lo declara en mod.info y funciona igual sin él.
    * Se detecta por capacidad (la tabla global y sus funciones), no solo por id de mod,
      porque la misma API puede venir de KnoxMapTools o de un mapa generado por KnoxMap.
    * Nunca se escribe en la tabla KnoxMapResetLoot: su archivo usa
      "if KnoxMapResetLoot then return end", así que crearla antes lo rompería.
    * Toda llamada externa va dentro de pcall: un cambio en KnoxMap no debe romper LSGMod.
]]

LSG = LSG or {}
LSG.Compat = LSG.Compat or {}
local C = LSG.Compat

C.knoxmap = { available = false, modActive = false, source = nil }
C.map = nil

-- ------------------------------------------------------------------ utilidades
-- En Build 42 los ids pueden figurar con o sin "\" inicial en la lista de mods activos.
local function isModActive(id)
    local ok, mods = pcall(getActivatedMods)
    if not ok or not mods then return false end
    local okA, a = pcall(function() return mods:contains(id) end)
    local okB, b = pcall(function() return mods:contains("\\" .. id) end)
    return (okA and a) or (okB and b) or false
end

local function knoxApi()
    local api = KnoxMapResetLoot
    if type(api) ~= "table" then return nil end
    if type(api.inBuilding) ~= "function" or type(api.refill) ~= "function" then return nil end
    return api
end

local function currentMap()
    local ok, map = pcall(function() return getWorld():getMap() end)
    if ok and map then return tostring(map) end
    return "desconocido"
end

-- ------------------------------------------------------------------ detección
function C.detect()
    local k = C.knoxmap
    k.modActive = isModActive("KnoxMapTools")
    k.available = knoxApi() ~= nil
    if k.available then
        k.source = k.modActive and "KnoxMapTools" or "mapa generado por KnoxMap"
    else
        k.source = nil
    end
    C.map = currentMap()

    local estado = k.available and ("disponible (" .. k.source .. ")") or "no instalado"
    print("[LSGMod] Compatibilidad: KnoxMap " .. estado .. "; mapa: " .. C.map)
    if k.modActive and not k.available then
        print("[LSGMod] Aviso: KnoxMapTools est\195\161 activo, pero su API no tiene el formato esperado")
    end
    return k.available
end

-- Texto breve para la ventana del mod; nil si no hay nada que mostrar.
function C.summary()
    local k = C.knoxmap
    if not k.available then return nil end
    if k.modActive then return "KnoxMap detectado (KnoxMapTools)" end
    return "KnoxMap detectado (mapa generado por KnoxMap)"
end

-- ------------------------------------------------- integración opcional (nivel 2)
-- Preparado para una futura recompensa «Reabastecer edificio». Todavía no se usa:
-- depende del catálogo de canjes y de la decisión de diseño sobre «Reset loot».

-- Solo en un jugador: KnoxMap no puede rellenar contenedores desde un cliente.
function C.canRestock()
    return C.knoxmap.available and not isClient()
end

-- Rellena los contenedores del edificio bajo `square`.
-- Devuelve la cantidad rellenada, o nil y un motivo si no se pudo.
function C.restockBuilding(player, square)
    if not C.canRestock() then return nil, "KnoxMap no disponible" end
    local api = knoxApi()
    if not api then return nil, "KnoxMap no disponible" end
    local ok, containers = pcall(api.inBuilding, square)
    if not ok then return nil, "error de KnoxMap: " .. tostring(containers) end
    if not containers then return nil, "no hay un edificio en ese lugar" end
    if #containers == 0 then return 0 end
    local okR, filled = pcall(api.refill, containers, player)
    if not okR then return nil, "error de KnoxMap: " .. tostring(filled) end
    return filled
end

Events.OnGameStart.Add(C.detect)
