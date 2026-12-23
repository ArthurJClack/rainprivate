#pragma once
#include "layout.gen.h"

namespace sbr {

// The engine's dyno curves and gear ratios (Drivetrain.curve_rpm / curve_on / curve_off / gears:
// 32-bit floats, as the PackedFloat32Arrays hold them).
struct Curves {
	const float *rpm;
	const float *on;
	const float *off;
	int n;
	const float *gears;
	int n_gears;
};

// buf: BUF_SIZE doubles (car block, 4 wheel blocks, events). See native/gen_layout.py.
void car_substeps(double *buf, const Curves &cv);
// s: S_SIZE doubles.
void suspension(double *s);

} // namespace sbr
