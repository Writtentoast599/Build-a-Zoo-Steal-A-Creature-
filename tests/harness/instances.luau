--!nocheck
-- Instances with real property names and types, taken from the Roblox type definitions.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Scheduler = require("./scheduler")

local Instances = {}

---------------------------------------------------------------------------
-- Class data
---------------------------------------------------------------------------
local classes = {}
local definitions = process.env.ROBLOX_TYPES or ".tools/globalTypes.d.luau"
do
	local current
	for line in string.gmatch(fs.readFile(definitions), "[^\n]+") do
		local name, base = string.match(line, "^declare extern type (%w+) extends (%w+) with")
		if not name then
			name = string.match(line, "^declare extern type (%w+) with")
		end
		if name then
			current = { name = name, base = base, props = {}, methods = {} }
			classes[name] = current
			if string.find(line, " end$") then
				current = nil
			end
		elseif line == "end" then
			current = nil
		elseif current then
			local method = string.match(line, "^%s*function (%w+)%(")
			local property, kind = string.match(line, "^%s*(%w+): (.+)$")
			if method then
				current.methods[method] = true
			elseif property then
				current.props[property] = kind
			end
		end
	end
end

local function propertyKind(className, key)
	local class = classes[className]
	while class do
		if class.props[key] then
			return class.props[key]
		end
		class = classes[class.base]
	end
	return nil
end

local function isA(className, target)
	local class = classes[className]
	while class do
		if class.name == target then
			return true
		end
		class = classes[class.base]
	end
	return false
end

---------------------------------------------------------------------------
-- Signals
---------------------------------------------------------------------------
local Connection = {}
Connection.__index = Connection
Instances.liveConnections = 0

function Connection:Disconnect()
	if self.Connected then
		self.Connected = false
		Instances.liveConnections -= 1
		local index = table.find(self.signal.handlers, self)
		if index then
			self.signal.handlers = table.clone(self.signal.handlers)
			table.remove(self.signal.handlers, index)
		end
	end
end

local Signal = {}
Signal.__index = Signal

function Instances.signal()
	return setmetatable({ handlers = {}, waiting = {} }, Signal)
end

function Signal:Connect(run)
	assert(type(run) == "function", "Connect needs a function")
	local connection = setmetatable({ Connected = true, signal = self, run = run, peer = Scheduler.peer() }, Connection)
	Instances.liveConnections += 1
	self.handlers = table.clone(self.handlers)
	table.insert(self.handlers, connection)
	return connection
end

function Signal:Once(run)
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		run(...)
	end)
	return connection
end

function Signal:Wait()
	table.insert(self.waiting, coroutine.running())
	return coroutine.yield()
end

function Signal:Fire(...)
	for _, connection in self.handlers do
		if connection.Connected then
			Scheduler.runAs(connection.peer, connection.run, ...)
		end
	end
	local waiting = self.waiting
	self.waiting = {}
	for _, thread in waiting do
		Scheduler.resume(thread, ...)
	end
end

function Signal:DropAll()
	for _, connection in table.clone(self.handlers) do
		connection:Disconnect()
	end
end

---------------------------------------------------------------------------
-- Instances
---------------------------------------------------------------------------
local Methods = {}
local ClassMethods = {}
Instances.ClassMethods = ClassMethods
Instances.count = 0
local INTERNAL = {}

local DEFAULTS = {
	BasePart = function()
		return {
			Size = roblox.Vector3.new(4, 1, 2), CFrame = roblox.CFrame.new(), Color = roblox.Color3.new(1, 1, 1),
			Transparency = 0, Anchored = false, CanCollide = true, Massless = false,
		}
	end,
	Humanoid = function()
		return { WalkSpeed = 16, Health = 100, MaxHealth = 100 }
	end,
	GuiObject = function()
		return { Visible = true, Size = roblox.UDim2.new(), Position = roblox.UDim2.new(), LayoutOrder = 0, ZIndex = 1 }
	end,
	Sound = function()
		return { SoundId = "", Volume = 0.5, PlaybackSpeed = 1, plays = 0 }
	end,
	SoundGroup = function()
		return { Volume = 0.5 }
	end,
	ProximityPrompt = function()
		return { Enabled = true, MaxActivationDistance = 10, HoldDuration = 0 }
	end,
	UIScale = function()
		return { Scale = 1 }
	end,
	Weld = function()
		return { C0 = roblox.CFrame.new() }
	end,
}

local function typeOf(value)
	if type(value) == "table" and rawget(value, INTERNAL) then
		return "Instance"
	elseif getmetatable(value) == Connection then
		return "RBXScriptConnection"
	end
	return typeof(value)
end
Instances.typeOf = typeOf

local SKIP_CHECK = { any = true, ContentId = true, Content = true }

local function checkKind(className, key, kind, value)
	local optional = string.sub(kind, -1) == "?"
	local bare = if optional then string.sub(kind, 1, -2) else kind
	if SKIP_CHECK[bare] or string.find(bare, "[%(%{|]") then
		return
	end
	if value == nil then
		assert(optional or key == "Parent" or classes[bare], `{className}.{key} cannot be nil`)
		return
	end
	local actual = typeOf(value)
	if string.sub(bare, 1, 4) == "Enum" then
		assert(actual == "EnumItem", `{className}.{key} expects {bare}, got {actual}`)
	elseif actual == "Instance" then
		assert(isA(value.ClassName, bare), `{className}.{key} expects {bare}, got {value.ClassName}`)
	else
		assert(actual == bare, `{className}.{key} expects {bare}, got {actual}`)
	end
end

local function changed(self, key)
	local own = rawget(self, INTERNAL)
	local signal = own.changed[key]
	if signal then
		signal:Fire()
	end
end

local function setParent(self, parent)
	local own = rawget(self, INTERNAL)
	if own.parent == parent then
		return
	end
	assert(not (own.destroyed and parent), `cannot parent a destroyed {own.className}`)
	local old = own.parent
	if old then
		local siblings = rawget(old, INTERNAL)
		local index = table.find(siblings.children, self)
		table.remove(siblings.children, index)
		if siblings.byName[own.name] == self then
			siblings.byName[own.name] = nil
			for _, other in siblings.children do
				if other.Name == own.name then
					siblings.byName[own.name] = other
					break
				end
			end
		end
	end
	own.parent = parent
	if parent then
		local siblings = rawget(parent, INTERNAL)
		table.insert(siblings.children, self)
		siblings.byName[own.name] = siblings.byName[own.name] or self
		if siblings.signals.ChildAdded then
			siblings.signals.ChildAdded:Fire(self)
		end
	end
	if old then
		local signal = rawget(old, INTERNAL).signals.ChildRemoved
		if signal then
			signal:Fire(self)
		end
	end
	changed(self, "Parent")
end

local Meta = {}

function Meta.__index(self, key)
	local own = rawget(self, INTERNAL)
	if key == "Name" then
		return own.name
	elseif key == "ClassName" then
		return own.className
	elseif key == "Parent" then
		return own.parent
	end
	local value = own.props[key]
	if value ~= nil then
		return value
	end
	local class = classes[own.className]
	while class do
		local set = ClassMethods[class.name]
		if set and set[key] then
			return set[key]
		end
		class = classes[class.base]
	end
	if Methods[key] then
		return Methods[key]
	end
	local kind = propertyKind(own.className, key)
	if kind then
		if string.find(kind, "^RBXScriptSignal") then
			local signal = own.signals[key]
			if not signal then
				signal = Instances.signal()
				own.signals[key] = signal
			end
			return signal
		end
		if key == "Position" and own.props.CFrame then
			return own.props.CFrame.Position
		end
		return nil
	end
	local child = own.byName[key]
	if child then
		return child
	end
	error(`{key} is not a member of {own.className} "{own.name}"`, 2)
end

function Meta.__newindex(self, key, value)
	local own = rawget(self, INTERNAL)
	if key == "Parent" then
		setParent(self, value)
		return
	elseif key == "Name" then
		assert(own.parent == nil, "the harness expects names to be set before parenting")
		own.name = value
		return
	end
	local kind = propertyKind(own.className, key)
	if not kind then
		error(`{key} is not a property of {own.className}`, 2)
	end
	checkKind(own.className, key, kind, value)
	if own.props[key] ~= value then
		own.props[key] = value
		changed(self, key)
	end
end

function Meta.__tostring(self)
	return self.Name
end

function Instances.new(className, parent)
	assert(classes[className], `unknown class {className}`)
	local props = {}
	for base, make in DEFAULTS do
		if isA(className, base) then
			for key, value in make() do
				props[key] = value
			end
		end
	end
	local self = setmetatable({
		[INTERNAL] = {
			className = className, name = className, props = props, attributes = {}, children = {}, byName = {},
			signals = {}, changed = {}, attributeChanged = {}, destroyed = false,
		},
	}, Meta)
	Instances.count += 1
	if parent then
		self.Parent = parent
	end
	return self
end

function Instances.data(instance)
	return rawget(instance, INTERNAL)
end

function Methods:IsA(name)
	return isA(self.ClassName, name)
end

function Methods:GetChildren()
	return table.clone(rawget(self, INTERNAL).children)
end

function Methods:GetDescendants()
	local list = {}
	local function visit(item)
		for _, child in rawget(item, INTERNAL).children do
			table.insert(list, child)
			visit(child)
		end
	end
	visit(self)
	return list
end

function Methods:FindFirstChild(name)
	return rawget(self, INTERNAL).byName[name]
end

function Methods:FindFirstChildOfClass(name)
	for _, child in rawget(self, INTERNAL).children do
		if child.ClassName == name then
			return child
		end
	end
	return nil
end

function Methods:WaitForChild(name)
	local waited = 0
	while not self:FindFirstChild(name) do
		waited += Scheduler.task.wait(0.05)
		assert(waited < 60, `infinite yield on {self.Name}:WaitForChild("{name}")`)
	end
	return self:FindFirstChild(name)
end

function Methods:Destroy()
	local own = rawget(self, INTERNAL)
	if own.destroyed then
		return
	end
	setParent(self, nil)
	own.destroyed = true
	Instances.count -= 1
	for _, child in table.clone(own.children) do
		child:Destroy()
	end
	for _, group in { own.signals, own.changed, own.attributeChanged } do
		for _, signal in group do
			signal:DropAll()
		end
	end
end

function Methods:ClearAllChildren()
	for _, child in self:GetChildren() do
		child:Destroy()
	end
end

local ATTRIBUTE_TYPES = { string = true, number = true, boolean = true, Vector3 = true, Color3 = true, CFrame = true, UDim2 = true }

function Methods:SetAttribute(key, value)
	assert(value == nil or ATTRIBUTE_TYPES[typeOf(value)], `attribute {key} cannot hold a {typeOf(value)}`)
	local own = rawget(self, INTERNAL)
	if own.attributes[key] == value then
		return
	end
	own.attributes[key] = value
	if own.attributeChanged[key] then
		own.attributeChanged[key]:Fire()
	end
	if own.signals.AttributeChanged then
		own.signals.AttributeChanged:Fire(key)
	end
end

function Methods:GetAttribute(key)
	return rawget(self, INTERNAL).attributes[key]
end

function Methods:GetAttributes()
	return table.clone(rawget(self, INTERNAL).attributes)
end

function Methods:GetAttributeChangedSignal(key)
	local own = rawget(self, INTERNAL)
	own.attributeChanged[key] = own.attributeChanged[key] or Instances.signal()
	return own.attributeChanged[key]
end

function Methods:GetPropertyChangedSignal(key)
	local own = rawget(self, INTERNAL)
	assert(propertyKind(own.className, key), `{key} is not a property of {own.className}`)
	own.changed[key] = own.changed[key] or Instances.signal()
	return own.changed[key]
end

local function parts(model)
	local list = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

ClassMethods.Model = {
	PivotTo = function(self, cframe)
		local pivot = self.PrimaryPart.CFrame
		for _, part in parts(self) do
			part.CFrame = cframe * pivot:ToObjectSpace(part.CFrame)
		end
	end,
	ScaleTo = function(self, factor)
		assert(factor > 0)
		local pivot = self.PrimaryPart.CFrame
		for _, part in parts(self) do
			local offset = pivot:ToObjectSpace(part.CFrame)
			part.Size *= factor
			part.CFrame = pivot * (offset - offset.Position + offset.Position * factor)
		end
	end,
}
ClassMethods.WorldRoot = {
	BulkMoveTo = function(_, list, frames, mode)
		assert(mode and #list == #frames, "BulkMoveTo needs matching lists")
		for index, part in list do
			assert(part.Parent, "cannot move a part that is gone")
			part.CFrame = frames[index]
		end
	end,
}
ClassMethods.Sound = {
	Play = function(self)
		assert(self.SoundId ~= "", "sound without an id")
		self.Parent:SetAttribute("Plays", (self.Parent:GetAttribute("Plays") or 0) + 1)
	end,
}

return Instances
