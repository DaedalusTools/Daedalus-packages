namespace light_tile {
    string random_placement_evidence() {
        return "Light tile random placement has not been resolved against final tile surfaces.";
    }

    array<int> position_offsets() {
        return {-48, -16, 16, 48};
    }

    string overlay_resource(uint subtype) {
        return "light_tile.light_tile:" + resource_color(subtype);
    }

    int selected_subtype(const editor::Item &in item) {
        const string color = item.property("LightColor", "neutral");
        const array<string> colors = color_names();
        for (uint index = 0; index < colors.length(); ++index)
            if (color == colors[index] && (item.subtype == -1 || item.subtype == int(index)))
                return int(index);
        return -1;
    }

    int selected_position(const editor::Item &in item) {
        const string position = item.property("LightPosition", "random");
        if (position == "random") return -1;
        const array<int> offsets = position_offsets();
        for (uint index = 0; index < offsets.length(); ++index)
            if (position == "" + offsets[index]) return offsets[index];
        return -2;
    }

    editor::Vector across(const editor::Item &in item) {
        return item.pose.normal.cross(item.pose.forward);
    }

    editor::SurfacePatch backing_patch(const editor::Vector &in center,
                                       const editor::Vector &in forward,
                                       const editor::Vector &in normal) {
        editor::Vector lateral = normal.cross(forward);
        editor::Vector extent(
            16 * (abs(forward.x) + abs(lateral.x)),
            16 * (abs(forward.y) + abs(lateral.y)),
            16 * (abs(forward.z) + abs(lateral.z)));
        editor::SurfacePatch patch;
        patch.minimum = center - extent;
        patch.maximum = center + extent;
        patch.normal = normal;
        return patch;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = 511;

        const int subtype = selected_subtype(input.item);
        if (subtype < 0) {
            result.diagnostic = "Light tile LightColor must match its neutral, warm, or cold subtype.";
            return result;
        }
        const int position = selected_position(input.item);
        if (position == -2) {
            result.diagnostic = "Light tile LightPosition must be random or one of its four declared offsets.";
            return result;
        }
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) {
            result.diagnostic = "Light tile has no signal ports.";
            return result;
        }

        result.overlay_free_sources = {"light_tile.light_tile:common", overlay_resource(uint(subtype))};
        if (position == -1) {
            result.required_evidence.insertLast(random_placement_evidence());
        } else {
            editor::Vector light_position = input.origin + across(input.item) * position;
            editor::Vector backing_center = light_position - input.item.pose.normal * 64;
            result.nodraw_patches.insertLast(
                backing_patch(backing_center, input.item.pose.forward, input.item.pose.normal));
        }
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        int subtype = selected_subtype(input.item);
        int position = selected_position(input.item);
        if (subtype < 0 || position == -2 ||
            input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            return;

        InstanceDraft@ common = builder.instance(
            "light_tile.light_tile:common", input.target, input.origin.x, input.origin.y, input.origin.z);
        orient(common, input);

        editor::Vector light_position = input.origin;
        if (position != -1) light_position = light_position + across(input.item) * position;
        InstanceDraft@ light = builder.instance(
            overlay_resource(uint(subtype)), input.target,
            light_position.x, light_position.y, light_position.z);
        orient(light, input);
    }

    editor::FinalTileQueries export_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        if (selected_position(input.item) != -1) return result;

        const array<int> offsets = position_offsets();
        editor::Vector normal = input.item.pose.normal;
        editor::Vector lateral = across(input.item);
        // resolve_surface_edit() probes each configured offset at local Z=-64.
        for (uint index = 0; index < offsets.length(); ++index) {
            editor::FinalTileProbe probe;
            probe.position = input.origin + lateral * offsets[index] - normal * 64;
            probe.normal = normal;
            result.probes.insertLast(probe);
        }

        // Preserve the random Switch seed from the Clean item configuration.
        editor::InstanceRandomPermutationRequest permutation;
        permutation.purpose = "switch";
        permutation.seed_text = "LightStrip";
        permutation.target_name = input.target;
        permutation.origin = input.origin + editor::Vector(
            input.item.pose.phase_x * 128, input.item.pose.phase_y * 128, input.item.pose.phase_z * 128);
        permutation.count = offsets.length();
        result.random_permutations.insertLast(permutation);
        return result;
    }

    editor::FinalTileEdits finish_tile_queries(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (selected_position(input.item) != -1) return result;

        const array<int> offsets = position_offsets();
        if (input.entity_count != 2 || input.tiles.length() != offsets.length() ||
            input.random_permutations.length() != 1 ||
            input.random_permutations[0].indices.length() != offsets.length()) {
            result.diagnostic = "Light tile random placement requires two instances and four candidate surfaces.";
            return result;
        }
        for (uint index = 0; index < input.tiles.length(); ++index)
            if (!input.tiles[index].presence_is_resolved || input.tiles[index].kind == "unresolved") {
                result.diagnostic = "Light tile candidate surface presence is unresolved.";
                return result;
            }

        const array<uint> order = input.random_permutations[0].indices;
        array<bool> visited;
        for (uint index = 0; index < offsets.length(); ++index) visited.insertLast(false);
        for (uint order_index = 0; order_index < order.length(); ++order_index) {
            uint candidate = order[order_index];
            if (candidate >= offsets.length() || visited[candidate]) {
                result.diagnostic = "Light tile random placement requires a valid candidate permutation.";
                return result;
            }
            visited[candidate] = true;
        }

        for (uint order_index = 0; order_index < order.length(); ++order_index) {
            uint candidate = order[order_index];
            string kind = input.tiles[candidate].kind;
            bool is_tile = kind == "white" || kind == "white_4x4" ||
                           kind == "black" || kind == "black_4x4" ||
                           kind == "goo_side_white" || kind == "goo_side_black" ||
                           kind == "unclassified";
            if (!is_tile) continue;

            editor::FinalTileEntityEdit edit;
            edit.entity_index = 1;
            edit.translation = input.item.pose.normal.cross(input.item.pose.forward) *
                               offsets[candidate];
            // The final surface fact is the same backing center used by add_backing_nodraw().
            result.entity_edits.insertLast(edit);
            result.nodraw_patches.insertLast(
                backing_patch(input.tiles[candidate].position, input.item.pose.forward, input.item.pose.normal));
            result.resolved_evidence.insertLast(random_placement_evidence());
            return result;
        }

        editor::FinalTileEntityEdit remove_light;
        remove_light.entity_index = 1;
        remove_light.remove = true;
        result.entity_edits.insertLast(remove_light);
        result.resolved_evidence.insertLast(random_placement_evidence());
        return result;
    }
}
