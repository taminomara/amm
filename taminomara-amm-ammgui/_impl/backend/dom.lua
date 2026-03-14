--- @namespace ammgui._impl.backend.dom

local backend = require "ammgui._impl.backend"
local class = require "ammcore.class"

--- Render tree and component backends for DOM nodes.
local ns = {}

--- Render tree for a component that represents a generic DOM node.
---
--- @class RenderTreeDomNode: ammgui._impl.backend.RenderTreeNode
--- @field backend DomComponent
--- @field data ammgui.component.dom.ContainerComponent
--- @field children ammgui._impl.backend.RenderTreeNode[]
--- @field deletedChildren ammgui._impl.backend.RenderTreeNode[]

--- Backend for a component that represents a single DOM node.
---
--- @class DomComponent: ammgui._impl.backend.Component
ns.DomComponent = class.create("DomComponent", backend.Component)

--- @param tag string HTML tag associated with this node.
function ns.DomComponent:__init(tag)
    backend.Component.__init(self)

    --- HTML tag associated with this node.
    ---
    --- !doctype const
    --- @type string
    self.tag = tag
end

--- @param ctx ammgui._impl.context.sync.Context
--- @param state? RenderTreeDomNode current state of the component.
--- @param data ammgui.component.dom.ContainerComponent component's data returned by the user.
--- @return RenderTreeDomNode updated state of the component, ready to be applied.
function ns.DomComponent:sync(ctx, state, data)
    local updatedStates, deletedStates
    if state then
        updatedStates, deletedStates = backend.sync(ctx, state.children, data)
    else
        updatedStates, deletedStates = backend.sync(ctx, {}, data)
    end
    return {
        key = data.key,
        backend = self,
        data = data,
        children = updatedStates,
        deletedChildren = deletedStates,
    }
end

return ns
