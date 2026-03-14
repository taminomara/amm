--- @using ammgui._impl.backend.functional

local class = require "ammcore.class"
local bootloader = require "ammcore.bootloader"
local fun = require "ammcore.fun"
local log = require "ammcore.log"
local eventListener = require "ammgui._impl.eventListener"

--- Functional components API.
local ns = {}

local logger = log.getLogger()

--- Reference to an arbitrary object. See `Hooks.useRef` for details.
---
--- @class ammgui.Ref<T>: ammcore.class.Base
--- @field current T? Current referenced value.
ns.Ref = class.create("Ref")

--- @generic T
--- @param initial T
function ns.Ref:__init(initial)
    self.current = initial
end

--- @param default any
local function evalDefault(default)
    if type(default) == "function" then
        return default()
    else
        return default
    end
end

--- Synchronization context.
---
--- @class ammgui.Context: ammcore.class.Base
ns.Context = class.create("Context")

--- @param backend ContextBackend
function ns.Context:__init(backend)
    --- @private
    --- @type ContextBackend
    self._backend = backend

    --- @private
    --- @type boolean
    self._doingSync = true

    --- @private
    --- @type integer
    self._index = 0

    --- @private
    --- @type (PendingEffect | PendingEffectEvent)[]
    self._pendingEffects = {}
end

function ns.Context:_getIdx()
    local idx = self._index
    self._index = self._index + 1
    return idx
end

-- --- @package
-- --- @param func function
-- function ns.Context:_afterSync(func)
--     self._doingSync = false
--     if self._prevCounter and self._counter ~= self._prevCounter then
--         logger:warning(
--             "Number of hooks used in this sync (%s) doesn't match number of hooks used in previous sync (%s). \n\z
--             This might indicate that you're creating hooks in an if statement or in a loop; \n\z
--             only create hooks at the beginning of your functional component's body. \n\z
--             if you need to create hooks conditionally, split your functional component \n\z
--             into smaller pieces. \n\z
--             \nat %s",
--             self._counter - 1,
--             self._prevCounter - 1,
--             bootloader.getLoc(func)
--         )
--     end
--     self._prevCounter = self._counter
-- end

--- Request GUI update.
---
--- Upon the next interface update, AmmGui will run the functional component's code
--- again to an updated version of DOM.
---
--- Avoid using this function in the functional component's body,
--- as that may lead to perpetual updates. Prefer using other hooks,
--- such as `useState`, to manage updates for you.
function ns.Context:requestUpdate()
    self._backend.stateChanged = true
    self._backend.earlyRefreshEvent:set()
end

--- Use a stateful hook.
---
--- Returns a value and a function to update it. Calling update function causes
--- regeneration of the DOM and an interface update.
---
--- @generic T
--- @param default T | fun(): T default value for the state.
--- @return T value current state value.
--- @return fun(v: T | fun(current: T): T) function to update state value.
function ns.Context:useState(default)
    self:_checkInComponentBody()

    local idx = self:_getIdx()
    local backend = self._backend

    local handle
    handle = backend.asState(idx, backend.handles[idx]) or {
        kind = "state",
        value = evalDefault(default),
        set = function(value)
            if value ~= handle.value then
                handle.value = value
                backend.stateChanged = true
                backend.earlyRefreshEvent:set()
            end
        end,
    }
    backend.handles[idx] = handle

    return handle.value, handle.set
end

--- Use a reducer hook.
---
--- Similar to `useState`, but instead of setting new value directly,
--- this function will call ``reducer`` with old value and passed arguments,
--- and set new value to whatever the reducer returns.
---
--- @generic T
--- @param default T | fun(): T default value for the state.
--- @param reducer fun(t: T, ...): T state reducer.
--- @return T value current state value.
--- @return fun(...) function to update state value.
function ns.Context:useReducer(default, reducer)
    self:_checkInComponentBody()

    local idx = self:_getIdx()
    local backend = self._backend

    local handle
    handle = backend.asReducer(idx, backend.handles[idx]) or {
        kind = "reducer",
        value = evalDefault(default),
        set = function(...)
            local value = handle.reducer(handle.value, ...)
            if value ~= handle.value then
                handle.value = value
                backend.stateChanged = true
                backend.earlyRefreshEvent:set()
            end
        end,
        reducer = reducer
    }
    backend.handles[idx] = handle

    return handle.value, handle.set
end

--- Use a reference hook.
---
--- This is a way to reference and store an object that does not affect render
--- between synchronizations. When you first create a reference, it will be initialized
--- with the given default value. On subsequent requests, it will contain whatever
--- value you've stored in it. Mutating referenced object does not cause re-rendering;
--- in fact, AmmGui does not track this value at all.
---
--- You can add a reference to a DOM node. Once the node is synchronized and rendered,
--- the ref object will contain a reference to the component implementing its node.
---
--- @generic T
--- @param initial T default value for the state.
--- @return ammgui.Ref<T>
function ns.Context:useRef(initial)
    self:_checkInComponentBody()

    local idx = self:_getIdx()
    local backend = self._backend

    local handle
    handle = backend.asRef(idx, backend.handles[idx]) or {
        kind = "ref",
        ref = ns.Ref(initial) --[[@as ammgui.Ref<any>]],
    }
    backend.handles[idx] = handle

    return handle.ref
end

--- @param setup fun(): fun()?
--- @param dependencies any[]?
function ns.Context:useEffect(setup, dependencies)
    self:_checkInComponentBody()

    local idx = self:_getIdx()
    local backend = self._backend

    local handle
    handle = backend.asEffect(idx, backend.handles[idx])

    if
        not handle
        or not handle.dependencies
        or not dependencies
        or not fun.a.eq(handle.dependencies, dependencies)
    then
        -- Effect will run when this context is committed.
        table.insert(self._pendingEffects, {
            kind = "effect",
            idx = idx,
            setup = setup,
            dependencies = dependencies,
        })
    end
end

--- Use an event hook.
---
--- This hook allows updating a callback without having to pass a new callback
--- to external system.
---
--- For example, let's say that you initialize an external system using
--- the `useEffect` hook, and you need to pass a callback to it:
---
--- .. code-block:: lua
---
---    local logWatcher = dom.Functional(function(ctx, params)
---        cts:useEffect(
---            function()
---                -- We initialize a hypothetical system that tracks computer's log.
---                initializeLogWatcher {
---                    -- We pass a callback that decides if a log record
---                    -- should be displayed based on record's verbosity
---                    -- and given parameters.
---                    filter = function(record)
---                        return record.verbosity >= params.verbosity
---                    end
---                }
---            end,
---            -- Since we use `params.verbosity` in effect's body, we need to add it
---            -- to the list of effect's dependencies. This way, when `params.verbosity`
---            -- changes, the effect will run again.
---            { params.verbosity }
---        )
---        -- ...
---    end)
---
--- What happens when ``params.verbosity`` changes? Since we've added it
--- to the effect's dependencies, the effect will run again, causing log watcher
--- to be initialized twice. We don't want this.
---
--- To fix this issue, we could remove ``params.verbosity`` from effect's dependencies:
---
--- .. code-block:: lua
---
---    local logWatcher = dom.Functional(function(ctx, params)
---        cts:useEffect(
---            function()
---                initializeLogWatcher {
---                    filter = function(record)
---                        return record.verbosity >= params.verbosity
---                    end
---                }
---            end
---            -- No dependencies.
---        )
---        -- ...
---    end)
---
--- This, however, will introduce another issue: when ``params.verbosity`` changes,
--- the ``filter`` callback will not be updated, and will use the old value.
---
--- To avoid this situation, we need to move our callback to an effect event:
---
--- .. code-block:: lua
---
---    local logWatcher = dom.Functional(function(ctx, params)
---        local filter = ctx:useEffectEvent(function(record)
---            return record.verbosity >= params.verbosity
---        end)
---
---        cts:useEffect(
---            function()
---                initializeLogWatcher { filter = filter }
---            end
---        )
---        -- ...
---    end)
---
--- By using the `useEffectEvent` hook, we can update callback's implementation
--- without re-initializing the log watcher. Thw ``filter`` function that
--- we get from `useEffectEvent` will always run the latest callback that was used.
---
--- @generic T, R
--- @param handler fun(...: T...): R...
--- @return fun(...: T...): R...
function ns.Context:useEffectEvent(handler)
    self:_checkInComponentBody()

    local idx = self:_getIdx()
    local backend = self._backend

    local handle
    handle = backend.asEffectEvent(idx, backend.handles[idx]) or {
        kind = "effect event",
        fn = function(...)
            if not handle.handler then
                error("a function wrapped in useEffectEvent can't be called during rendering", 2)
            end
            return handle.handler(...)
        end
    }
    backend.handles[idx] = handle

    if handler ~= handle.handler then
        -- New handle will be set when this context is committed.
        table.insert(self._pendingEffects, {
            kind = "effect event",
            handler = handler,
        })
    end

    return handle.fn
end

function ns.Context:_checkInComponentBody()
    if not self._doingSync then
        logger:warning(
            "Trying to create a hook outside of functional component's body. \n\z
            Don't pass context to sub-components or other functions; \n\z
            only create hooks at the beginning of your functional component's body. \n\z
            if you need to create hooks conditionally, split your functional component \n\z
            into smaller pieces. \n\z
            \nat %s", bootloader.getLoc(3)
        )
    end
end

--- Public API for components.
---
--- Component implementations can potentially change, so you shouldn't rely on them.
--- Instead, we used this wrapper that provides stable API to the user.
---
--- @class ammgui.NodeApi: ammcore.class.Base
ns.NodeApi = class.create("NodeApi")

--- @param component ammgui._impl.component.component.Component
---
--- !doctype classmethod
function ns.NodeApi:__init(component)
    --- @private
    --- @type ammgui._impl.component.component.Component
    self._component = component
end

--- Set inline styles defined for this component.
---
--- This CSS rule takes precedence over what was defined
--- in `ammgui.dom.NodeParams.style`, but does not override anything.
---
--- @param inline ammgui.css.rule.Rule
function ns.NodeApi:setInlineCss(inline)
    return self._component:setInlineDynamicCss(inline)
end

--- @return ammgui._impl.layout.blockBase.BlockBase?
function ns.NodeApi:_getBlockLayout()
    if not self._component.layout:isInline() then
        return self._component.layout:asBlock()
    else
        return nil
    end
end

--- Get calculated size of the component's border box, not including overflow.
---
--- @return ammgui.Vec2
function ns.NodeApi:getBorderBoxSize()
    local layout = self:_getBlockLayout()
    return layout and layout.usedLayout.resolvedBorderBoxSize or Vec2(0, 0)
end

--- Get calculated size of the component's content box, not including overflow.
---
--- @return ammgui.Vec2
function ns.NodeApi:getContentSize()
    local layout = self:_getBlockLayout()
    return layout and layout.usedLayout.resolvedContentSize or Vec2(0, 0)
end

--- Get calculated minimum size of the component's border box.
---
--- This function returns resolved values for ``minWidth`` and ``minHeight``.
---
--- For inline components, returns ``(0, 0)``.
---
--- @return ammgui.Vec2
function ns.NodeApi:getBorderBoxMinSize()
    return self:getContentMinSize() + self:getBorderBoxSize() - self:getContentSize()
end

--- Get calculated minimum size of the component's content box.
---
--- For inline components, returns ``(0, 0)``.
---
--- @return ammgui.Vec2
function ns.NodeApi:getContentMinSize()
    local layout = self:_getBlockLayout()
    return Vec2(
        layout and layout.horizontalLayout.resolvedContentMinSize or 0,
        layout and layout.verticalLayout.resolvedContentMinSize or 0
    )
end

--- Get calculated maximum size of the component's border box.
---
--- This function returns resolved values for ``maxWidth`` and ``maxHeight``.
---
--- For inline components, returns ``(0, 0)``.
---
--- @return ammgui.Vec2
function ns.NodeApi:getBorderBoxMaxSize()
    return self:getContentMaxSize() + self:getBorderBoxSize() - self:getContentSize()
end

--- Get calculated maximum size of the component's content box.
---
--- For inline components, returns ``(0, 0)``.
---
--- @return ammgui.Vec2
function ns.NodeApi:getContentMaxSize()
    local layout = self:_getBlockLayout()
    return Vec2(
        layout and layout.horizontalLayout.resolvedContentMaxSize or 0,
        layout and layout.verticalLayout.resolvedContentMaxSize or 0
    )
end

--[[
--- Base class for canvas implementations.
---
--- Canvas inherits from an event listener. It will be registered automatically
--- before it is drawn, you don't need to call
--- `~ammgui.component.context.RenderingContext.pushEventListener` yourself.
---
--- If your canvas pushes additional event listeners, make sure that their parent
--- is set to be the canvas itself, and that their ``isActive`` method returns
--- whatever `CanvasBase.isActive` returns.
---
--- @class ammgui.CanvasBase: ammgui._impl.eventListener.EventListener
ns.CanvasBase = class.create("CanvasBase", eventListener.EventListener)

--- @param preferredWidth number?
--- @param preferredHeight number?
---
--- !doctype classmethod
--- @generic T: ammgui.CanvasBase
--- @param self T
--- @return T
function ns.CanvasBase:New(preferredWidth, preferredHeight)
    self = eventListener.EventListener.New(self)

    --- Preferred intrinsic width of the canvas.
    ---
    --- @type number
    self.preferredWidth = nil

    --- Preferred intrinsic height of the canvas.
    ---
    --- @type number
    self.preferredHeight = nil

    if not preferredWidth and not preferredHeight then
        self.preferredWidth, self.preferredHeight = 300, 150
    elseif not preferredWidth then
        self.preferredWidth, self.preferredHeight = preferredHeight * 2, self.preferredHeight
    elseif not preferredHeight then
        self.preferredWidth, self.preferredHeight = self.preferredWidth, preferredWidth / 2
    else
        self.preferredWidth, self.preferredHeight = preferredWidth, preferredHeight
    end

    --- @private
    --- @type boolean
    self._isActive = true

    return self
end

function ns.CanvasBase:isActive()
    return self._isActive
end

--- Called when canvas is initialized with new data.
---
--- !doc virtual
--- @param data ammgui.dom.Node
function ns.CanvasBase:onMount(data)
    -- nothing to do here.
end

--- Called when canvas is synchronized with new, possibly updated, data.
---
--- !doc virtual
--- @param data ammgui.dom.Node
function ns.CanvasBase:onUpdate(data)
    -- nothing to do here.
end

--- This function is called before each render.
---
--- You can do any necessary preparations before drawing here. Most notably,
--- you can measure any strings that you intend to draw using the provided
--- text measuring service.
---
--- !doc virtual
--- @param textMeasure ammgui._impl.context.textMeasure.TextMeasure text measuring service.
function ns.CanvasBase:prepareLayout(textMeasure)
    -- nothing to do here.
end

--- Called to draw the canvas content.
---
--- !doc abstract
--- @param ctx ammgui._impl.context.render.Context rendering context.
--- @param size ammgui.Vec2 canvas size.
function ns.CanvasBase:draw(ctx, size)
    error("not implemented")
end
]]

return ns
