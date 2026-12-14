namespace math {
    import double radians_per_degree() from "math";
}

namespace door {
    string lower(const string &in text) {
        string result = text;
        for (uint index = 0; index < result.length(); ++index)
            if (result[index] >= 65 && result[index] <= 90) result[index] += 32;
        return result;
    }

    string fixup_key(const string &in name) {
        return lower(name.substr(name.substr(0, 1) == "$" ? 1 : 0));
    }

    string field(const array<editor::Field> &in fields, const string &in name, const string &in fallback = "") {
        for (uint index = 0; index < fields.length(); ++index)
            if (fixup_key(fields[index].name) == fixup_key(name)) return fields[index].value;
        return fallback;
    }

    void set_field(array<editor::Field> &inout fields, const string &in name, const string &in value) {
        for (uint index = 0; index < fields.length(); ++index)
            if (fixup_key(fields[index].name) == fixup_key(name)) {
                fields[index].value = value;
                return;
            }
        fields.insertLast(editor::Field(name, value));
    }

    uint64 hash_integer(uint64 hash, uint64 value) {
        for (uint index = 0; index < 8; ++index) {
            hash ^= value & 0xff;
            hash *= uint64(1099511628211);
            value >>= 8;
        }
        return hash;
    }

    uint64 hash_text(uint64 hash, const string &in text) {
        hash = hash_integer(hash, text.length());
        for (uint index = 0; index < text.length(); ++index) {
            hash ^= text[index];
            hash *= uint64(1099511628211);
        }
        return hash;
    }

    uint choose(uint64 seed, uint count) {
        // Native prerelease layout algorithm: FNV-1a domains, SplitMix64 rejection sampling.
        uint64 bound = count;
        uint64 reject_below = (uint64(0) - bound) % bound;
        for (;;) {
            seed += uint64(0x9e3779b97f4a7c15);
            uint64 value = seed;
            value = (value ^ (value >> 30)) * uint64(0xbf58476d1ce4e5b9);
            value = (value ^ (value >> 27)) * uint64(0x94d049bb133111eb);
            value ^= value >> 31;
            if (value >= reject_below) return uint(value % bound);
        }
        return 0;
    }

    string attachment(const editor::Item &in item) {
        return item.pose.normal.z > 0 ? "floor" : item.pose.normal.z < 0 ? "ceiling" : "horizontal";
    }

    class CorridorSelection {
        string diagnostic, attachment, mode, direction;
        editor::CorridorCandidate candidate;
        array<editor::Field> fixups;
    }

    bool configured_corridor(const editor::Item &in item, const array<editor::Field> &in options,
                             string &out source) {
        source = "";
        if (attachment(item) != "horizontal" || item.child == "coop_entry") return true;
        string setting = item.child == "entry" ? "sp_entry_corridor" :
                         item.child == "exit" ? "sp_exit_corridor" : "coop_exit_corridor";
        string choice = field(options, setting, "Automatic");
        if (choice == "Automatic") return true;
        array<string> choices, sources;
        if (item.child == "entry") {
            choices = {"Entrance 1", "Right Tubes", "Entrance 3", "Entrance 4", "Entrance 5",
                       "Entrance 6", "Entrance 7", "Over White Left", "Over Right Turn", "Over Small Right"};
            sources = {"door:sp_entry_corridor_1", "door:sp_entry_right_tubes", "door:sp_entry_corridor_3",
                       "door:sp_entry_corridor_4", "door:sp_entry_corridor_5", "door:sp_entry_corridor_6",
                       "door:sp_entry_corridor_7", "door:sp_entry_over_white_left",
                       "door:sp_entry_over_right_turn", "door:sp_entry_over_small_right"};
        } else {
            choices = {"Exit 1", "Exit 2", "Exit 3", "Exit 4"};
            string prefix = item.child == "exit" ? "door:sp_exit_corridor_" : "door:coop_exit_corridor_";
            sources = {prefix + "1", prefix + "2", prefix + "3", prefix + "4"};
        }
        int index = choices.find(choice);
        if (index < 0) return false;
        source = resource::engine_path(sources[index]);
        return true;
    }

    CorridorSelection select_corridor(const editor::ContentSnapshot &in content, const editor::Item &in item,
                                      const array<editor::Field> &in options) {
        CorridorSelection result;
        result.attachment = attachment(item);
        result.mode = item.child == "coop_entry" || item.child == "coop_exit" ? "coop" : "sp";
        result.direction = is_entry(item) ? "entry" : "exit";
        int saved = int(parseInt(item.saved("DoorInstanceID", "-1")));
        int group_index = -1;
        for (uint index = 0; index < content.corridors.length(); ++index)
            if (content.corridors[index].mode == result.mode &&
                content.corridors[index].direction == result.direction &&
                content.corridors[index].attachment == result.attachment) {
                if (group_index >= 0) {
                    result.diagnostic = "The selected corridor group is ambiguous.";
                    return result;
                }
                group_index = int(index);
            }
        if (saved < 0 || group_index < 0 || content.corridors[group_index].candidates.length() == 0) {
            result.diagnostic = "Door export requires a persistent index and an enabled corridor group.";
            return result;
        }
        const editor::CorridorGroup@ group = content.corridors[group_index];
        uint count = group.candidates.length();
        uint selected = uint(saved) % count;
        string configured;
        if (!configured_corridor(item, options, configured)) {
            result.diagnostic = "The configured corridor choice is invalid.";
            return result;
        }
        if (configured != "") {
            int match = -1;
            for (uint index = 0; index < count; ++index)
                if (lower(group.candidates[index].instance) == lower(configured)) {
                    if (match >= 0) {
                        result.diagnostic = "The configured corridor is ambiguous.";
                        return result;
                    }
                    match = int(index);
                }
            if (match < 0) {
                result.diagnostic = "The configured corridor is not available in the selected corridor group: " + configured;
                return result;
            }
            selected = uint(match);
        } else {
            int maximum = is_entry(item) ? (result.mode == "sp" ? 7 : 1) : 4;
            if (count > uint(maximum)) {
                uint64 seed = hash_text(content.layout_seed, "corridor");
                seed = hash_text(seed, result.mode);
                seed = hash_text(seed, result.direction);
                selected = choose(hash_integer(seed, uint64(saved)), count);
            }
        }
        result.candidate = group.candidates[selected];
        if (result.candidate.instance == "" || result.candidate.legacy || result.candidate.conflicting_options) {
            result.diagnostic = "The selected corridor has no source or has unsupported legacy/conflicting options.";
            return result;
        }
        result.fixups = result.candidate.fixups;
        array<string> option_ids, option_fixups;
        for (uint index = 0; index < result.candidate.options.length(); ++index) {
            editor::ContentOption option = result.candidate.options[index];
            string key = fixup_key(option.fixup);
            if (!option.has_definition || option.used_fallback || option.id == "" || key == "" ||
                (!option.is_global && !option.is_corridor_specific) || option.values.length() == 0 ||
                (option.resolution != 3 && option.resolution != 5) ||
                option_ids.find(lower(option.id)) >= 0 || option_fixups.find(key) >= 0 ||
                (option.has_configured_value ? option.configured_value : option.default_value) != option.selected) {
                result.diagnostic = "The selected corridor has unresolved or ambiguous option declarations.";
                return result;
            }
            option_ids.insertLast(lower(option.id));
            option_fixups.insertLast(key);
            if (option.resolution == 3) {
                if (option.selected != "<RANDOM>") {
                    result.diagnostic = "The selected corridor has an inconsistent random option.";
                    return result;
                }
                uint64 seed = hash_text(content.layout_seed, "corr_opt");
                seed = hash_text(seed, option.id);
                seed = hash_text(seed, result.mode);
                seed = hash_text(seed, result.direction);
                option.selected = option.values[choose(seed, option.values.length())];
            }
            if (option.values.find(option.selected) < 0 || option.selected == "<RANDOM>") {
                result.diagnostic = "The selected corridor option has no authored value.";
                return result;
            }
            set_field(result.fixups, option.fixup, option.selected);
        }
        set_field(result.fixups, "$attach", result.attachment == "floor" ? "down" :
                                             result.attachment == "ceiling" ? "up" : "horizontal");
        set_field(result.fixups, "$type", result.direction);
        set_field(result.fixups, "$attachment", result.attachment);
        set_field(result.fixups, "$direction", result.attachment == "horizontal" ? "horizontal" :
                  (result.attachment == "floor") == is_entry(item) ? "up" : "down");
        return result;
    }

    editor::ContentQueries export_content_queries(const editor::ExportInput &in input) {
        editor::ContentQueries result;
        result.corridors = true;
        return result;
    }

    editor::ProfileOptionQueries export_profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        if (input.content.style == "BEE2_CLEAN")
            result.keys = {"VALVE_MANDATORY:doorcameras", "VALVE_MANDATORY:exitsignage",
                           "VALVE_MANDATORY:restartonexit"};
        return result;
    }

    editor::SpatialQueries export_spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        if (input.content.style == "BEE2_CLEAN" && input.item.child == "entry")
            result.item_types = {"door.exit"};
        return result;
    }

    editor::Vector corridor_angles(const editor::Item &in item) {
        editor::Vector angles = item.angles + item.render_angles;
        double radians = math::radians_per_degree();
        double pitch = angles.x * radians, yaw = angles.y * radians, roll = angles.z * radians;
        editor::Vector forward(cos(pitch) * cos(yaw), cos(pitch) * sin(yaw), -sin(pitch));
        if (attachment(item) == "horizontal")
            forward = editor::Vector(cos(roll) * sin(pitch) * cos(yaw) + sin(roll) * sin(yaw),
                                     cos(roll) * sin(pitch) * sin(yaw) - sin(roll) * cos(yaw),
                                     cos(roll) * cos(pitch));
        return editor::Vector(0, atan2(forward.y, forward.x) / radians, 0);
    }

    void apply_fixups(InstanceDraft@ instance, const array<editor::Field> &in fixups) {
        for (uint index = 0; index < fixups.length(); ++index) {
            string key = fixup_key(fixups[index].name);
            if (key != "exit_fizzler_resource" && key != "exit_sign_resource" && key != "exit_no_sign_resource")
                instance.fixup("$" + key, fixups[index].value);
        }
    }
}
