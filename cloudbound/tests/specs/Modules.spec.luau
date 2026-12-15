-- Every shared module loads outside the engine (Net needs live services and is checked statically)
return function(t)
	local ENGINE_ONLY = { Net = true }
	for _, module in t.Loader.SharedModules() do
		if not ENGINE_ONLY[module.Path] then
			t.it("loads " .. module.Path, function()
				local result = t.Load(module.Path)
				t.expect(type(result) == "table").toBeTruthy()
			end)
		end
	end
end
