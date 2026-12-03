class_name StoryMissionCatalog
extends RefCounted
## Catálogo estruturado das missões iniciais do Modo História — Operação Fronteira (Etapa 10).


static func get_missions() -> Array[Dictionary]:
	return [
		{
			"index": 1,
			"id": &"story_01_perimeter",
			"title": "Operação I — Perímetro em Alerta",
			"map_id": &"outpost_alpha",
			"map_label": "Posto Avançado Alfa",
			"wave_indices": [1, 2, 3],
			"relay_positions": [Vector3(-22.0, 0.0, -8.0), Vector3(22.0, 0.0, 8.0)],
			"briefing": "Reestabeleça o link de satélite ativando os 2 Relés de Comunicação no perímetro enquanto protege o CORE contra os primeiros enxames.",
			"intro_speaker": "Comandante Vance",
			"intro_radio": "Esquadrão em solo! Ative os 2 Relés de Comunicação no perímetro e segure o CORE até a onda 3.",
			"relay_done_radio": "Link orbital restaurado! Sucatas de emergência creditadas ao esquadrão.",
		},
		{
			"index": 2,
			"id": &"story_02_canyon",
			"title": "Operação II — Emboscada no Cânion",
			"map_id": &"canyon_depot",
			"map_label": "Cânion de Suprimentos",
			"wave_indices": [1, 2, 3, 4],
			"relay_positions": [Vector3(-13.2, 2.6, 13.2), Vector3(13.2, 2.6, -13.2)],
			"briefing": "Drones de Suporte com pulsos EMP avançam pelos gargalos. Suba pelas rampas até os decks do 1º andar (ou cruze as passarelas) para ativar os 2 Relés de Telemetria.",
			"intro_speaker": "Comandante Vance",
			"intro_radio": "Atenção no Cânion: suba as rampas até o 1º andar para ativar os 2 Relés elevados e neutralize os Drones EMP!",
			"relay_done_radio": "Telemetria elevada recuperada! Contenha a investida dos Brutamontes.",
		},
		{
			"index": 3,
			"id": &"story_03_colossus",
			"title": "Operação III — Cerco do Colosso",
			"map_id": &"outpost_alpha",
			"map_label": "Posto Avançado Alfa (Tempestade)",
			"wave_indices": [1, 2, 3, 4, 5],
			"relay_positions": [],
			"briefing": "Assalto final inimigo. Sobreviva a todas as 5 frentes e destrua o Colosso de Cerco para assegurar o setor Frontline.",
			"intro_speaker": "Comandante Vance",
			"intro_radio": "Alerta máximo: múltiplas assinaturas sísmicas detectadas ao norte. Prepare suas torretas para o Cerco Final!",
			"relay_done_radio": "Todas as defesas em alerta máximo!",
		},
	]


static func get_mission(mission_index: int) -> Dictionary:
	for m: Dictionary in get_missions():
		if int(m.get("index", 0)) == mission_index:
			return m
	return {}
