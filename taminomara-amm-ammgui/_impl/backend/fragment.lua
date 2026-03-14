--- @namespace ammgui._impl.backend.fragment

local backend = require "ammgui._impl.backend"
local class = require "ammcore.class"

--- Backend for a generic list of components.
local ns = {}

--- Render tree for a component that represents a single DOM node for a replaced element.
---
--- @class RenderTreeFragmentNode: ammgui._impl.backend.RenderTreeNode
--- @field backend FragmentComponent
--- @field children ammgui._impl.backend.RenderTreeNode[]
--- @field deletedChildren ammgui._impl.backend.RenderTreeNode[]?

--- Backend for a component that represents a single DOM node.
---
--- @class FragmentComponent: ammgui._impl.backend.Component
ns.FragmentComponent = class.create("FragmentComponent", backend.Component)

--- @param ctx ammgui._impl.context.sync.Context
--- @param state? RenderTreeFragmentNode current state of the component.
--- @param data ammgui.component.fragment.Fragment component's data returned by the user.
--- @return RenderTreeFragmentNode updated state of the component, ready to be applied.
function ns.FragmentComponent:sync(ctx, state, data)
    local updatedStates, deletedStates
    if state then
        assert(not state.deletedChildren, "synchronizing an uncommitted tree")
        updatedStates, deletedStates = backend.sync(ctx, state.children, data)
    else
        updatedStates, deletedStates = backend.sync(ctx, {}, data)
    end
    return {
        key = data.key,
        backend = self,
        children = updatedStates,
        deletedChildren = deletedStates,
    }
end

ns.fragmentComponent = ns.FragmentComponent()

return ns
