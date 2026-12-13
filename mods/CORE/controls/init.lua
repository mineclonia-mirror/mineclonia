controls = {}
controls.players = {}

controls.registered_on_press = {}
function controls.register_on_press(func)
	controls.registered_on_press[#controls.registered_on_press+1] = func
end

controls.registered_on_release = {}
function controls.register_on_release(func)
	controls.registered_on_release[#controls.registered_on_release+1] = func
end

controls.registered_on_hold = {}
function controls.register_on_hold(func)
	controls.registered_on_hold[#controls.registered_on_hold+1]=func
end

core.register_on_joinplayer(function(player)
	local name = player:get_player_name()
	controls.players[name] = {
		jump={false},
		right={false},
		left={false},
		LMB={false},
		RMB={false},
		sneak={false},
		aux1={false},
		down={false},
		up={false},
		zoom={false},
		dig={false},
		place={false}
	}
end)

core.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	controls.players[name] = nil
end)

mcl_player.register_globalstep(function(player)
	local player_name = player:get_player_name()
	local player_controls = player:get_player_control()
	for cname, cbool in pairs(player_controls) do
		if not controls.players[player_name] then
			-- player timed out but is still provided by get_connected_players(), disregard
			break
		end

		--Press a key
		if cbool==true and controls.players[player_name][cname][1]==false then
			for _, func in pairs(controls.registered_on_press) do
				func(player, cname)
			end
			controls.players[player_name][cname] = {true, core.get_us_time()}
		elseif cbool==true and controls.players[player_name][cname][1]==true then
			local elapsed = core.get_us_time() - controls.players[player_name][cname][2]
			for _, func in pairs(controls.registered_on_hold) do
				func(player, cname, elapsed/1000000, elapsed)
			end
		--Release a key
		elseif cbool==false and controls.players[player_name][cname][1]==true then
			local elapsed = core.get_us_time() - controls.players[player_name][cname][2]
			for _, func in pairs(controls.registered_on_release) do
				func(player, cname, elapsed/1000000, elapsed)
			end
			controls.players[player_name][cname] = {false}
		end
	end
end)
