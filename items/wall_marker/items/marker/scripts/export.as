namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
}

namespace wall_marker {
    enum GeometryConstants {
        TILE_QUARTER_SIZE = 32,
        TILE_SAMPLE_OFFSET = 16,
        TILE_BLOCK_SIZE = 128,
        TILE_STRIP_OFFSET = 48,
        TILE_HALF_BLOCK = 64,
        TILE_HALF_QUARTER = 16,
        PHASE_COUNT = 4,
        MARKER_PLANE_OFFSET = 64,
        ALL_MAP_COLLISION_CONTENTS = 0x1ff
    }

    bool close_to(double first, double second) {
        return abs(first - second) <= 0.000001;
    }

    double component(const editor::Vector &in vector, int axis) {
        return axis == 0 ? vector.x : axis == 1 ? vector.y : vector.z;
    }

    void set_component(editor::Vector &inout vector, int axis, double value) {
        if (axis == 0) vector.x = value;
        else if (axis == 1) vector.y = value;
        else vector.z = value;
    }

    editor::Vector absolute(const editor::Vector &in vector) {
        return editor::Vector(abs(vector.x), abs(vector.y), abs(vector.z));
    }

    bool is_cardinal_axis(const editor::Vector &in vector) {
        int nonzero_components = 0;
        for (int axis = 0; axis < 3; ++axis) {
            double coordinate = component(vector, axis);
            if (abs(coordinate) <= 0.000001) continue;
            if (!close_to(abs(coordinate), 1)) return false;
            ++nonzero_components;
        }
        return nonzero_components == 1;
    }

    bool has_cardinal_orientation(const editor::Pose &in pose) {
        return is_cardinal_axis(pose.forward) && is_cardinal_axis(pose.normal) &&
               close_to(pose.forward.dot(pose.normal), 0);
    }

    int phase_component(const editor::Pose &in pose, int axis) {
        return axis == 0 ? pose.phase_x : axis == 1 ? pose.phase_y : pose.phase_z;
    }

    bool has_canonical_phase(const editor::Pose &in pose) {
        for (int axis = 0; axis < 3; ++axis)
            if (phase_component(pose, axis) < 0 ||
                phase_component(pose, axis) >= PHASE_COUNT)
                return false;
        return true;
    }

    editor::Vector phase_offset(const editor::Pose &in pose) {
        return editor::Vector(pose.phase_x * TILE_QUARTER_SIZE,
                              pose.phase_y * TILE_QUARTER_SIZE,
                              pose.phase_z * TILE_QUARTER_SIZE);
    }

    bool is_tile_quarter_center(double position) {
        double in_block = position - floor(position / TILE_BLOCK_SIZE) * TILE_BLOCK_SIZE;
        double quarter = (in_block - TILE_SAMPLE_OFFSET) / TILE_QUARTER_SIZE;
        return close_to(quarter, round(quarter));
    }

    bool is_tile_block_center(double position) {
        double block_center = floor(position / TILE_BLOCK_SIZE) * TILE_BLOCK_SIZE + TILE_HALF_BLOCK;
        return close_to(position, block_center);
    }

    string build_tile_patches(const editor::Vector &in origin, const editor::Pose &in pose,
                              array<editor::TilePatternPatch> &out patches) {
        if (!has_cardinal_orientation(pose))
            return "Wall Marker requires cardinal instance orientation.";
        if (!has_canonical_phase(pose))
            return "Wall Marker requires canonical grid phase.";

        const editor::Vector lateral = pose.normal.cross(pose.forward);
        const editor::Vector phase = phase_offset(pose);
        const editor::Vector phased_origin = origin + phase;
        array<int> source_rows = {0, PHASE_COUNT - 1};
        for (uint row_index = 0; row_index < source_rows.length(); ++row_index) {
            const int row = source_rows[row_index];
            const editor::Vector center =
                origin + math::rotate_local(
                    editor::Vector(0, TILE_STRIP_OFFSET - TILE_QUARTER_SIZE * row,
                                   -MARKER_PLANE_OFFSET), pose);
            const editor::Vector alignment_sample =
                center + pose.forward * TILE_STRIP_OFFSET + phase;
            bool is_aligned = true;
            for (int axis = 0; axis < 3; ++axis)
                if (!close_to(component(pose.normal, axis), 1) &&
                    !close_to(component(pose.normal, axis), -1))
                    is_aligned = is_aligned && is_tile_quarter_center(component(alignment_sample, axis));
            if (!is_aligned) continue;

            for (int axis = 0; axis < 3; ++axis) {
                if (close_to(component(pose.normal, axis), 1) ||
                    close_to(component(pose.normal, axis), -1))
                    continue;
                if (!is_tile_block_center(component(phased_origin, axis)))
                    return "Wall Marker offset requires source tile-pattern grouping.";
            }

            const editor::Vector extent =
                absolute(pose.forward) * TILE_HALF_BLOCK + absolute(lateral) * TILE_HALF_QUARTER;
            editor::TilePatternPatch patch;
            patch.minimum = center - extent;
            patch.maximum = center + extent;
            patch.normal = pose.normal;
            patch.pattern = "4x4";
            patches.insertLast(patch);
        }
        if (patches.length() == 1)
            return "Wall Marker requires two aligned tile strips.";
        return "";
    }

    editor::Vector component_minimum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(first.x < second.x ? first.x : second.x,
                              first.y < second.y ? first.y : second.y,
                              first.z < second.z ? first.z : second.z);
    }

    editor::Vector component_maximum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(first.x > second.x ? first.x : second.x,
                              first.y > second.y ? first.y : second.y,
                              first.z > second.z ? first.z : second.z);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) {
            result.diagnostic = "Wall Marker has no signal ports.";
            return result;
        }
        // map_collision.hpp::detail::ALL_CONTENTS is 0x1ff; the marker emits no collision geometry.
        result.known_collision_contents = ALL_MAP_COLLISION_CONTENTS;
        result.diagnostic = build_tile_patches(input.origin, input.item.pose, result.tile_patches);
        return result;
    }

    editor::FinalTileQueries export_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        array<editor::TilePatternPatch> patches;
        if (build_tile_patches(input.origin, input.item.pose, patches) != "" || patches.length() != 2)
            return result;

        editor::Vector minimum = component_minimum(patches[0].minimum, patches[1].minimum);
        editor::Vector maximum = component_maximum(patches[0].maximum, patches[1].maximum);
        array<int> tangent_axes;
        for (int axis = 0; axis < 3; ++axis)
            if (!close_to(component(input.item.pose.normal, axis), 1) &&
                !close_to(component(input.item.pose.normal, axis), -1))
                tangent_axes.insertLast(axis);

        for (int first_quarter = 0; first_quarter < PHASE_COUNT; ++first_quarter)
            for (int second_quarter = 0; second_quarter < PHASE_COUNT; ++second_quarter) {
                editor::Vector position = minimum;
                set_component(position, tangent_axes[0],
                              component(minimum, tangent_axes[0]) + TILE_SAMPLE_OFFSET +
                                  TILE_QUARTER_SIZE * first_quarter);
                set_component(position, tangent_axes[1],
                              component(minimum, tangent_axes[1]) + TILE_SAMPLE_OFFSET +
                                  TILE_QUARTER_SIZE * second_quarter);
                editor::FinalTileProbe probe;
                probe.position = position;
                probe.normal = input.item.pose.normal;
                result.probes.insertLast(probe);
            }
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {}

    int quarter_index(double offset) {
        for (int index = 0; index < PHASE_COUNT; ++index) {
            double center = (index * 2 - (PHASE_COUNT - 1)) * TILE_HALF_QUARTER;
            if (close_to(offset, center)) return index;
        }
        return -1;
    }

    bool is_four_by_four(const string &in kind) {
        return kind == "white_4x4" || kind == "black_4x4";
    }

    bool is_supported_tile_kind(const string &in kind) {
        return kind == "white" || kind == "white_4x4" || kind == "black" ||
               kind == "black_4x4" || kind == "goo_side_white" ||
               kind == "goo_side_black" || kind == "nodraw" || kind == "void";
    }

    editor::FinalTileEdits finish_tile_queries(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        array<editor::TilePatternPatch> patches;
        result.diagnostic = build_tile_patches(input.origin, input.item.pose, patches);
        if (result.diagnostic != "") return result;
        if (patches.length() == 0) {
            if (input.tiles.length() != 0)
                result.diagnostic = "Wall Marker received unexpected final source tile samples.";
            return result;
        }
        if (patches.length() != 2) {
            result.diagnostic = "Wall Marker requires two aligned tile strips.";
            return result;
        }
        if (input.tiles.length() != PHASE_COUNT * PHASE_COUNT) {
            result.diagnostic = "Wall Marker requires sixteen final source tile samples.";
            return result;
        }

        const editor::Vector forward = input.item.pose.forward;
        const editor::Vector lateral = input.item.pose.normal.cross(forward);
        editor::Vector center;
        for (uint index = 0; index < input.tiles.length(); ++index) {
            const editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved || !tile.has_source_tile_entry ||
                !is_supported_tile_kind(tile.kind)) {
                result.diagnostic = "Wall Marker requires resolved source tile-pattern grouping.";
                return result;
            }
            if (tile.normal != input.item.pose.normal) {
                result.diagnostic = "Wall Marker final tile samples have an unsupported normal.";
                return result;
            }
            center = center + tile.position;
        }
        center = center * (1.0 / input.tiles.length());

        array<string> strip_kinds;
        array<bool> has_strip_kinds;
        strip_kinds.resize(2);
        has_strip_kinds.resize(2);
        for (uint index = 0; index < input.tiles.length(); ++index) {
            const editor::FinalTileFact tile = input.tiles[index];
            const editor::Vector offset = tile.position - center;
            const int forward_index = quarter_index(offset.dot(forward));
            const int lateral_index = quarter_index(offset.dot(lateral));
            if (forward_index < 0 || lateral_index < 0) {
                result.diagnostic = "Wall Marker requires a complete 4x4 source tile group.";
                return result;
            }
            for (uint previous = 0; previous < index; ++previous) {
                const editor::Vector previous_offset = input.tiles[previous].position - center;
                if (close_to(offset.dot(forward), previous_offset.dot(forward)) &&
                    close_to(offset.dot(lateral), previous_offset.dot(lateral))) {
                    result.diagnostic = "Wall Marker final tile samples contain a duplicate quarter.";
                    return result;
                }
            }

            const int strip = lateral_index == 0 ? 0 : lateral_index == PHASE_COUNT - 1 ? 1 : -1;
            if (strip < 0) {
                if (is_four_by_four(tile.kind)) {
                    result.diagnostic = "Wall Marker requires source tile-pattern grouping.";
                    return result;
                }
                continue;
            }
            if (!is_four_by_four(tile.kind)) {
                result.diagnostic = "Wall Marker requires two complete tile strips.";
                return result;
            }
            if (has_strip_kinds[strip] && strip_kinds[strip] != tile.kind) {
                result.diagnostic = "Wall Marker requires uniform tile strips.";
                return result;
            }
            strip_kinds[strip] = tile.kind;
            has_strip_kinds[strip] = true;
        }
        if (!has_strip_kinds[0] || !has_strip_kinds[1])
            result.diagnostic = "Wall Marker requires two complete tile strips.";
        return result;
    }
}
