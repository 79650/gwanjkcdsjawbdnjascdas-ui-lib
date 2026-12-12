-- qustah-ui-lib: the 1.49 additions on one tab - Metrics, Spacer, card rules, label / info dots, cheap setters and
-- forgiving dropdowns. Everything ticks once a second so the live parts can be seen moving.
local Lib = loadstring(game:HttpGet("https://raw.githubusercontent.com/79650/gwanjkcdsjawbdnjascdas-ui-lib/refs/heads/main/qustah-ui-lib/dist/qustah-ui-lib.lua"))()

local Window = Lib:CreateWindow({
	Title = "Qustāh",
	Version = "Demo",
	Folder = "QustahDemo",
	Size = Vector2.new(560, 420),
	-- CardRules = true,                  -- a line under every card title
})

local Tab = Window:Tab({ Title = "New", Icon = "sparkles" })
local Main = Tab:Page("Elements")
local Rules = Tab:Page("Card rules")

------------------------------------------------------------------------ Metrics: boxed numbers
local Run = Main:Card({ Title = "Collection", Icon = "gem", Rule = true })
local run = Run:Metrics({ Items = {
	"Current",
	{ Title = "Best", Value = 0, Color = "accent" },
	"Total",
} })
local stock = Run:Metrics({ Title = "Stock", Columns = 3, Items = { "Coins", "Crystals", "Pets", "Eggs", "Keys" } })   -- 5 items wrap to a second row

------------------------------------------------------------------------ Label dot + AutoHide
local Status = Main:Card({ Title = "Status", Icon = "radio", Side = "Right" })
local link = Status:Label({ Text = "Connecting", Dot = "warning" })
local notice = Status:Label({ Text = "", Dot = "danger", AutoHide = true })    -- only shows while it has text
Status:Spacer(8)
local metal = Status:Info({ Title = "Metallic targets", Value = "Lv. 0", Dot = "danger" })
local gold = Status:Info({ Title = "Golden targets", Value = "Lv. 0", Dot = "danger" })
local storage = Status:Progress({ Title = "Pet storage", Value = 0, Max = 100, Suffix = "pets" })

------------------------------------------------------------------------ Dropdown: any case, comma lists
local Pick = Main:Card({ Title = "Dropdowns", Icon = "list-checks", Side = "Right" })
local egg = Pick:Dropdown({ Title = "Egg", Items = { "Common", "Rare", "Mythic" } })
local keep = Pick:Dropdown({ Title = "Never shinify", Items = { "Dragon", "Lion", "Imp", "Wolf" }, Multi = true })
egg:Set("mythic")                       -- -> "Mythic"
keep:Set("dragon, lion; imp")           -- -> { "Dragon", "Lion", "Imp" } (old string configs still load)

------------------------------------------------------------------------ Card rules
local plain = Rules:Card({ Title = "Plain card" })
plain:Label("No line under the title.")
local ruled = Rules:Card({ Title = "Rule = true", Rule = true })
ruled:Label("A thin line under the title.")
local compact = Rules:Card({ Title = "Compact", Compact = true, Side = "Right" })
compact:Label("Compact cards have it by default.")
local bare = Rules:Card({ Title = "Compact, Rule = false", Compact = true, Rule = false, Side = "Right" })
bare:Label("...unless it is turned off.")
local toggled = Rules:Card({ Title = "SetRule", Side = "Right" })
toggled:Toggle({ Title = "Line under this title", Callback = function(on) toggled:SetRule(on) end })

------------------------------------------------------------------------ live values (Set calls with an unchanged value cost nothing)
local current, best, total, pets = 0, 0, 0, 0
task.spawn(function()
	while task.wait(1) do
		current = (current + math.random(0, 3)) % 25
		best = math.max(best, current)
		total = total + current
		pets = math.min(100, pets + math.random(0, 4))

		run:Set("Current", current)
		run:Set("Best", best)
		run:Set(3, total, total > 200 and "success" or nil)
		stock:Set("Coins", total * 15)
		stock:Set("Crystals", math.floor(total / 4))
		stock:Set("Pets", pets)

		link:Set(current > 0 and "Connected" or "Connecting")
		link:SetDot(current > 0 and "success" or "warning")
		notice:Set(pets >= 90 and "Pet storage almost full" or "")

		local metalLv, goldLv = math.min(5, math.floor(total / 60)), math.min(5, math.floor(total / 120))
		metal:Set("Lv. " .. metalLv)
		metal:SetDot(metalLv >= 5 and "success" or "danger")
		gold:Set("Lv. " .. goldLv)
		gold:SetDot(goldLv >= 5 and "success" or "danger")
		storage:Set(pets)
		storage:SetColor(pets >= 90 and "danger" or nil)
	end
end)

Window:SettingsTab()
