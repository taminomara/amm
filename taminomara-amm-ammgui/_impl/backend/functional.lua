--- @diagnostic disable: access-invisible
--- @namespace ammgui._impl.backend.functional

local backend = require "ammgui._impl.backend"
local class = require "ammcore.class"
local api = require("ammgui.api")
local fun = require("ammcore.fun")

--- Backend for functional components.
local ns = {}

--- @class State
--- @field kind "state"
--- @field value any
--- @field set function

--- @class Reducer
--- @field kind "reducer"
--- @field value any
--- @field set function
--- @field reducer function

--- @class Ref
--- @field kind "ref"
--- @field ref ammgui.Ref<any>

--- @class Effect
--- @field kind "effect"
--- @field dependencies any[]?
--- @field teardown fun()?

--- @class PendingEffect
--- @field kind "effect"
--- @field idx integer
--- @field dependencies any[]?
--- @field setup fun(): fun()?

--- @class EffectEvent
--- @field kind "effect event"
--- @field fn fun(...): ...
--- @field handler? fun(...): ...

--- @class PendingEffectEvent
--- @field kind "effect event"
--- @field handler fun(...): ...

--- @alias Handle State | Reducer | Ref | Effect | EffectEvent

--- Synchronization context backend.
---
--- @class ContextBackend: ammcore.class.Base
ns.ContextBackend = class.create("Context")

--- @param earlyRefreshEvent ammcore.promise.Event
function ns.ContextBackend:__init(earlyRefreshEvent)
    --- @type ammcore.promise.Event
    self.earlyRefreshEvent = earlyRefreshEvent

    --- @type Handle[]
    self.handles = {}

    --- @type boolean
    self.stateChanged = true
end

--- @param idx integer
--- @param handle Handle
--- @param expected string
function ns.ContextBackend.assertHandleType(idx, handle, expected)
    if handle.kind ~= expected then
        error(string.format(
            "trying to get a %s at index %s, but on previous render %s was %s. \n\z
            This might indicate that you're creating hooks in an if statement or in a loop; \n\z
            only create hooks at the beginning of your functional component's body. \n\z
            if you need to create hooks conditionally, split your functional component \n\z
            into smaller pieces.",
            handle.kind, idx, idx, expected
        ), 6)
    end
end

--- @param idx integer
--- @param handle Handle?
--- @return State?
function ns.ContextBackend.asState(idx, handle)
    if not handle then
        return nil
    end
    ns.ContextBackend.assertHandleType(idx, handle, "state")
    --- @cast handle State
    return handle
end

--- @param idx integer
--- @param handle Handle?
--- @return Reducer?
function ns.ContextBackend.asReducer(idx, handle)
    if not handle then
        return nil
    end
    ns.ContextBackend.assertHandleType(idx, handle, "reducer")
    --- @cast handle Reducer
    return handle
end

--- @param idx integer
--- @param handle Handle?
--- @return Ref?
function ns.ContextBackend.asRef(idx, handle)
    if not handle then
        return nil
    end
    ns.ContextBackend.assertHandleType(idx, handle, "ref")
    --- @cast handle Ref
    return handle
end

--- @param idx integer
--- @param handle Handle?
--- @return Effect?
function ns.ContextBackend.asEffect(idx, handle)
    if not handle then
        return nil
    end
    ns.ContextBackend.assertHandleType(idx, handle, "effect")
    --- @cast handle Effect
    return handle
end

--- @param idx integer
--- @param handle Handle?
--- @return EffectEvent?
function ns.ContextBackend.asEffectEvent(idx, handle)
    if not handle then
        return nil
    end
    ns.ContextBackend.assertHandleType(idx, handle, "effect event")
    --- @cast handle EffectEvent
    return handle
end

--- Render tree for a functional component.
---
--- @class RenderTreeFunctionalNode: ammgui._impl.backend.RenderTreeNode
--- @field backend FunctionalComponent
--- @field syncContextBackend ContextBackend
--- @field syncContext ammgui.Context?
--- @field renderedData ammgui.component.Any
--- @field params table
--- @field child ammgui._impl.backend.RenderTreeNode?
--- @field deletedChild ammgui._impl.backend.RenderTreeNode?

--- Backend for a functional component.
---
--- @class FunctionalComponent: ammgui._impl.backend.Component
ns.FunctionalComponent = class.create("FunctionalComponent", backend.Component)

--- @param ctx ammgui._impl.context.sync.Context
--- @param state? RenderTreeFunctionalNode current state of the component.
--- @param data ammgui.component.functional.Functional component's data returned by the user.
--- @return RenderTreeFunctionalNode updated state of the component, ready to be applied.
function ns.FunctionalComponent:sync(ctx, state, data)
    if state then
        assert(not state.syncContext, "synchronizing an uncommitted tree")
        assert(not state.deletedChild, "synchronizing an uncommitted tree")
    end

    if not state then
        local syncContextBackend = ns.ContextBackend(ctx:getEarlyRefreshEvent())
        local syncContext = api.Context(syncContextBackend)

        local renderedData = data._cb(syncContext, data._params)

        ctx:pushComponent(true, data._children)
        local updatedState, deletedState = backend.syncOne(ctx, nil, renderedData)
        ctx:popComponent()

        return {
            key = data.key,
            backend = self,
            syncContextBackend = syncContextBackend,
            syncContext = syncContext,
            renderedData = renderedData,
            params = data._params,
            child = updatedState,
            deletedChild = deletedState,
        }
    elseif
        state.syncContextBackend.stateChanged
        or (not data._memo and ctx:isOutdated())
        or not fun.t.eq(state.params, data._params)
    then
        local syncContextBackend = state.syncContextBackend
        local syncContext = api.Context(syncContextBackend)

        local renderedData = data._cb(syncContext, data._params)

        ctx:pushComponent(true, data._children)
        local updatedState, deletedState = backend.syncOne(ctx, state.child, renderedData)
        ctx:popComponent()

        return {
            key = data.key,
            backend = self,
            syncContextBackend = syncContextBackend,
            syncContext = syncContext,
            renderedData = renderedData,
            params = data._params,
            child = updatedState,
            deletedChild = deletedState,
        }
    else
        local syncContextBackend = state.syncContextBackend

        -- Use previous rendered data to sync.
        local renderedData = state.renderedData

        ctx:pushComponent(true, data._children)
        local updatedState, deletedState = backend.syncOne(ctx, state.child, renderedData)
        ctx:popComponent()

        return {
            key = data.key,
            backend = self,
            syncContextBackend = syncContextBackend,
            syncContext = nil,
            renderedData = renderedData,
            params = data._params,
            child = updatedState,
            deletedChild = deletedState,
        }
    end
end

--- Render tree for a component that represents a single DOM node for a replaced element.
---
--- @class RenderTreeChildrenNode: ammgui._impl.backend.RenderTreeNode
--- @field backend ChildrenComponent
--- @field children ammgui._impl.backend.RenderTreeNode[]
--- @field deletedChildren ammgui._impl.backend.RenderTreeNode[]?

--- Backend for a component that represents a single DOM node.
---
--- @class ChildrenComponent: ammgui._impl.backend.Component
ns.ChildrenComponent = class.create("ChildrenComponent", backend.Component)

--- @param ctx ammgui._impl.context.sync.Context
--- @param state? RenderTreeChildrenNode current state of the component.
--- @param data ammgui.component.functional.FunctionalChild component's data returned by the user.
--- @return RenderTreeChildrenNode updated state of the component, ready to be applied.
function ns.ChildrenComponent:sync(ctx, state, data)
    local updatedStates, deletedStates

    ctx:pushChildren(data)
    if state then
        assert(not state.deletedChildren, "synchronizing an uncommitted tree")
        updatedStates, deletedStates = backend.sync(ctx, state.children, data)
    else
        updatedStates, deletedStates = backend.sync(ctx, {}, data)
    end
    ctx:popChildren()

    return {
        key = data.key,
        backend = self,
        children = updatedStates,
        deletedChildren = deletedStates,
    }
end

ns.childrenComponent = ns.ChildrenComponent()

return ns
