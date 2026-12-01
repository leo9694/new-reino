extends RefCounted


static func qualifies(drop: float, run: float, discharge: float, aridity: float) -> bool:
	return drop > 1.55 and drop / maxf(run, 0.01) > 0.18 and discharge > lerpf(0.045, 0.56, aridity)


static func interpolation(t: float) -> float:
	# Leave a short lip and plunge pool around the steeper middle section.
	return lerpf(t, smoothstep(0.27, 0.73, t), 0.86)
