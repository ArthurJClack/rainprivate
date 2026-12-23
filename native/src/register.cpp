// Godot side of the car physics core: one RefCounted class, SbrNative, found by name at run time
// (src/car/native/native.gd), so the game still parses and runs without the library.
#include "core.h"

#include <gdextension_interface.h>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>

using namespace godot;

class SbrNative : public RefCounted {
	GDCLASS(SbrNative, RefCounted)

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("abi"), &SbrNative::abi);
		ClassDB::bind_method(D_METHOD("car_substeps", "buf", "curve_rpm", "curve_on", "curve_off", "gears"), &SbrNative::car_substeps);
		ClassDB::bind_method(D_METHOD("suspension", "buf"), &SbrNative::suspension);
	}

public:
	int abi() const { return sbr::ABI; }

	// Returns the buffer after the substeps (the same storage when nothing else holds it), or an
	// empty array when the input isn't what this build expects - the caller then runs the scripts.
	PackedFloat64Array car_substeps(PackedFloat64Array buf, const PackedFloat32Array &curve_rpm, const PackedFloat32Array &curve_on,
			const PackedFloat32Array &curve_off, const PackedFloat32Array &gears) {
		const int n = (int)curve_rpm.size();
		if (buf.size() != sbr::BUF_SIZE || n < 1 || curve_on.size() != n || curve_off.size() != n || gears.size() < 1) {
			return PackedFloat64Array();
		}
		double *b = buf.ptrw();
		const int subs = (int)b[sbr::C_N_SUB];
		if (subs < 1 || subs > 64) {
			return PackedFloat64Array();
		}
		sbr::Curves cv;
		cv.rpm = curve_rpm.ptr();
		cv.on = curve_on.ptr();
		cv.off = curve_off.ptr();
		cv.n = n;
		cv.gears = gears.ptr();
		cv.n_gears = (int)gears.size();
		sbr::car_substeps(b, cv);
		return buf;
	}

	PackedFloat64Array suspension(PackedFloat64Array buf) {
		if (buf.size() != sbr::S_SIZE) {
			return PackedFloat64Array();
		}
		double *b = buf.ptrw();
		const int n = (int)b[sbr::S_N];
		if (n < 1 || n > 64) {
			return PackedFloat64Array();
		}
		sbr::suspension(b);
		return buf;
	}
};

void sbr_register_synth();

static void init_module(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(SbrNative);
	sbr_register_synth();
}

static void term_module(ModuleInitializationLevel p_level) {
}

extern "C" {
GDExtensionBool GDE_EXPORT sbr_native_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(init_module);
	init_obj.register_terminator(term_module);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
