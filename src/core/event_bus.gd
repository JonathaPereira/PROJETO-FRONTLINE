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
signal local_hit_confirmed(is_kill: bool, is_critical: bool)

@warning_ignore("unused_signal")
signal local_player_damaged(amount: float)

@warning_ignore("unused_signal")
signal local_player_damaged_from(world_source_pos: Vector3, trauma: float)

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

@warning_ignore("unused_signal")
signal loadout_feedback(peer_id: int, success: bool, msg: String)

@warning_ignore("unused_signal")
signal field_objective_updated(active: bool, objective: StringName, title: String, progress: float, time_left: float, world_pos: Vector3)

@warning_ignore("unused_signal")
signal field_objective_resolved(success: bool, title: String, reward_summary: String)

@warning_ignore("unused_signal")
signal act_changed(act_index: int, act_title: String, act_subtitle: String)

@warning_ignore("unused_signal")
signal super_horde_started(wave_index: int)

@warning_ignore("unused_signal")
signal wave_readiness_changed(ready_ids: Array[int], participant_count: int)

@warning_ignore("unused_signal")
signal weapon_draft_offered(peer_id: int, options: Array)

@warning_ignore("unused_signal")
signal weapon_draft_selected(peer_id: int, weapon_idx: int, element_mode: int)
