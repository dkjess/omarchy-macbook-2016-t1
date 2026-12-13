-- MacBook kit: fuller sound on the built-in speakers.
-- Loads the EQ graph inside the MacBook's own ALSA sink while that sink's active
-- output route is a speaker route, and removes it for any other route
-- (headphones) or when the setting macbook-kit.fuller-sound is false.
-- The setting macbook-kit.fuller-sound-bass sets the bass amount (the graph's
-- sum:Gain 2); changing it reloads the graph, which clicks once.

cutils = require ("common-utils")
log = Log.open_topic ("s-macbook-fuller-sound")

SETTING = "macbook-kit.fuller-sound"
BASS_SETTING = "macbook-kit.fuller-sound-bass"
BASS_DEFAULT = 0.7
KEY = "audioconvert.filter-graph.70"

local graph = Conf.get_section_as_json ("macbook-kit.fuller-sound.graph")
-- The graph as Lua tables, so the bass amount can be put in before it is sent.
GRAPH = graph and graph:parse () or nil
local match = Conf.get_section_as_object ("macbook-kit.fuller-sound.match", {})
SINK = match ["sink"]
SPEAKER_ROUTES = {}
for _, r in ipairs (match ["speaker-routes"] or {}) do SPEAKER_ROUTES [r] = true end
-- Only for test rigs whose sink has no card (a null or file sink): treat
-- "no route information" as speakers. Never set this on the Mac.
NO_ROUTE_IS_SPEAKER = match ["no-route-is-speaker"] == true

-- node object.serial (never reused, unlike bound ids) -> the graph text sent, or false (cleared)
applied = {}

-- What the script is doing, for `macbook-kit status`:  pw-metadata -n macbook-kit 0 fuller-sound
--   on <route> | off <route or reason> | no-output (the MacBook output named in .match is not there)
state = "no-output"
published = nil
md_ready = false
status_md = ImplMetadata ("macbook-kit")
function publish (value)
  state = value
  if not md_ready or published == value then return end
  status_md:set (0, "fuller-sound", "Spa:String", value)
  published = value
end
status_md:activate (Features.ALL, function (m, e)
  if e then log:warning ("no status metadata: " .. tostring (e)) else md_ready = true; publish (state) end
end)

-- Back to SPA-JSON text. Keys are sorted, so the same graph always gives the same text.
function encode (v)
  local t = type (v)
  if t == "table" then
    local out = {}
    if v [1] ~= nil then
      for _, x in ipairs (v) do out [#out + 1] = encode (x) end
      return "[ " .. table.concat (out, " ") .. " ]"
    end
    local keys = {}
    for k in pairs (v) do keys [#keys + 1] = k end
    table.sort (keys)
    for _, k in ipairs (keys) do out [#out + 1] = encode (k) .. " = " .. encode (v [k]) end
    return "{ " .. table.concat (out, " ") .. " }"
  elseif t == "string" then
    return '"' .. (v:gsub ('[\\"]', '\\%0')) .. '"'
  elseif t == "number" then
    if math.type (v) == "integer" then return tostring (v) end
    return string.format ("%.9g", v)
  elseif t == "boolean" then
    return tostring (v)
  end
  return "null"
end

function bassAmount ()
  local amount = Settings.get_float (BASS_SETTING)
  if type (amount) ~= "number" or amount ~= amount then return BASS_DEFAULT end
  return math.max (0.0, math.min (1.2, amount))
end

-- The graph text with the bass amount in it. A graph without a "sum" node (one
-- replaced by an override) is sent as it is.
function graphText ()
  for _, n in ipairs (GRAPH.nodes or {}) do
    if n.name == "sum" and type (n.control) == "table" then
      n.control ["Gain 2"] = bassAmount ()
    end
  end
  return encode (GRAPH)
end

function speakerRouteActive (node)
  local dev_id = tonumber (node.properties ["device.id"])
  local cpd = tonumber (node.properties ["card.profile.device"])
  if dev_id == nil or cpd == nil then return NO_ROUTE_IS_SPEAKER, "no card" end
  local device = cutils.get_object_manager ("device"):lookup {
    Constraint { "bound-id", "=", dev_id, type = "gobject" } }
  if device == nil then return NO_ROUTE_IS_SPEAKER, "card not found" end
  for p in device:iterate_params ("Route") do
    local route = cutils.parseParam (p, "Route")
    if route and route.direction == "Output" and route.device == cpd then
      return SPEAKER_ROUTES [route.name] == true, route.name
    end
  end
  return false, "no active output route"   -- fail closed on real hardware
end

function evaluate (node)
  if GRAPH == nil or SINK == nil or node.properties ["node.name"] ~= SINK then
    return
  end
  local want, why = false, "setting is off"
  if Settings.get_boolean (SETTING) then
    want, why = speakerRouteActive (node)
  end
  publish ((want and "on " or "off ") .. tostring (why))
  local id = node.properties ["object.serial"]
  local text = want and graphText () or false
  if applied [id] == text then return end
  node:set_params ("Props", Pod.Object {
    "Spa:Pod:Object:Param:Props", "Props",
    params = Pod.Struct { KEY, text or Pod.None () }
  })
  applied [id] = text
  log:notice (node, (want and ("EQ requested, bass " .. bassAmount ()) or "EQ removed")
    .. " (" .. tostring (why) .. ")")
end

function evaluateAll ()
  for node in cutils.get_object_manager ("node"):iterate {
    Constraint { "node.name", "=", SINK } } do
    evaluate (node)
  end
end

SimpleEventHook {
  name = "macbook-kit/fuller-sound/node-added",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "node-added" },
      Constraint { "media.class", "=", "Audio/Sink" },
    },
  },
  execute = function (event) evaluate (event:get_subject ()) end
}:register ()

SimpleEventHook {
  name = "macbook-kit/fuller-sound/node-removed",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "node-removed" },
      Constraint { "media.class", "=", "Audio/Sink" },
    },
  },
  execute = function (event)
    -- The removed node's own properties are gone by now; the event keeps a copy.
    local props = event:get_properties ()
    if props ["node.name"] == SINK then
      applied [props ["object.serial"]] = nil
      publish ("no-output")
    end
  end
}:register ()

-- Fires on plug/unplug (route switch) and also on every volume change, so
-- evaluate() is a no-op unless the wanted state changed.
SimpleEventHook {
  name = "macbook-kit/fuller-sound/route-changed",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "device-params-changed" },
      Constraint { "event.subject.param-id", "=", "Route" },
    },
  },
  execute = function (event) evaluateAll () end
}:register ()

Settings.subscribe (SETTING, function () evaluateAll () end)
Settings.subscribe (BASS_SETTING, function () evaluateAll () end)

if GRAPH == nil or SINK == nil then
  log:warning ("macbook-kit.fuller-sound.graph or .match is missing; doing nothing")
else
  -- The sink may already exist when this script loads (its node-added
  -- event fired before the hooks above were registered).
  evaluateAll ()
end
