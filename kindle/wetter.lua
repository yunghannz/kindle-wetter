-- Wetterdisplay für den Kindle: holt Open-Meteo-Daten und zeichnet sie mit FBInk.
-- Aufruf: luajit wetter.lua --url      (gibt die Abfrage-URL aus)
--         luajit wetter.lua datei.csv  (zeichnet aus der Datei)

local LAT, LON = "52.52", "13.41" -- Berlin-Mitte
local HOURS = 18
local FBINK = os.getenv("FBINK") or "/var/local/kmc/kindlepw2/bin/fbink"
local FONTS = os.getenv("WETTER_FONTS") or "/usr/java/lib/fonts"
local TERMINE = os.getenv("WETTER_TERMINE") or "/var/local/wetter/termine.txt"
local DRAW = os.getenv("WETTER_DRAW") or "/tmp/wetter-draw.sh"
local VARIANTE = os.getenv("WETTER_VARIANTE") or "A"
local REG = FONTS .. "/Amazon-Ember-Regular.ttf"
local BOLD = FONTS .. "/Amazon-Ember-Bold.ttf"
local NBSP = "\194\160"
local ICONS = os.getenv("WETTER_ICONS") or "/var/local/wetter/lucide.ttf"

-- Lucide-Icons, die wetter.lua und termine.txt verwenden (Name -> Codepoint)
local GLYPH = {
  sun = 0xe178, ["cloud-sun"] = 0xe216, cloud = 0xe088, ["cloud-fog"] = 0xe214,
  ["cloud-drizzle"] = 0xe08a, ["cloud-rain"] = 0xe08e, ["cloud-snow"] = 0xe090,
  ["cloud-lightning"] = 0xe08c, snowflake = 0xe165, umbrella = 0xe199,
  ["tree-pine"] = 0xe2f4, luggage = 0xe2ca, plane = 0xe1de, school = 0xe3e3,
  backpack = 0xe2c8, ["mountain-snow"] = 0xe232, tent = 0xe227, gift = 0xe0e1,
  sunrise = 0xe179, sunset = 0xe17a, sailboat = 0xe37e, palmtree = 0xe281, calendar = 0xe063, ["party-popper"] = 0xe343, cake = 0xe344,
}
local function utf8char(c)
  if c < 0x800 then return string.char(0xC0 + math.floor(c / 64), 0x80 + c % 64) end
  return string.char(0xE0 + math.floor(c / 4096), 0x80 + math.floor(c / 64) % 64, 0x80 + c % 64)
end
local function glyph(name) return GLYPH[name] and utf8char(GLYPH[name]) end

local URL = "https://api.open-meteo.com/v1/forecast?latitude=" .. LAT .. "&longitude=" .. LON
  .. "&timezone=Europe%2FBerlin&current=temperature_2m"
  .. "&hourly=temperature_2m,apparent_temperature,precipitation,precipitation_probability,weather_code"
  .. "&forecast_hours=" .. HOURS .. "&format=csv"

if arg[1] == "--url" then print(URL) os.exit(0) end

-- Daten holen ----------------------------------------------------------------

local function fetch()
  if arg[1] then
    local f = assert(io.open(arg[1]))
    local s = f:read("*a"); f:close(); return s
  end
  local p = io.popen("curl -s -m 30 '" .. URL .. "'")
  local s = p:read("*a"); p:close()
  return s
end

local function parse(csv)
  local blocks, cur = {}, nil
  for line in (csv .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r", "")
    if line == "" then cur = nil
    else
      if not cur then cur = {}; table.insert(blocks, cur) end
      table.insert(cur, line)
    end
  end
  local now, rows
  for _, b in ipairs(blocks) do
    if b[1]:find("apparent_temperature") then
      rows = {}
      for i = 2, #b do
        local t, temp, feel, mm, prob, code = b[i]:match("^([^,]+),([^,]*),([^,]*),([^,]*),([^,]*),([^,]*)")
        if t then
          table.insert(rows, {
            time = t, hour = tonumber(t:sub(12, 13)),
            temp = tonumber(temp), feel = tonumber(feel),
            mm = tonumber(mm) or 0, prob = tonumber(prob) or 0, code = tonumber(code) or 0,
          })
        end
      end
    elseif b[1]:find("^time,temperature_2m") and #b == 2 then
      now = b[2]:match("^([^,]+)")
    end
  end
  return now, rows
end

-- Auswertung -----------------------------------------------------------------

local WEEKDAYS = { "Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag" }
local MONTHS = { "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August",
  "September", "Oktober", "November", "Dezember" }

local function isSnow(code) return (code >= 71 and code <= 77) or code == 85 or code == 86 end
local function wet(r) return r.mm >= 0.1 end

local function intensity(mm)
  if mm < 0.1 then return nil end
  if mm < 1 then return "leicht" end
  if mm < 4 then return "mäßig" end
  return "stark"
end

local function joinList(items)
  if #items == 1 then return items[1] end
  return table.concat(items, ", ", 1, #items - 1) .. " und " .. items[#items]
end

local function round(x) return math.floor(x + 0.5) end
local function uhr(h) return h == 0 and "Mitternacht" or (h .. NBSP .. "Uhr") end

-- Was anziehen? Betrachtet die nächsten 12 Stunden.
local function headline(rows)
  local n = math.min(12, #rows)
  local feel, maxmm, anyWet, snow = 99, 0, false, false
  for i = 1, n do
    local r = rows[i]
    feel = math.min(feel, r.feel or r.temp)
    maxmm = math.max(maxmm, r.mm)
    if wet(r) then anyWet = true; snow = snow or isSnow(r.code) end
  end
  local items
  if feel <= 0 then items = { "Dicke Jacke", "Mütze", "Handschuhe" }
  elseif feel <= 8 then items = { "Winterjacke" }
  elseif feel <= 14 then items = { "Jacke" }
  elseif feel <= 19 then items = { "Pulli oder leichte Jacke" }
  else items = { "T-Shirt" } end
  if maxmm >= 0.3 and not snow then
    table.insert(items, "Schirm")
    return joinList(items) .. "."
  elseif anyWet and not snow then
    return joinList(items) .. ", vielleicht Schirm."
  end
  return joinList(items) .. "."
end

-- Wann regnet es? Fasst zusammenhängende Stunden zusammen.
local function rainSentence(rows)
  local periods, p = {}, nil
  for i, r in ipairs(rows) do
    if wet(r) then
      if not p then p = { from = i, to = i, peak = i }; table.insert(periods, p) end
      p.to = i
      if r.mm > rows[p.peak].mm then p.peak = i end
    else p = nil end
  end
  if #periods == 0 then
    local last = rows[#rows]
    local morgen = last.hour < rows[1].hour and "morgen " or ""
    return "Trocken bis " .. morgen .. uhr((last.hour + 1) % 24) .. "."
  end
  local anySnow = false
  for _, r in ipairs(rows) do if wet(r) and isSnow(r.code) then anySnow = true end end
  local word = anySnow and "Schnee" or "Regen"
  local parts = {}
  for k = 1, math.min(2, #periods) do
    local q = periods[k]
    local a, b = rows[q.from].hour, (rows[q.to].hour + 1) % 24
    local s
    if q.from == 1 then s = "jetzt bis " .. uhr(b)
    elseif q.from == q.to then s = "um " .. uhr(a)
    else s = "von " .. a .. " bis " .. uhr(b) end
    -- Stunden mit mehr als leichtem Regen benennen
    local sf, st, strong = nil, nil, "mäßig"
    for i = q.from, q.to do
      local w = intensity(rows[i].mm)
      if w ~= "leicht" then
        sf = sf or i; st = i
        if w == "stark" then strong = "stark" end
      end
    end
    if q.from == q.to then
      s = (intensity(rows[q.from].mm) == "leicht") and ("kurz um " .. uhr(a)) or (s .. " " .. strong)
    elseif sf == st and sf then
      s = s .. ", um " .. uhr(rows[sf].hour) .. " " .. strong
    elseif sf then
      s = s .. ", von " .. rows[sf].hour .. " bis " .. uhr((rows[st].hour + 1) % 24) .. " " .. strong
    end
    table.insert(parts, s)
  end
  local text = word .. " " .. table.concat(parts, ", dann ")
  if #periods > 2 then text = text .. " und später noch mal" end
  return text .. "."
end

-- Ein Icon für die nächsten 12 Stunden: Niederschlag vor Bewölkung
local function weatherIcon(rows)
  local n = math.min(12, #rows)
  local maxmm, snow, storm, counts = 0, false, false, { sun = 0, ["cloud-sun"] = 0, cloud = 0, ["cloud-fog"] = 0 }
  for i = 1, n do
    local r = rows[i]
    if wet(r) then
      maxmm = math.max(maxmm, r.mm)
      snow = snow or isSnow(r.code)
    end
    storm = storm or r.code >= 95
    local c = r.code
    local k = c <= 1 and "sun" or c == 2 and "cloud-sun" or (c == 45 or c == 48) and "cloud-fog" or "cloud"
    counts[k] = counts[k] + 1
  end
  if storm then return "cloud-lightning" end
  if snow then return "cloud-snow" end
  if maxmm >= 0.3 then return "cloud-rain" end
  if maxmm > 0 then return "cloud-drizzle" end
  local best, bn = "cloud", -1
  for _, k in ipairs { "sun", "cloud-sun", "cloud-fog", "cloud" } do
    if counts[k] > bn then best, bn = k, counts[k] end
  end
  return best
end

-- Erster Regenabschnitt als Satz: "Mäßiger Regen von 14 bis 18 Uhr."
local function firstRainSentence(rows)
  local first
  for i, r in ipairs(rows) do if wet(r) then first = i; break end end
  if not first then return nil end
  local last, peak, snow = first, 0, false
  while rows[last] and wet(rows[last]) do
    peak = math.max(peak, rows[last].mm); snow = snow or isSnow(rows[last].code); last = last + 1
  end
  local strength = peak < 1 and "Leichter" or peak < 4 and "Mäßiger" or peak < 10 and "Kräftiger" or "Starker"
  local what = strength .. (snow and " Schnee" or " Regen")
  if peak >= 10 and not snow then what = "Starkregen" end
  local endH = rows[last] and uhr(rows[last].hour)
  if first == 1 then
    return endH and (what .. " bis " .. endH .. ".") or (what .. ", hält den ganzen Tag an.")
  elseif first <= 13 then
    local a = rows[first].hour
    return endH and (what .. " von " .. a .. " bis " .. endH .. ".") or (what .. " ab " .. uhr(a) .. ".")
  end
  return "Trocken bis " .. uhr(rows[first].hour) .. ", dann " .. what:sub(1, 1):lower() .. what:sub(2) .. "."
end

local function tempSentence(rows)
  local n = math.min(12, #rows)
  local lo, hi, feel = 99, -99, 99
  for i = 1, n do
    lo = math.min(lo, rows[i].temp); hi = math.max(hi, rows[i].temp)
    feel = math.min(feel, rows[i].feel or rows[i].temp)
  end
  lo, hi, feel = round(lo), round(hi), round(feel)
  local s = (lo == hi) and (lo .. " Grad") or (lo .. " bis " .. hi .. " Grad")
  if feel < lo then s = s .. ", gefühlt " .. feel end
  return s
end

local function dateLine(now)
  local y, m, d = now:match("^(%d+)-(%d+)-(%d+)")
  local t = os.time { year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }
  local wd = os.date("*t", t).wday
  return WEEKDAYS[wd] .. ", " .. tonumber(d) .. ". " .. MONTHS[tonumber(m)]
end

-- Countdowns aus termine.txt: "JJJJ-MM-TT bis ..." oder "jährlich MM-TT bis ..."
local function countdowns(now, max)
  local f = io.open(TERMINE)
  if not f then return {} end
  local y, m, d = now:match("^(%d+)-(%d+)-(%d+)")
  y = tonumber(y)
  local function day(yy, mm, dd) return os.time { year = yy, month = mm, day = dd, hour = 12 } end
  local today = day(y, tonumber(m), tonumber(d))
  local list = {}
  for line in f:lines() do
    local t, label
    local pinned = line:match("^%s*!") ~= nil      -- "!" am Anfang: immer anzeigen
    line = line:gsub("^%s*!%s*", "")
    local ty, tm, td, rest = line:match("^%s*(%d%d%d%d)-(%d%d)-(%d%d)%s+(.-)%s*$")
    if ty then
      t, label = day(tonumber(ty), tonumber(tm), tonumber(td)), rest
    else
      local rm, rd, rrest = line:match("^%s*jährlich%s+(%d%d)-(%d%d)%s+(.-)%s*$")
      if rm then
        t = day(y, tonumber(rm), tonumber(rd))
        if t < today then t = day(y + 1, tonumber(rm), tonumber(rd)) end
        label = rrest
      end
    end
    local icon
    if label then
      local l2, ic = label:match("^(.-)%s*%[([%w%-]+)%]$")
      if l2 then label, icon = l2, ic end
    end
    if t then
      local days = math.floor((t - today) / 86400 + 0.5)
      if days >= 0 then table.insert(list, { days = days, label = label, icon = icon, pinned = pinned }) end
    end
  end
  f:close()
  table.sort(list, function(a, b) return a.days < b.days end)
  -- Zu viele: von hinten die nicht festgesetzten Termine streichen
  for i = #list, 1, -1 do
    if #list <= max then break end
    if not list[i].pinned then table.remove(list, i) end
  end
  while #list > max do table.remove(list) end
  return list
end

-- "bis zum Urlaub" -> "Urlaub", für den Tag selbst
local function bare(label)
  return (label:gsub("^bis%s+", ""):gsub("^zum%s+", ""):gsub("^zur%s+", ""):gsub("^zu den%s+", ""))
end

local function countText(c)
  if c.days == 0 then return "Heute", bare(c.label) end
  if c.days == 1 then return "Morgen", bare(c.label) end
  return tostring(c.days), "Tage " .. c.label
end

-- Tageslicht in Minuten für einen Tag des Jahres (Sonnenmitte bei -0,833°)
local function daylight(doy)
  local rad = math.pi / 180
  local phi = tonumber(LAT) * rad
  local decl = 23.44 * rad * math.sin(2 * math.pi * (284 + doy) / 365)
  local c = (math.sin(-0.833 * rad) - math.sin(phi) * math.sin(decl)) / (math.cos(phi) * math.cos(decl))
  c = math.max(-1, math.min(1, c))
  return 2 * math.acos(c) / rad / 15 * 60
end

local function minutes(n)
  local h, m = math.floor(n / 60), n % 60
  local parts = {}
  if h > 0 then table.insert(parts, h == 1 and "1 Stunde" or (h .. " Stunden")) end
  if m > 0 or h == 0 then table.insert(parts, m == 1 and "1 Minute" or (m .. " Minuten")) end
  return table.concat(parts, " ")
end

-- Heutiges Tageslicht, Satz im Vergleich zur letzten Sonnenwende, Anteil zwischen kürzestem und längstem Tag
local function daylightInfo(now)
  local y, m, d = now:match("^(%d+)-(%d+)-(%d+)")
  local doy = os.date("*t", os.time { year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }).yday
  local minD, maxD, lo, hi = 1, 1, 1e9, -1
  for i = 1, 365 do
    local l = daylight(i)
    if l < lo then lo, minD = l, i end
    if l > hi then hi, maxD = l, i end
  end
  local today = daylight(doy)
  local rising = doy < maxD or doy >= minD
  -- Vergleich mit gestern; um die Sonnenwende sind es nur Sekunden
  local delta = (today - daylight(doy == 1 and 365 or doy - 1)) * 60
  local word = delta >= 0 and " mehr Licht als gestern" or " weniger Licht als gestern"
  local sec = math.floor(math.abs(delta) + 0.5)
  local big, label
  if doy == minD then big, label = "Heute", "kürzester Tag des Jahres"
  elseif doy == maxD then big, label = "Heute", "längster Tag des Jahres"
  elseif sec < 60 then big, label = tostring(math.max(1, sec)), (sec == 1 and "Sekunde" or "Sekunden") .. word
  else
    local mins = math.floor(sec / 60 + 0.5)
    big, label = tostring(mins), (mins == 1 and "Minute" or "Minuten") .. word
  end
  return big, label, (today - lo) / (hi - lo), rising and "sunrise" or "sunset"
end

local function battery()
  local p = io.popen("lipc-get-prop com.lab126.powerd battLevel 2>/dev/null")
  local s = p and p:read("*a") or ""; if p then p:close() end
  return tonumber(s)
end

-- Zeichnen ---------------------------------------------------------------------

local W, H = 1072, 1448
local M, GAP, PAD = 48, 24, 40          -- Außenrand, Abstand zwischen Kästen, Innenabstand
local BOX = "GRAYE"
-- Schriftgrößen-Skala (Faktor ~1,3): 30, 40, 52, 68, 88, 112
local S1, S2, S3, S4, S5, S6 = 30, 40, 52, 68, 88, 112

local cmds = {}
local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function text(s, opts)
  local font = opts.font or (opts.bold and BOLD or REG)
  table.insert(cmds, string.format("%s -q -b -O %s -t regular=%s,px=%d,top=%d,left=%d,right=%d %s",
    FBINK, opts.color and ("-C " .. opts.color) or "", font, opts.px, opts.top, opts.left,
    opts.right or M + PAD, q(s)))
end
local function rect(left, top, width, height, color)
  table.insert(cmds, string.format("%s -q -b -k top=%d,left=%d,width=%d,height=%d -B %s",
    FBINK, top, left, width, height, color))
end

-- Höhe und Breite eines Texts bei gegebener Größe und verfügbarer Breite
local function measure(s, px, bold, left, right)
  local p = io.popen(string.format("%s -q -l -t regular=%s,px=%d,top=0,left=%d,right=%d,compute %s",
    FBINK, bold and BOLD or REG, px, left or M + PAD, right or M + PAD, q(s)))
  local out = p:read("*a"); p:close()
  return tonumber(out:match("bbox_height=(%d+)")) or px, tonumber(out:match("bbox_width=(%d+)")) or 0
end

local function hourRows(rows)
  local show = {}
  for i, r in ipairs(rows) do
    if wet(r) then for j = math.max(1, i - 2), math.min(#rows, i + 2) do show[j] = true end end
  end
  local list = {}
  for i = 1, #rows do if show[i] then table.insert(list, i) end end
  return list
end

local function render(now, rows)
  local X = M + PAD                       -- Textkante innen
  local list = hourRows(rows)
  local dry = #list == 0
  table.insert(cmds, FBINK .. " -q -b -k -B WHITE")

  -- Kopfzeile außerhalb der Kästen
  text(dateLine(now), { px = 30, top = 44, left = X, color = "GRAY7" })
  local stand = os.getenv("WETTER_STAND")
  local foot = "Stand " .. ((stand and stand ~= "") and stand or now:sub(12, 16))
  local batt = battery()
  if batt and batt <= 20 then foot = foot .. ", Akku " .. batt .. " %" end
  local _, fw = measure(foot, 30, false, 0, 0)
  text(foot, { px = 30, top = 44, left = W - X - fw, right = 0, color = "GRAY7" })

  local top = 100

  -- Wetterkasten, so hoch wie sein Inhalt
  local headPx, subPx = dry and S6 or S5, S2
  local head = headline(rows)
  local sub = tempSentence(rows) .. ".\n" .. (dry and rainSentence(rows) or firstRainSentence(rows))
  local wi = glyph(weatherIcon(rows))
  local SX = X + S3 + 16                 -- Temperaturzeilen rücken hinter das Wetter-Icon
  local hh = measure(head, headPx, true)
  local ops = {}                          -- erst messen, dann Kasten, dann Inhalt
  local y = top + PAD
  table.insert(ops, function()
    text(head, { px = headPx, top = top + PAD, left = X, bold = true })
  end)
  do
    local iy = y + hh + (dry and 24 or 16)
    table.insert(ops, function() text(wi, { px = S3, top = iy - math.floor((S3 - subPx) / 2), left = X, font = ICONS, color = "GRAY4" }) end)
  end
  y = y + hh + (dry and 24 or 16)
  for line in sub:gmatch("[^\n]+") do
    local ly = y
    table.insert(ops, function() text(line, { px = subPx, top = ly, left = SX, color = "GRAY6" }) end)
    y = y + measure(line, subPx, false, SX) + 8
  end

  if not dry then
    -- Regen wie im iPhone-Widget: geglättete Kurve der nächsten 18 Stunden
    -- über die ganze Breite, mit Linien bei 1 und 4 mm. Der Satz dazu steht unter der Überschrift.
    y = y + 40
    local CH = 180                          -- Kurvenhöhe
    local cx0, cx1 = X, W - X - 100         -- rechts Platz für "mäßig" und "kräftig"
    local base = y + CH
    local pts = {}
    for i = 1, #rows do pts[i] = rows[i].mm end
    local n = #pts
    local function yOf(mm) return base - math.floor(math.sqrt(math.min(math.max(mm, 0), 10) / 10) * CH) end
    -- Catmull-Rom zwischen den Stundenwerten
    local function at(t)
      local i = math.floor(t); local f = t - i
      local function p(k) return pts[math.max(1, math.min(n, k + 1))] end
      local p0, p1, p2, p3 = p(i - 1), p(i), p(i + 1), p(i + 2)
      local v = 0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f
        + (-p0 + 3 * p1 - 3 * p2 + p3) * f * f * f)
      return math.max(0, v)
    end
    local COL = 2
    table.insert(ops, function()
      for _, l in ipairs { { 1, "mäßig" }, { 4, "kräftig" } } do
        local ly = yOf(l[1])
        rect(cx0, ly, cx1 - cx0, 2, "GRAYB")
        text(l[2], { px = S1, top = ly - math.floor(S1 / 2), left = cx1 + 12, right = 0, color = "GRAY7" })
      end
      for x = cx0, cx1 - COL, COL do
        local v = at((x - cx0) / (cx1 - cx0) * (n - 1))
        local v2 = at((x + COL - cx0) / (cx1 - cx0) * (n - 1))
        if v >= 0.05 or v2 >= 0.05 then
          -- Fläche bis zur Kurve, darauf eine durchgehende Linie: jede Spalte überbrückt
          -- den Höhenunterschied zur nächsten, damit an steilen Stellen keine Lücken entstehen
          local ya, yb = math.min(yOf(v), base - 4), math.min(yOf(v2), base - 4)
          local ty, tb = math.min(ya, yb), math.max(ya, yb)
          rect(x, ty, COL, base - ty, "GRAYA")
          rect(x, ty, COL, tb - ty + 4, "GRAY2")
        end
      end
      rect(cx0, base, cx1 - cx0, 2, "GRAY8")
      text("jetzt", { px = S1, top = base + 10, left = cx0, color = "GRAY6" })
      for i = 2, n - 1 do
        if rows[i].hour % 3 == 0 then
          local lab = tostring(rows[i].hour)
          local _, tw = measure(lab, S1, false, 0, 0)
          local lx = cx0 + math.floor((i - 1) / (n - 1) * (cx1 - cx0)) - math.floor(tw / 2)
          if lx > cx0 + 80 and lx + tw <= cx1 then
            text(lab, { px = S1, top = base + 10, left = lx, right = 0, color = "GRAY6" })
          end
        end
      end
    end)

    y = base + 10 + S1
  end
  local weatherH = y - 8 + PAD - top
  rect(M, top, W - 2 * M, weatherH, BOX)
  for _, f in ipairs(ops) do f() end

  -- Kacheln im restlichen Platz (Bento): Tageslicht und Countdowns in zwei Spalten.
  -- Der nächste Termin bekommt die große Kachel links, wenn zwei Reihen Platz haben.
  local numPx, heroPx, labPx = S4, S6, S2
  local ctop = top + weatherH + GAP
  local avail = H - M - ctop
  local minRow = numPx + 8 + 2 * labPx + 2 * PAD
  local rows = math.max(0, math.min(3, math.floor((avail + GAP) / (minRow + GAP))))
  -- Nicht mehr Reihen als Kacheln da sind, sonst bleibt unten eine Lücke.
  -- Ohne Termine füllt das Tageslicht den Platz allein.
  -- So viele Termine holen, wie Kacheln Platz haben, damit festgesetzte ("!") nicht wegfallen
  local cap = rows >= 3 and 4 or rows
  local cds = countdowns(now, cap)
  rows = math.min(rows, #cds <= 1 and 1 or #cds == 2 and 2 or 3)
  local colW = math.floor((W - 2 * M - GAP) / 2)
  local lnum, ltext, lshare, licon = daylightInfo(now)

  local function tile(x, y, w, h, big, label, icon, px, dark)
    rect(x, y, w, h, dark and "GRAY2" or BOX)
    local fg = dark and "WHITE" or nil
    local right = W - (x + w) + PAD
    local lh = measure(label, labPx, false, x + PAD, right)
    local ty = y + h - PAD - lh - 8 - px
    if icon and glyph(icon) then
      text(glyph(icon), { px = S3, top = y + PAD, left = x + w - PAD - S3, right = 0, font = ICONS,
        color = dark and "WHITE" or "GRAY4" })
    end
    text(big, { px = px, top = ty, left = x + PAD, right = right, bold = true, color = fg })
    text(label, { px = labPx, top = ty + px + 8, left = x + PAD, right = right, color = fg })
  end
  local function cdTile(c, x, y, w, h, px)
    local big, label = countText(c)
    tile(x, y, w, h, big, label, c.icon, px, c.days == 0)
  end
  local function lightTile(x, y, w, h, px)
    tile(x, y, w, h, lnum, ltext, licon, px or numPx, false)
  end

  if rows > 0 then
    local rh = math.floor((avail - GAP * (rows - 1)) / rows)
    local L, R = M, M + colW + GAP
    local fullW = W - 2 * M
    if rows == 1 then
      -- hohe Kacheln (wenige Termine) bekommen die große Zahl, der Termin steht links
      local px = rh >= 2 * minRow + GAP and heroPx or numPx
      if cds[1] then cdTile(cds[1], L, ctop, colW, rh, px); lightTile(R, ctop, colW, rh, px)
      else lightTile(L, ctop, fullW, rh, px) end
    else
      local tall = 2 * rh + GAP
      if cds[1] then
        cdTile(cds[1], L, ctop, colW, tall, heroPx)
        if cds[2] then
          lightTile(R, ctop, colW, rh)
          cdTile(cds[2], R, ctop + rh + GAP, colW, rh, numPx)
        else lightTile(R, ctop, colW, tall) end
      else lightTile(L, ctop, fullW, tall) end
      if rows == 3 then
        local y3 = ctop + 2 * (rh + GAP)
        if cds[4] then
          cdTile(cds[3], L, y3, colW, rh, numPx); cdTile(cds[4], R, y3, colW, rh, numPx)
        elseif cds[3] then cdTile(cds[3], L, y3, fullW, rh, numPx) end
      end
    end
  end

  table.insert(cmds, FBINK .. " -q -s -f")
  local sh = io.open(DRAW, "w")
  sh:write(table.concat(cmds, "\n"), "\n"); sh:close()
  return os.execute("sh '" .. DRAW .. "'")
end

local csv = fetch()
local now, rows = parse(csv or "")
if not now or not rows or #rows == 0 then
  io.stderr:write("Keine Wetterdaten\n")
  os.exit(1)
end
render(now, rows)
