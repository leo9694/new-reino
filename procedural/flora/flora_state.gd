extends RefCounted
## Versioned snapshots of an ecological experiment. Keep 64-bit species IDs intact.

const Population = preload("res://procedural/flora/flora_population.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const FORMAT: int = 1
const MAX_CELLS: int = 256
const MAX_BYTES: int = 4194304
const SOIL_PROPERTIES: Array[StringName] = [&"altitude", &"slope", &"temperature", &"desert", &"humidity",
		&"depth_m", &"bank_influence", &"retention", &"fertility", &"water", &"nutrients", &"organic", &"cover", &"shade", &"space"]


static func snapshot(plot: Population, center: Vector2i) -> Dictionary:
	var rows: Array = []
	var keys: Array[Vector2i] = plot.cells.keys()
	keys.sort()
	for key: Vector2i in keys:
		rows.append(cell_row(key, plot.cells[key]))
	return {"format": FORMAT, "flora": Seed.FLORA_VERSION, "seed": plot.catalog.world_seed, "day": plot.day,
			"center": center, "abundance": plot.abundance, "cells": rows}


static func cell_row(key: Vector2i, cell: Population.Cell) -> Array:
	var values := PackedFloat64Array()
	for property: StringName in SOIL_PROPERTIES:
		values.append(cell.soil.get(property))
	var residents: Array = []
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		var cohort: Population.Cohort = cell.residents[id]
		var entry: Array = [id, PackedFloat64Array([cohort.juveniles, cohort.adults, cohort.old, cohort.seeds, cohort.biomass]),
				cohort.last_germination]
		if not cohort.tissues.is_empty() or cohort.strain >= 0 or cohort.seed_strain >= 0.0:
			entry.append(cohort.tissues)
		if cohort.strain >= 0 or cohort.seed_strain >= 0.0:
			entry.append(Vector2(cohort.strain, cohort.seed_strain))
		residents.append(entry)
	var result: Array = [key, values, cell.soil.inundated, cell.pressure, cell.litter, residents]
	if cell.soil.bucket != null:
		var bucket: Dictionary = cell.soil.bucket.snapshot()
		if cell.soil.biome >= 0:
			bucket["biome"] = cell.soil.biome
			if cell.soil.water_current > 0.0 or cell.soil.water_lake:
				bucket["aquatic_flow"] = Vector2(cell.soil.water_current, float(cell.soil.water_lake))
		result.append(bucket)
	return result


static func restore(book: Catalog, data: Dictionary) -> Population:
	if data.get("format") != FORMAT or data.get("flora") != Seed.FLORA_VERSION or data.get("seed") != book.world_seed:
		return null
	var rows = data.get("cells")
	if not rows is Array or rows.is_empty() or rows.size() > MAX_CELLS 			or not data.get("day") is int or data.day < 0 or not data.get("center") is Vector2i:
		return null
	var plot := Population.new(book)
	plot.day = data.day
	plot.abundance = clampf(float(data.get("abundance", 0.0)), 0.0, 1.0)
	for row in rows:
		if not row is Array or row.size() not in [6, 7] or not row[0] is Vector2i or plot.cells.has(row[0]) 				or not row[1] is PackedFloat64Array or row[1].size() != SOIL_PROPERTIES.size() 				or not row[2] is bool or not row[5] is Array or row[5].size() > book.species.size():
			return null
		var soil := Soil.new()
		for i: int in range(SOIL_PROPERTIES.size()):
			if not is_finite(row[1][i]):
				return null
			soil.set(SOIL_PROPERTIES[i], row[1][i])
		soil.inundated = row[2]
		if row.size() == 7:
			if not row[6] is Dictionary:
				return null
			var biome: Variant = row[6].get("biome", -1)
			if not biome is int or biome < -1 or biome >= Catalog.Registry.BIOME_CAPACITY:
				return null
			soil.biome = biome
			soil.activate(Soil.center(row[0]), book.world_seed)
			if not soil.bucket.restore(row[6]):
				return null
			soil.sync_indices()
			var flow: Variant = row[6].get("aquatic_flow", Vector2.ZERO)
			if not flow is Vector2 or not flow.is_finite():
				return null
			soil.water_current = clampf(flow.x, 0.0, 1.0)
			soil.water_lake = flow.y > 0.5
			soil.update_aquatic(lerpf(0.0, 30.0, soil.temperature))
		plot.add_cell(row[0], soil, false)
		var cell: Population.Cell = plot.cells[row[0]]
		if not row[3] is float or not row[4] is float or not is_finite(row[3]) or not is_finite(row[4]) or minf(row[3], row[4]) < 0.0:
			return null
		cell.pressure = row[3]
		cell.litter = row[4]
		for entry in row[5]:
			if not entry is Array or entry.size() not in [2, 3, 4, 5] or not entry[0] is int or not book.by_id.has(entry[0]) 					or not entry[1] is PackedFloat64Array or entry[1].size() != 5 or cell.residents.has(entry[0]):
				return null
			if entry.size() >= 3 and (not entry[2] is int or entry[2] < -1 or entry[2] > plot.day):
				return null
			for value: float in entry[1]:
				if value < 0.0 or not is_finite(value):
					return null
			var cohort := Population.Cohort.new()
			cohort.juveniles = entry[1][0]
			cohort.adults = entry[1][1]
			cohort.old = entry[1][2]
			cohort.seeds = entry[1][3]
			cohort.biomass = entry[1][4]
			if entry.size() >= 3:
				cohort.last_germination = entry[2]
			if entry.size() >= 4:
				var tissues: Variant = entry[3]
				if not tissues is PackedFloat32Array or (tissues.size() != Population.ResourceProfile.LABELS.size()
						and not (tissues.is_empty() and entry.size() == 5)):
					return null
				for tissue: float in tissues:
					if not is_finite(tissue) or tissue < 0.0:
						return null
				if Population.ResourceProfile.sum(tissues) > cohort.biomass + 0.00001:
					return null
				cohort.tissues = tissues
			if entry.size() == 5:
				var genetic: Variant = entry[4]
				if not genetic is Vector2 or not genetic.is_finite() or genetic.x not in [-1.0, 0.0, 1.0] \
						or (genetic.y != -1.0 and (genetic.y < 0.0 or genetic.y > 1.0)):
					return null
				cohort.strain = int(genetic.x)
				cohort.seed_strain = genetic.y
			cell.residents[entry[0]] = cohort
	return plot if plot.cells.has(data.center) else null


static func save(path: String, data: Dictionary) -> Error:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var(data, false)
	var status: Error = file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(path + ".tmp", path)


static func load_snapshot(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {}
	var data = file.get_var(false)
	return data if data is Dictionary else {}
