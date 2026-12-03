extends Node
## Barramento local de eventos desacoplados para UI, VFX e Áudio.
## Nunca propaga eventos pela rede diretamente; a rede usa MultiplayerSpawner, Synchronizer e RPCs.

@warning_ignore("unused_signal")
signal core_status_changed(shield: float, max_shield: float, hull: float, max_hull: float, state: int)

@warning_ignore("unused_signal")
signal core_under_attack(world_position: Vector3)

@warning_ignore("unused_signal")
signal phase_changed(phase_id: int, wave_index: int, active_enemies: int)

@warning_ignore("unused_signal")
signal phase_timer_updated(seconds_left: float)

@warning_ignore("unused_signal")
signal wallet_updated(peer_id: int, new_balance: int, delta: int, reason: StringName)

@warning_ignore("unused_signal")
signal scoreboard_updated(entries: Array[Dictionary])

@warning_ignore("unused_signal")
signal player_life_state_changed(peer_id: int, state: int, timer_remaining: float)

@warning_ignore("unused_signal")
signal structure_event(event_type: StringName, world_position: Vector3, owner_peer_id: int)

@warning_ignore("unused_signal")
signal cards_offered(peer_id: int, card_ids: Array[StringName])

@warning_ignore("unused_signal")
signal card_selected(peer_id: int, card_id: StringName)

@warning_ignore("unused_signal")
signal boss_warning_triggered(boss_id: StringName)

@warning_ignore("unused_signal")
signal boss_defeated(boss_id: StringName)

@warning_ignore("unused_signal")
signal local_hit_confirmed(is_kill: bool)

@warning_ignore("unused_signal")
signal local_player_damaged(amount: float)

@warning_ignore("unused_signal")
signal radio_transmission_received(speaker: String, message: String)

@warning_ignore("unused_signal")
signal story_objective_updated(summary: String)

@warning_ignore("unused_signal")
signal local_hazard_state_changed(hazard_type: StringName, active: bool)

@warning_ignore("unused_signal")
signal stage_transition_started(next_map_id: StringName, next_map_name: String, stage_number: int)

@warning_ignore("unused_signal")
signal stage_portal_spawned(world_position: Vector3, next_map_name: String)
