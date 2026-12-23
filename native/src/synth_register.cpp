// Godot side of the sound sim (synth.h): SbrSynthStream / SbrSynthPlayback (an AudioStream whose
// samples are generated on the audio thread from parameters the game sets) and SbrReflections (a
// bus effect: early echoes). Found by name at run time (res://src/audio/sound_sim.gd), so the game
// runs on its recordings without the library.
#include "synth.h"

#include <godot_cpp/classes/audio_effect.hpp>
#include <godot_cpp/classes/audio_effect_instance.hpp>
#include <godot_cpp/classes/audio_frame.hpp>
#include <godot_cpp/classes/audio_server.hpp>
#include <godot_cpp/classes/audio_stream.hpp>
#include <godot_cpp/classes/audio_stream_playback_resampled.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <memory>
#include <vector>

using namespace godot;

class SbrSynthPlayback : public AudioStreamPlaybackResampled {
	GDCLASS(SbrSynthPlayback, AudioStreamPlaybackResampled)

public:
	std::shared_ptr<sbr::Shared> shared;
	sbr::Voice *voice = nullptr;
	int kind = 0;
	float rate = 44100.0f;
	bool active = false;
	double mixed = 0.0;

	~SbrSynthPlayback() {
		delete voice;
	}
	void _start(double p_from_pos) override {
		if (!voice) {
			voice = new sbr::Voice();
		}
		voice->init(kind, rate, (uint32_t)(uintptr_t)this * 2654435761u);
		mixed = 0.0;
		begin_resample();
		active = true;
	}
	void _stop() override { active = false; }
	bool _is_playing() const override { return active; }
	int32_t _get_loop_count() const override { return 0; }
	double _get_playback_position() const override { return mixed / rate; }
	void _seek(double p_position) override {}
	void _tag_used_streams() override {}
	float _get_stream_sampling_rate() const override { return rate; }
	int32_t _mix_resampled(AudioFrame *p_dst, int32_t p_frames) override {
		if (!active || !voice || !shared) {
			for (int i = 0; i < p_frames; i++) {
				p_dst[i].left = 0.0f;
				p_dst[i].right = 0.0f;
			}
			return p_frames;
		}
		voice->mix(*shared, reinterpret_cast<float *>(p_dst), p_frames);
		mixed += p_frames;
		return p_frames;
	}

protected:
	static void _bind_methods() {}
};

class SbrSynthStream : public AudioStream {
	GDCLASS(SbrSynthStream, AudioStream)

	std::shared_ptr<sbr::Shared> shared = std::make_shared<sbr::Shared>();
	int kind = 0;
	float rate = 44100.0f;
	sbr::Voice *offline = nullptr;

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("abi"), &SbrSynthStream::abi);
		ClassDB::bind_method(D_METHOD("set_kind", "kind"), &SbrSynthStream::set_kind);
		ClassDB::bind_method(D_METHOD("get_kind"), &SbrSynthStream::get_kind);
		ClassDB::bind_method(D_METHOD("set_rate", "hz"), &SbrSynthStream::set_rate);
		ClassDB::bind_method(D_METHOD("get_rate"), &SbrSynthStream::get_rate);
		ClassDB::bind_method(D_METHOD("set_param", "index", "value"), &SbrSynthStream::set_param);
		ClassDB::bind_method(D_METHOD("get_param", "index"), &SbrSynthStream::get_param);
		ClassDB::bind_method(D_METHOD("set_params", "first", "values"), &SbrSynthStream::set_params);
		ClassDB::bind_method(D_METHOD("set_config", "values"), &SbrSynthStream::set_config);
		ClassDB::bind_method(D_METHOD("set_pulses", "data", "rpm", "throttle"), &SbrSynthStream::set_pulses);
		ClassDB::bind_method(D_METHOD("set_pulses_s16", "data", "rpm", "throttle"), &SbrSynthStream::set_pulses_s16);
		ClassDB::bind_method(D_METHOD("trigger", "type", "a", "b"), &SbrSynthStream::trigger);
		ClassDB::bind_method(D_METHOD("set_external", "address"), &SbrSynthStream::set_external);
		ClassDB::bind_method(D_METHOD("render", "frames"), &SbrSynthStream::render);
		ClassDB::bind_method(D_METHOD("ir_count"), &SbrSynthStream::ir_count);
		ClassDB::bind_method(D_METHOD("set_grain_bank", "slot", "data", "starts"), &SbrSynthStream::set_grain_bank);
		ClassDB::bind_method(D_METHOD("has_grain_bank", "slot"), &SbrSynthStream::has_grain_bank);
	}

public:
	~SbrSynthStream() {
		delete offline;
	}
	int abi() const { return sbr::SYNTH_ABI; }
	int ir_count() const;
	void set_kind(int p_kind) { kind = p_kind; }
	int get_kind() const { return kind; }
	void set_rate(float p_hz) { rate = p_hz < 30000.0f ? 22050.0f : 44100.0f; }
	float get_rate() const { return rate; }
	// (A NaN or infinity from the game would stay in a voice's filters: never let one in.)
	void set_param(int p_i, float p_v) {
		if (p_i >= 0 && p_i < sbr::N_PARAMS && std::isfinite(p_v)) {
			shared->p[p_i].store(p_v);
		}
	}
	float get_param(int p_i) const { return p_i >= 0 && p_i < sbr::N_PARAMS ? shared->p[p_i].load() : 0.0f; }
	void set_params(int p_first, const PackedFloat32Array &p_values) {
		const float *v = p_values.ptr();
		const int n = (int)p_values.size();
		for (int i = 0; i < n; i++) {
			const int k = p_first + i;
			if (k >= 0 && k < sbr::N_PARAMS && std::isfinite(v[i])) {
				shared->p[k].store(v[i]);
			}
		}
	}
	void set_config(const PackedFloat32Array &p_values) { shared->set_config(p_values.ptr(), (int)p_values.size()); }
	void set_pulses(const PackedFloat32Array &p_data, const PackedFloat32Array &p_rpm, const PackedFloat32Array &p_thr) {
		shared->set_pulses(p_data.ptr(), (int)p_data.size(), p_rpm.ptr(), (int)p_rpm.size(), p_thr.ptr(), (int)p_thr.size());
	}
	// Engine Simulator's own sound for the exhaust voice (ext_audio.h): `SbrEngineSim.ext_address()`, 0 = none.
	void set_external(int64_t p_address) { shared->ext.store((sbr::ExtAudio *)(uintptr_t)p_address); }
	// The same from little-endian 16 bit samples, as pulses.json holds them (no loop in the scripts).
	void set_pulses_s16(const PackedByteArray &p_data, const PackedFloat32Array &p_rpm, const PackedFloat32Array &p_thr) {
		const int n = (int)(p_data.size() / 2);
		std::vector<float> f((size_t)n);
		const uint8_t *b = p_data.ptr();
		for (int i = 0; i < n; i++) {
			f[i] = (float)(int16_t)(b[i * 2] | (b[i * 2 + 1] << 8)) * (1.0f / 32767.0f);
		}
		shared->set_pulses(f.data(), n, p_rpm.ptr(), (int)p_rpm.size(), p_thr.ptr(), (int)p_thr.size());
	}
	// The recorded tire sounds the tire voices are built from (one bank for the game; mono, 44.1 kHz).
	void set_grain_bank(int p_slot, const PackedFloat32Array &p_data, const PackedInt32Array &p_starts) { sbr::set_grain_bank(p_slot, p_data.ptr(), (int)p_data.size(), p_starts.ptr(), (int)p_starts.size()); }
	bool has_grain_bank(int p_slot) const { return sbr::grain_bank(p_slot) != nullptr; }
	void trigger(int p_type, float p_a, float p_b) { shared->trigger((float)p_type, p_a, p_b); }
	// Off line: the same voice, run right here (tests, and rendering clips to listen to).
	PackedVector2Array render(int p_frames) {
		PackedVector2Array out;
		if (p_frames <= 0 || p_frames > 44100 * 120) {
			return out;
		}
		if (!offline) {
			offline = new sbr::Voice();
			offline->init(kind, rate, 12345u);
		}
		out.resize(p_frames);
		offline->mix(*shared, reinterpret_cast<float *>(out.ptrw()), p_frames);
		return out;
	}

	Ref<AudioStreamPlayback> _instantiate_playback() const override {
		Ref<SbrSynthPlayback> pb;
		pb.instantiate();
		pb->shared = shared;
		pb->kind = kind;
		pb->rate = rate;
		return pb;
	}
	String _get_stream_name() const override { return "SbrSynth"; }
	double _get_length() const override { return 0.0; }
	bool _is_monophonic() const override { return true; }
};

class SbrReflections;

class SbrReflectionsInstance : public AudioEffectInstance {
	GDCLASS(SbrReflectionsInstance, AudioEffectInstance)

public:
	std::shared_ptr<sbr::ReflShared> shared;
	sbr::Reflections *fx = nullptr;

	~SbrReflectionsInstance() {
		delete fx;
	}
	void _process(const void *p_src, AudioFrame *p_dst, int32_t p_frames) override {
		if (!fx || !shared) {
			memcpy(p_dst, p_src, sizeof(AudioFrame) * p_frames);
			return;
		}
		fx->process(*shared, static_cast<const float *>(p_src), reinterpret_cast<float *>(p_dst), p_frames);
	}
	bool _process_silence() const override { return true; }

protected:
	static void _bind_methods() {}
};

class SbrReflections : public AudioEffect {
	GDCLASS(SbrReflections, AudioEffect)

	std::shared_ptr<sbr::ReflShared> shared = std::make_shared<sbr::ReflShared>();

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("set_tap", "index", "delay_s", "gain", "pan", "lowpass_hz"), &SbrReflections::set_tap);
		ClassDB::bind_method(D_METHOD("set_wet", "wet"), &SbrReflections::set_wet);
		ClassDB::bind_method(D_METHOD("tap_count"), &SbrReflections::tap_count);
	}

public:
	int tap_count() const { return sbr::REFL_TAPS; }
	void set_tap(int p_i, float p_delay, float p_gain, float p_pan, float p_lp) {
		if (p_i < 0 || p_i >= sbr::REFL_TAPS) {
			return;
		}
		shared->delay[p_i].store(p_delay);
		shared->gain[p_i].store(p_gain);
		shared->pan[p_i].store(p_pan);
		shared->lp[p_i].store(p_lp);
	}
	void set_wet(float p_wet) { shared->wet.store(p_wet); }
	Ref<AudioEffectInstance> _instantiate() override {
		Ref<SbrReflectionsInstance> ins;
		ins.instantiate();
		ins->shared = shared;
		ins->fx = new sbr::Reflections();
		ins->fx->init((float)AudioServer::get_singleton()->get_mix_rate());
		return ins;
	}
};

#include "ir.gen.h"
int SbrSynthStream::ir_count() const {
	return sbr::IR_COUNT;
}

void sbr_register_synth() {
	GDREGISTER_CLASS(SbrSynthPlayback);
	GDREGISTER_CLASS(SbrSynthStream);
	GDREGISTER_CLASS(SbrReflectionsInstance);
	GDREGISTER_CLASS(SbrReflections);
}
