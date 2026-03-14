local node = require "ammgui._impl.component.node"
local func = require "ammgui._impl.component.func"
local list = require "ammgui._impl.component.list"
local fun = require "ammcore.fun"
-- local canvas = require "ammgui.component.block.canvas"
local bootloader = require "ammcore.bootloader"
local class      = require "ammcore.class"
local canvas     = require "ammgui._impl.component.canvas"
local api        = require "ammgui.api"

--- Lightweight DOM structure.
---
--- AmmGui uses react-like shadow DOM approach. Nodes declared in this file are simple
--- lightweight tables containing settings for an associated `~ammgui.component`.
---
--- On each rendering cycle, we compare settings from these DOM nodes to settings
--- currently assigned to each node's `~ammgui.component`. If settings have changed,
--- we know that we need to recalculate CSS and layout. Otherwise, we can use
--- previously calculated layout to speed up rendering process.
---
--- !doctype module
--- @class ammgui.dom
local ns = {}

--- Canvas DOM node.
---
--- See `Canvas` and `canvas`.
---
--- @class ammgui.dom.CanvasNode: ammgui.dom.Node
--- @field _factory fun(...): ammgui.CanvasBase
--- @field _args any[]

--- Create a canvas component.
---
--- Canvas components allow implementing elements that require custom drawing.
---
--- Pass in a function that creates instances of `ammgui.CanvasBase`,
--- and any arguments for this function to create a new component. When this component
--- is used, AmmGui will call your function to create an instance
--- of `~ammgui.CanvasBase`, then use this instance during rendering.
---
--- .. tip::
---
---    Use `canvas` for simple elements that don't require advanced logic.
---
--- .. warning:: Unstable API
---
---    This function allows interacting with implementation details of AmmGui.
---    Their APIs are unstable and can change in the future.
---
--- @param factory fun(...): ammgui.CanvasBase canvas factory.
--- @param ... any arguments for canvas factory.
--- @return fun(params: ammgui.dom.NodeParams): ammgui.dom.CanvasNode component new canvas component.
function ns.Canvas(factory, ...)
    local args = { ... }
    return function(params)
        params["_factory"] = factory
        params["_args"] = args
        return toNode(params, canvas.Canvas, "canvas") --[[@as ammgui.dom.CanvasNode]]
    end
end

--- Parameters for `canvas` node.
---
--- See `canvas`.
---
--- @class ammgui.dom.CanvasParams: ammgui.dom.NodeParams
--- @field onPrepareLayout? fun(textMeasure: ammgui._impl.context.textMeasure.TextMeasure): ... Callback invoked to prepare for drawing.
--- @field onDraw fun(gpu: FINComputerGPUT2, size: ammgui.Vec2, ...) Callback invoked to draw canvas contents.

--- @class ammgui._CanvasFunctional: ammgui.CanvasBase
local _CanvasFunctional = class.create("_CanvasFunctional", api.CanvasBase)

--- @param data ammgui.dom.CanvasNode | ammgui.dom.CanvasParams
function _CanvasFunctional:onMount(data)
    self._onPrepareLayout = data.onPrepareLayout
    self._onDraw = data.onDraw
end

--- @param data ammgui.dom.CanvasNode | ammgui.dom.CanvasParams
function _CanvasFunctional:onUpdate(data)
    if self._onPrepareLayout ~= data.onPrepareLayout then
        self._prepared = nil
    end

    self._onPrepareLayout = data.onPrepareLayout
    self._onDraw = data.onDraw
end

function _CanvasFunctional:prepareLayout(textMeasure)
    if not self._prepared then
        if self._onPrepareLayout then
            self._prepared = { self._onPrepareLayout(textMeasure) }
        else
            self._prepared = {}
        end
    end
end

function _CanvasFunctional:draw(ctx, size)
    self._onDraw(ctx.gpu, size, table.unpack(self._prepared))
end

local canvasFunctional = ns.Canvas(_CanvasFunctional.New, _CanvasFunctional)

--- Create a canvas node.
---
--- This is a simplified version of `Canvas`. It accepts two parameters:
---
--- - ``onPrepareLayout``: a callback that's invoked during layout preparation stage.
---
---   It takes a text measuring service as a single parameter
---   (see `ammgui._impl.context.textMeasure.TextMeasure`).
---
---   It can return an arbitrary number of values that will be passed on ``onDraw``;
---
--- - ``onDraw``: a callback that's invoked during an interface redraw.
---
---   It takes two parameters; first is ``gpu``, second is canvas size.
---
---   Additionally, anything returned from ``onPrepareLayout`` will be passed as third
---   parameter.
---
--- **Example:**
---
--- In this example, we implement the simples canvas possible: it simply draws
--- a single rectangle.
---
--- .. code-block:: lua
---
---    local canvas = ns.canvas {
---        onDraw = function (gpu, size)
---            gpu:drawRect(
---                Vec2:New(0, 0),
---                size,
---                structs.Color { 1, 0.7, 0.7, 1 },
---                "",
---                0
---            )
---        end
---    }
---
--- @param params ammgui.dom.CanvasParams canvas callbacks and parameters.
--- @return ammgui.dom.CanvasNode node new node.
function ns.canvas(params)
    return canvasFunctional(params)
end

return ns
