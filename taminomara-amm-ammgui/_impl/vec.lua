local class = require "ammcore.class"

--- Vector implementation.
local ns = {}

--- A pure lua implementation of vector with two coordinates.
---
--- At the moment, FIN's `Vector2D` has some performance issues, so we use
--- our own implementation.
---
--- Supported operations:
---
--- - adding, subtracting two vectors,
--- - multiplying, dividing by constant.
---
--- @class ammgui.Vec2: ammcore.class.Base, Vector2D
--- @operator add(ammgui.Vec2, ammgui.Vec2): ammgui.Vec2
--- @operator sub(ammgui.Vec2, ammgui.Vec2): ammgui.Vec2
--- @operator mul(ammgui.Vec2, number): ammgui.Vec2
--- @operator div(ammgui.Vec2, number): ammgui.Vec2
--- @operator idiv(ammgui.Vec2, number): ammgui.Vec2
--- @operator unm(ammgui.Vec2): ammgui.Vec2
--- @operator eq(ammgui.Vec2, ammgui.Vec2): boolean
ns.Vec2 = class.create("Vec2")

--- !doctype classmethod
--- @param x number
--- @param y number
function ns.Vec2:__init(x, y)
    --- @type number
    self.x = x

    --- @type number
    self.y = y
end

--- Create a vector from table in-place.
---
--- The passed table becomes a vector instance.
---
--- !doctype classmethod
--- @param t { x: number, y: number }
--- @return ammgui.Vec2
function ns.Vec2:FromTable(t)
    return setmetatable(t, self.__class)
end

--- Create a vector from FIN's `Vector2D`.
---
--- !doctype classmethod
--- @param t Vector2D
--- @return ammgui.Vec2
function ns.Vec2:FromV2(t)
    return ns.Vec2(t.x, t.y)
end

function ns.Vec2.__add(lhs, rhs)
    return ns.Vec2(lhs.x + rhs.x, lhs.y + rhs.y)
end

function ns.Vec2.__sub(lhs, rhs)
    return ns.Vec2(lhs.x - rhs.x, lhs.y - rhs.y)
end

function ns.Vec2.__mul(lhs, rhs)
    return ns.Vec2(lhs.x * rhs, lhs.y * rhs)
end

function ns.Vec2.__div(lhs, rhs)
    return ns.Vec2(lhs.x / rhs, lhs.y / rhs)
end

function ns.Vec2.__idiv(lhs, rhs)
    return ns.Vec2(lhs.x // rhs, lhs.y // rhs)
end

function ns.Vec2.__unm(lhs)
    return ns.Vec2(-lhs.x, -lhs.y)
end

function ns.Vec2.__eq(lhs, rhs)
    return lhs.x == rhs.x and lhs.y == rhs.y
end

return ns
