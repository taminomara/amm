--- @namespace ammgui.component.functional

local fun = require "ammcore.fun"
local functional = require "ammgui._impl.backend.functional"

--- Functional components.
local ns = {}

--- Fields that can always be passed to a functional component.
---
--- See `func` for details.
---
--- @class FunctionalParams: ammgui.component.Params

--- A functional component.
---
--- See `func` for details.
---
--- @class Functional: FunctionalParams, ammgui.component.Component
--- @field package _isComponent true
--- @field package _backend ammgui._impl.backend.functional.FunctionalComponent
--- @field package _cb fun(ctx: ammgui.Context, params: table): ammgui.component.Any
--- @field package _params table
--- @field package _children FunctionalChild[]
--- @field package _memo boolean

--- Wrapper around children that were passed to a functional component.
---
--- See `func` for details.
---
--- @class FunctionalChild: ammgui.component.Component
--- @field package _isComponent true
--- @field package _backend ammgui._impl.backend.functional.ChildrenComponent
--- @field [integer] ammgui.component.Any Children.

--- Create a functional component.
---
--- Functional components are a way to separate GUI pages into independent blocks.
---
--- Each functional component consists of a single function that produces DOM nodes.
--- When used, you pass parameters for this function; AmmGui then checks
--- if these parameters had changed since the last interface update, and, if they did,
--- invokes the component's function to generate an updated DOM.
---
--- .. warning::
---
---    Functional component's result is cached. To ensure proper cache invalidation,
---    functional components should be pure. That is, their result should only depend
---    on the input parameters; it should stay the same as long as parameters
---    stay the same.
---
---    Follow these rules to ensure that your component is pure:
---
---    - never modify ``params`` or any value within it:
---
---      .. code-block:: lua
---
---         local greeting = dom.Functional(function(ctx, params)
---             -- 🚫 Modifying `params`.
---             params.name = params.name or "mysterious person" -- 🔴 modification is not allowed.
---
---             -- ✅ Creating a new variable.
---             name = params.name or "mysterious person"
---         end)
---
---    - if you've instantiated a functional component, don't modify its parameters
---      afterwards:
---
---      .. code-block:: lua
---
---         -- 🚫 Modifying `params` after a functional component was instantiated.
---         local greetingParams = { name = "Alice" }
---         local greetingNode1 = greeting(greetingParams)
---         greetingParams.name = "Bob" -- 🔴 modification is not allowed.
---         local greetingNode2 = greeting(greetingParams)
---
---         -- ✅ Creating a new table for every functional component instantiation:
---         local greetingNode1 = greeting { name = "Alice" }
---         local greetingNode2 = greeting { name = "Bob" }
---
---    - don't modify DOM nodes that were passed to other functions, or were returned
---      from other functions:
---
---      .. code-block:: lua
---
---         -- 🚫 Modifying a node that was returned from somewhere else.
---         local node = someFunctionThatReturnsANode()
---         node.ref = ctx:useRef() -- 🔴 modification is not allowed.
---
---         -- ✅ Wrapping a node without modifying it.
---         local node = dom.list {
---             ref = ctx:useRef(),
---             someFunctionThatReturnsANode()
---         }
---
---         -- 🚫 Modifying a node that you've created after passing it somewhere.
---         local text = dom.text { "Hello!" }
---         local div1 = dom.div { text }
---         text[1] = "Goodbye." -- 🔴 modification is not allowed.
---         local div2 = dom.div { text }
---
---         -- ✅ Modifying a node that you've created before using it somewhere else.
---         local div = dom.div {}
---         for _, item in ipairs(array) do
---             table.insert(div, dom.text { item })
---         end
---
---         -- 🚫 Modifying a node that you've created after returning it.
---         local greeting = dom.Functional(function(ctx, params)
---             local heading = dom.h1 { "Hello, ", params.name or "world", "!" }
---             local button = dom.button {
---                 onClick = function() -- 🔴 `onClick` will run after `return`...
---                     table.insert(heading, " clicked!") -- 🔴 ...therefore modification is not allowed.
---                 end
---                 "Click me!"
---             }
---
---             return dom.div { heading, button }
---         end)
---
---         -- ✅ Using functional context to modify state.
---         local greeting = dom.Functional(function(ctx, params)
---             local clicked, setClicked = ctx:useState(false)
---
---             local heading = dom.h1 { "Hello, ", params.name or "world", "!" }
---             if clicked then
---                 -- 🟢 `heading` was created by us, we can modify it before returning
---                 -- or passing it to another function.
---                 table.insert(heading, " clicked!")
---             end
---
---             local button = dom.button {
---                 onClick = function()
---                     setClicked(true) -- 🟢 using a special mutator returned from `useState`.
---                 end
---                 "Click me!"
---             }
---
---             return dom.div { heading, button }
---         end)
---
--- **Example:**
---
--- Let's create a simple component that greets a user:
---
--- .. code-block:: lua
---
---    local greeting = dom.Functional(function(ctx, params)
---        return dom.h1 { "Hello, ", params.name or "world", "!" }
---    end)
---
--- We can now reuse this component elsewhere:
---
--- .. code-block:: lua
---
---    -- This is a simple block-level DOM node:
---    local greetingNode = greeting { name = "stranger" }
---
---    -- We can nest it, like any other node:
---    local div = dom.div { greetingNode }
---
--- **Example: using keys with functional components**
---
--- We can always use ``key`` and ``ref`` properties when using
--- a functional component. Their values will not be passed
--- to the component's function.
---
--- Here, we make a list of two ``greeting`` nodes. To make sure
--- that the list can be properly synchronized regardless of the order of greetings,
--- we add keys to our nodes.
---
--- .. code-block:: lua
---
---    local multipleGreetings = dom.Functional(function(ctx, params)
---        return dom.list {
---            greeting { key = "alice", name = "Alice" },
---            greeting { key = "bob", name = "Bob" },
---        }
---    end)
---
--- **Example: functional component with body**
---
--- We can make functional components that accept other nodes as parameters,
--- and use them in their body.
---
--- For example, let's make a component that displays an admonition.
--- We will accept an array of block nodes as admonition's body. We will also
--- accept an optional parameter ``title``.
---
--- To extract nodes from parameters and group them into a single node,
--- we will use a helper function called `list`.
---
--- .. code-block:: lua
---
---    local admonition = dom.Functional(function(ctx, params)
---        return dom.div {
---            class = "admonition",
---            dom.h1 { params.title or "Note" },
---            dom.list(params),
---        }
---    end)
---
--- We can now use our ``admonition`` component like so:
---
--- .. code-block:: lua
---
---    admonition {
---        title = "Warning",
---        dom.p { "This is admonition's body." }
---        dom.p { "We can pass multiple nodes here." }
---        dom.p { "All of them will end up in a list." }
---    }
---
--- Note that every node passed in as a child will be wrapped into a special
--- wrapper node. This allows AmmGui to track where the children came from,
--- and optimize DOM synchronization.
---
--- @generic T: table
--- @param cb fun(ctx: ammgui.Context, params: T): ammgui.component.Any
--- @return fun(params: T & FunctionalParams): Functional
function ns.func(cb)
    local backend = functional.FunctionalComponent()

    --- @param params T & FunctionalParams
    --- @return Functional
    return function(params)
        local params = fun.t.copy(params --[[@as table]])

        local key = params["key"]
        params["key"] = nil
        local ref = params["ref"]
        params["ref"] = nil

        local children = {}
        for i, v in ipairs(params --[[@as ammgui.component.Any[] ]]) do
            local child = {
                v,
                _isComponent = true,
                _backend = functional.childrenComponent,
            } --- @type FunctionalChild
            params[i] = child
            table.insert(children, child)
        end

        return {
            _isComponent = true,
            _backend = backend,
            _cb = cb,
            _params = params,
            _children = children,
            _memo = false,
            key = key,
            ref = ref,
        }
    end
end

--- @generic T: table
--- @param cb fun(params: T & FunctionalParams): Functional
--- @return fun(params: T & FunctionalParams): Functional memoized version of component implementation.
function ns.memo(cb)
    return function(params)
        return fun.t.update(cb(params), { _memo = true })
    end
end

return ns
