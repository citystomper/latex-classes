-- handout.lua -- margin column layout for handout.cls (LuaLaTeX).
--
-- Every piece of margin material (side note, caption, margin figure, ...)
-- is typeset into a box when it is called and stored here. At the call site
-- an invisible marker (user-defined whatsit) is left in the text. Just
-- before a page is shipped out, the page is searched for markers; their
-- vertical positions are the anchors of the stored boxes, which are then
-- arranged in the margin without overlaps and added to the page.
--
-- Rules:
--  * Pinned items (captions of text-column floats) are placed first, as
--    close to their anchor as possible.
--  * Blocks (full-width text and floats) keep the margin beside them free.
--  * Flexible items (notes) keep their order; they go down past whatever
--    is in the way, and if the margin overflows they are moved up again.
--    What still does not fit is carried over to the top of the next page.
--
-- Copyright (C) 2026 citystomper. LPPL 1.3c or later (see LICENSE).

handoutmargin = handoutmargin or {}
local M = handoutmargin

local USER_ID = 0x4C524D -- "LRM"
local KIND_ITEM, KIND_BLOCKSTART, KIND_BLOCKEND = 0, 1, 2

local HLIST   = node.id("hlist")
local VLIST   = node.id("vlist")
local RULE    = node.id("rule")
local GLUE    = node.id("glue")
local KERN    = node.id("kern")
local WHATSIT = node.id("whatsit")
local USERDEF = node.subtype("user_defined")

local items = {}         -- id -> {box, mode, offset, pinned}
local carried = {}       -- ids of flexible items moved to the next page
local block_open = false -- a full-width block runs on from the last page

local function warn(msg)
  texio.write_nl("term and log", "Class handout Warning: " .. msg)
  texio.write_nl("term and log", "")
end

-- ---- Interface for TeX ----------------------------------------------------

-- Store box register `reg` as item `id`. mode "base": the first baseline of
-- the box goes to the anchor; mode "top": the top of the box does.
-- offset (sp) moves it down.
function M.store(id, reg, mode, offset, pinned)
  local b = tex.getbox(reg)
  if not b then return end
  items[id] = { box = node.copy(b), mode = mode, offset = offset,
                pinned = pinned }
end

local function write_marker(value)
  local w = node.new(WHATSIT, USERDEF)
  w.user_id = USER_ID
  w.type = 100 -- integer
  w.value = value
  node.write(w)
end

function M.mark(id)    write_marker(id * 4 + KIND_ITEM) end
function M.blockstart() write_marker(KIND_BLOCKSTART) end
function M.blockend()   write_marker(KIND_BLOCKEND) end

-- ---- Finding the markers on a page -----------------------------------------

local walk_v, walk_h

-- head: list of a vlist `parent` whose top edge is at y = top.
walk_v = function(head, parent, top, found)
  local y = top
  local n = head
  while n do
    local id = n.id
    if id == HLIST then
      if n.list then walk_h(n.list, n, y + n.height, found) end
      y = y + n.height + n.depth
    elseif id == VLIST then
      if n.list then walk_v(n.list, n, y, found) end
      y = y + n.height + n.depth
    elseif id == RULE then
      y = y + n.height + n.depth
    elseif id == GLUE then
      y = y + node.effective_glue(n, parent)
    elseif id == KERN then
      y = y + n.kern
    elseif id == WHATSIT and n.subtype == USERDEF and n.user_id == USER_ID then
      found[#found + 1] = { value = n.value, y = y }
    end
    n = n.next
  end
end

-- head: list of an hlist `parent` whose baseline is at y = base.
walk_h = function(head, parent, base, found)
  local n = head
  while n do
    local id = n.id
    if id == HLIST then
      if n.list then walk_h(n.list, n, base + n.shift, found) end
    elseif id == VLIST then
      if n.list then walk_v(n.list, n, base + n.shift - n.height, found) end
    elseif id == WHATSIT and n.subtype == USERDEF and n.user_id == USER_ID then
      found[#found + 1] = { value = n.value, y = base }
    end
    n = n.next
  end
end

-- Distance from the top of box b to the baseline of its first line of
-- text. Lines may be wrapped in further boxes (the caption package puts a
-- caption into an hbox holding a vbox), so look inside them.
local GLYPH = node.id("glyph")
local DISC  = node.id("disc")
local fb_v, fb_h

fb_v = function(head, parent, top)
  local y = top
  local n = head
  while n do
    local id = n.id
    if id == HLIST then
      local r = n.list and fb_h(n.list, y + n.height)
      if r then return r end
      y = y + n.height + n.depth
    elseif id == VLIST then
      local r = n.list and fb_v(n.list, n, y)
      if r then return r end
      y = y + n.height + n.depth
    elseif id == RULE then
      if n.height + n.depth > 0 then return y + n.height end
    elseif id == GLUE then
      y = y + node.effective_glue(n, parent)
    elseif id == KERN then
      y = y + n.kern
    end
    n = n.next
  end
  return nil
end

fb_h = function(head, base)
  for n in node.traverse(head) do
    if n.id == GLYPH or n.id == DISC then return base end
  end
  for n in node.traverse(head) do
    local r
    if n.id == HLIST and n.list then
      r = fb_h(n.list, base + n.shift)
    elseif n.id == VLIST and n.list then
      r = fb_v(n.list, n, base + n.shift - n.height)
    elseif n.id == RULE and n.height + n.depth > 0 then
      r = base
    end
    if r then return r end
  end
  return nil
end

local function first_baseline(b)
  return (b.list and fb_v(b.list, b, 0)) or b.height
end

-- ---- Layout ----------------------------------------------------------------

local function height(b) return b.height + b.depth end

-- Move c down until [c, c+h] keeps `push` away from all obstacles.
local function avoid_down(c, h, obstacles, push)
  local moved = true
  while moved do
    moved = false
    for _, o in ipairs(obstacles) do
      if c < o.bottom + push and c + h + push > o.top then
        c = o.bottom + push
        moved = true
      end
    end
  end
  return c
end

-- Move c up until [c, c+h] keeps `push` away from all obstacles.
local function avoid_up(c, h, obstacles, push)
  local moved = true
  while moved do
    moved = false
    for _, o in ipairs(obstacles) do
      if c < o.bottom + push and c + h + push > o.top then
        c = o.top - push - h
        moved = true
      end
    end
  end
  return c
end

-- Place flexible items (in order) between top and bottom. Returns the
-- number of items that fit; positions are written to item.pos.
local function place_flexible(list, obstacles, top, bottom, push)
  local n = #list
  while n > 0 do
    -- down: each item at its anchor or below its predecessor
    -- If something is in the way, take the nearer free place: below it,
    -- or above it if the item still stays below its predecessor.
    local prev = -math.huge
    for i = 1, n do
      local it = list[i]
      local low = math.max(top, prev + push)
      local c = math.max(it.want, low)
      local down = avoid_down(c, it.h, obstacles, push)
      if down ~= c then
        local up = avoid_up(c, it.h, obstacles, push)
        if up >= low and c - up < down - c then down = up end
      end
      it.pos = down
      prev = down + it.h
    end
    -- up: pull items back above the bottom edge, keeping the order
    local limit = bottom
    for i = n, 1, -1 do
      local it = list[i]
      if it.pos + it.h <= limit then break end
      local c = avoid_up(limit - it.h, it.h, obstacles, push)
      it.pos = c
      limit = c - push
    end
    -- compact: the up pass may have pressed items against the bottom
    -- edge; move each as close to its anchor as order and obstacles allow
    prev = -math.huge
    for i = 1, n do
      local it = list[i]
      local c = avoid_down(math.max(it.want, top, prev + push), it.h,
                           obstacles, push)
      if c < it.pos then it.pos = c end
      prev = it.pos + it.h
    end
    local ok = true
    for i = 1, n do
      if list[i].pos < top then ok = false break end
    end
    if ok then return n end
    n = n - 1 -- the last item goes to the next page
  end
  return 0
end

-- Split vlist b between two of its lines so that the first part is at
-- most `avail` high. Returns head and tail boxes, or nil if not even the
-- first line fits or b has no second line.
local PENALTY = node.id("penalty")
local function split_box(b, avail)
  local y, cut = 0, nil
  local n = b.list
  while n do
    local id = n.id
    if id == HLIST or id == VLIST or id == RULE then
      y = y + n.height + n.depth
      if y > avail then break end
      if id == HLIST then cut = n end
    elseif id == GLUE then
      y = y + node.effective_glue(n, b)
    elseif id == KERN then
      y = y + n.kern
    end
    n = n.next
  end
  if not cut or not cut.next then return nil end
  local rest = cut.next
  cut.next, rest.prev = nil, nil
  -- no glue, kerns or penalties at the top of the continuation
  while rest and (rest.id == GLUE or rest.id == KERN or rest.id == PENALTY) do
    local nx = rest.next
    node.free(rest)
    rest = nx
  end
  if not rest then return nil end
  rest.prev = nil
  local head = node.vpack(b.list)
  local tail = node.vpack(rest)
  b.list = nil
  node.free(b)
  return head, tail
end

local nextid = 2^30 -- ids for continuations of split items

-- Build a zero-size overlay holding the placed boxes and put it at the top
-- of the page.
local function add_overlay(page, placed, xoff)
  if #placed == 0 then return end
  local k = node.new(KERN)
  k.kern = xoff
  local head, tail = k, k
  -- (packed with vpack/hpack so that the boxes get a proper direction)
  for _, p in ipairs(placed) do
    local kk = node.new(KERN)
    kk.kern = p.pos
    kk.next = p.box
    p.box.prev = kk
    p.box.next = nil
    local v = node.vpack(kk)
    v.width, v.height, v.depth = 0, 0, 0
    tail.next = v
    v.prev = tail
    tail = v
  end
  local h = node.hpack(head)
  h.width, h.height, h.depth = 0, 0, 0
  page.list = node.insert_before(page.list, page.list, h)
end

-- Called before page box `reg` is shipped out. All dimensions in sp,
-- measured from the top/left edge of the box.
function M.shipout(reg, top, bottom, xoff, push)
  local page = tex.getbox(reg)
  if not page or page.id ~= VLIST then return end
  local found = {}
  walk_v(page.list, page, 0, found)
  -- by position; markers on the same line keep their order in the text
  for i, f in ipairs(found) do f.i = i end
  table.sort(found, function(a, b)
    if a.y ~= b.y then return a.y < b.y end
    return a.i < b.i
  end)

  -- full-width blocks
  local obstacles = {}
  local bstart = block_open and top or nil
  for _, f in ipairs(found) do
    local kind = f.value % 4
    if kind == KIND_BLOCKSTART then
      bstart = f.y
    elseif kind == KIND_BLOCKEND and bstart then
      obstacles[#obstacles + 1] = { top = bstart, bottom = f.y }
      bstart = nil
    end
  end
  if bstart then
    obstacles[#obstacles + 1] = { top = bstart, bottom = bottom }
    block_open = true
  else
    block_open = false
  end

  -- items anchored on this page
  local pinned, flexible = {}, {}
  for _, id in ipairs(carried) do
    local it = items[id]
    if it then
      flexible[#flexible + 1] = { id = id, it = it, want = top,
                                  h = height(it.box) }
    end
  end
  carried = {}
  for _, f in ipairs(found) do
    if f.value % 4 == KIND_ITEM then
      local id = f.value // 4
      local it = items[id]
      if it then
        local want = f.y + it.offset
        if it.mode == "base" then want = want - first_baseline(it.box) end
        local e = { id = id, it = it, want = want, h = height(it.box) }
        if it.pinned then pinned[#pinned + 1] = e
        else flexible[#flexible + 1] = e end
      end
    end
  end

  -- pinned items: at their anchor, below each other, inside the page
  local placed = {}
  local prev = -math.huge
  for _, e in ipairs(pinned) do
    local c = math.max(e.want, prev + push)
    c = avoid_down(c, e.h, obstacles, push)
    if c + e.h > bottom then c = math.max(top, bottom - e.h) end
    e.pos = c
    prev = c + e.h
    placed[#placed + 1] = e
  end
  for _, e in ipairs(pinned) do
    obstacles[#obstacles + 1] = { top = e.pos, bottom = e.pos + e.h }
  end

  -- flexible items
  local fit = place_flexible(flexible, obstacles, top, bottom, push)
  local continuation
  local e = flexible[fit + 1]
  if e and (e.h > bottom - top or e.it.continued) then
    -- Taller than the whole margin (or the rest of such an item), so it
    -- may never fit as a whole: fill the free space after the last placed
    -- item and continue on the next page.
    local start = top
    if fit > 0 then
      start = flexible[fit].pos + flexible[fit].h + push
    end
    start = avoid_down(start, 1, obstacles, push)
    local stop = bottom
    for _, o in ipairs(obstacles) do
      if o.top >= start and o.top - push < stop then stop = o.top - push end
    end
    local head, tail = split_box(e.it.box, stop - start)
    if head then
      e.it.box, e.h, e.pos = head, height(head), start
      fit = fit + 1
      continuation = nextid
      nextid = nextid + 1
      items[continuation] = { box = tail, mode = "top", offset = 0,
                              pinned = false, continued = true }
    elseif fit == 0 and #found == 0 then
      warn("margin item " .. e.id .. " is taller than the margin and "
        .. "cannot be split; it runs over the bottom edge")
      e.pos = top
      fit = 1
    end
  end
  if continuation then carried[#carried + 1] = continuation end
  for i = 1, #flexible do
    local f = flexible[i]
    if i <= fit then
      placed[#placed + 1] = f
    else
      carried[#carried + 1] = f.id
    end
  end

  for _, e in ipairs(placed) do
    e.box = e.it.box
    items[e.id] = nil
  end
  add_overlay(page, placed, xoff)
end

-- Margin material still waiting for a page.
function M.pending()
  return #carried > 0
end

-- At the end of the document: report what never made it onto a page.
function M.finish()
  if #carried > 0 then
    warn(#carried .. " margin item(s) did not fit on the last page and "
      .. "are missing; add \\clearpage or shorten the notes")
  end
end

return M
