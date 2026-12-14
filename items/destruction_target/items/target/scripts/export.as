namespace destruction_target {
    enum ExportConstants {
        TILE_SAMPLE_OFFSET = 16,
        CUTOUT_HALF_EXTENT = 32,
        CUTOUT_DEPTH = 4,
        TIMER_REPLACEMENT_SECONDS = 3,
        PERMANENT_TIMER_THRESHOLD = 99999,
        COMPLETE_COLLISION_CONTENTS = 9
    }

    int effective_timer(const editor::Item &in item) {
        int timer = int(parseInt(item.property("TimerDelay", "0")));
        // dest_targ_clean.cfg: replacement takes 2.5 seconds, so 1 and 2 become 3.
        if (timer > 0 && timer < TIMER_REPLACEMENT_SECONDS)
            return TIMER_REPLACEMENT_SECONDS;
        return timer;
    }

    bool is_permanent(int timer) {
        return timer == 0 || timer > PERMANENT_TIMER_THRESHOLD;
    }

    editor::Vector surface_center(const editor::ExportInput &in input) {
        return input.origin - input.item.pose.normal * editor::HALF_CELL;
    }

    int normal_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
    }

    editor::SurfacePatch centered_surface_patch(const editor::Vector &in center,
                                                const editor::Vector &in normal,
                                                const editor::Vector &in forward,
                                                int half_extent) {
        editor::Vector across = normal.cross(forward);
        editor::Vector minimum = center;
        editor::Vector maximum = center;
        for (int component = 0; component < 3; ++component) {
            double direction = component == 0 ? forward.x : component == 1 ? forward.y : forward.z;
            double cross_direction = component == 0 ? across.x : component == 1 ? across.y : across.z;
            if (direction != 0 || cross_direction != 0) {
                if (component == 0) { minimum.x -= half_extent; maximum.x += half_extent; }
                else if (component == 1) { minimum.y -= half_extent; maximum.y += half_extent; }
                else { minimum.z -= half_extent; maximum.z += half_extent; }
            }
        }
        editor::SurfacePatch patch;
        patch.minimum = minimum;
        patch.maximum = maximum;
        patch.normal = normal;
        return patch;
    }

    editor::SurfaceClaim center_claim(const editor::SurfacePatch &in patch,
                                      const editor::Vector &in normal) {
        editor::SurfaceClaim claim;
        claim.axis = normal_axis(normal);
        claim.minimum = patch.minimum;
        claim.maximum = patch.maximum;
        return claim;
    }

    array<editor::Vector> center_tile_positions(const editor::ExportInput &in input) {
        array<editor::Vector> result;
        editor::Vector center = surface_center(input);
        editor::Vector across = input.item.pose.normal.cross(input.item.pose.forward);
        for (int tangent_offset = -TILE_SAMPLE_OFFSET; tangent_offset <= TILE_SAMPLE_OFFSET;
             tangent_offset += 2 * TILE_SAMPLE_OFFSET)
            for (int across_offset = -TILE_SAMPLE_OFFSET; across_offset <= TILE_SAMPLE_OFFSET;
                 across_offset += 2 * TILE_SAMPLE_OFFSET)
                result.insertLast(center + input.item.pose.forward * tangent_offset + across * across_offset);
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = COMPLETE_COLLISION_CONTENTS;
        if (input.incoming_channels.length() != 0) {
            result.diagnostic = "Destruction Target does not accept input connections.";
            return result;
        }
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD") {
                result.diagnostic = "Destruction Target emits only standard output signals.";
                return result;
            }

        // dest_targ_clean.cfg::SetTiles '..' removes the center quarters.
        // precomp/tiling.py::gen_multitile_pattern omits VOID's four-unit skin;
        // NODRAW alone leaves a solid plane that blocks turret sight and bullets.
        editor::Vector center = surface_center(input);
        editor::SurfacePatch cutout = centered_surface_patch(
            center, input.item.pose.normal, input.item.pose.forward, CUTOUT_HALF_EXTENT);
        array<editor::Vector> tiles = center_tile_positions(input);
        for (uint index = 0; index < tiles.length(); ++index)
            result.removal_patches.insertLast(centered_surface_patch(
                tiles[index], input.item.pose.normal, input.item.pose.forward, TILE_SAMPLE_OFFSET));
        editor::Region cavity;
        cavity.minimum = cutout.minimum;
        cavity.maximum = cutout.maximum;
        editor::Vector depth = input.item.pose.normal * CUTOUT_DEPTH;
        if (depth.x > 0) cavity.minimum.x -= depth.x;
        else cavity.maximum.x -= depth.x;
        if (depth.y > 0) cavity.minimum.y -= depth.y;
        else cavity.maximum.y -= depth.y;
        if (depth.z > 0) cavity.minimum.z -= depth.z;
        else cavity.maximum.z -= depth.z;
        result.cutouts.insertLast(cavity);
        result.claims.insertLast(center_claim(cutout, input.item.pose.normal));
        append_case_collision(result, input, is_permanent(effective_timer(input.item)));
        result.overlay_free_sources = {"destruction_target.target:single_case", "destruction_target.target:multi_case"};
        int timer = effective_timer(input.item);
        if (!is_permanent(timer)) {
            result.has_timer_controls = true;
            result.timer_controls.duration_seconds = timer;
            result.timer_controls.has_sound_origin = true;
            result.timer_controls.sound_origin = input.origin - input.item.pose.forward * editor::HALF_CELL;
            result.timer_controls.force_sound = false;

            editor::TimerControlCommand activate_command;
            activate_command.source.emitter = input.target;
            activate_command.source.output = "instance:timer_out;OnTurnedOn";
            activate_command.source.times_to_fire = -1;
            activate_command.mode = editor::TIMER_CONTROL_START;
            result.timer_controls.commands.insertLast(activate_command);

            editor::TimerControlCommand deactivate_command;
            deactivate_command.source.emitter = input.target;
            deactivate_command.source.output = "instance:timer_out;OnTurnedOff";
            deactivate_command.source.times_to_fire = -1;
            deactivate_command.mode = editor::TIMER_CONTROL_STOP;
            result.timer_controls.commands.insertLast(deactivate_command);

            editor::TimerCompletionAction completion;
            completion.target = input.target;
            completion.input = "instance:timer_out;Trigger";
            result.timer_controls.completion_actions.insertLast(completion);
        }
        return result;
    }

    editor::FinalTileQueries export_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        array<editor::Vector> tiles = center_tile_positions(input);
        for (uint index = 0; index < tiles.length(); ++index) {
            editor::FinalTileProbe probe;
            probe.position = tiles[index];
            probe.normal = input.item.pose.normal;
            result.probes.insertLast(probe);
        }
        return result;
    }

    editor::FinalTileEdits finish_tile_queries(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (!input.is_surface_ownership_validated) {
            result.diagnostic = "Destruction Target requires exclusive ownership of its center tile cutout.";
            return result;
        }
        if (input.entity_count != 2 || input.tiles.length() != 4) {
            result.diagnostic = "Destruction Target requires both case instances and four resolved center tiles.";
            return result;
        }
        for (uint index = 0; index < input.tiles.length(); ++index)
            if (!input.tiles[index].presence_is_resolved || input.tiles[index].kind == "unresolved") {
                result.diagnostic = "Destruction Target center tile surface is unresolved.";
                return result;
            }
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        // positioning.py::res_alt_orientation applies the authored -90, 180, 0 rotation.
        instance.orientation(int(input.item.pose.normal.x), int(input.item.pose.normal.y),
                             int(input.item.pose.normal.z), int(input.item.pose.forward.x),
                             int(input.item.pose.forward.y), int(input.item.pose.forward.z));
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() != 0)
            return;
        int timer = effective_timer(input.item);
        bool permanent = is_permanent(timer);
        string primary_resource = permanent ? "singular" : "logic";
        string case_resource = permanent ? "single_case" : "multi_case";
        editor::Vector origin = input.origin;
        InstanceDraft@ primary = builder.instance("destruction_target.target:" + primary_resource, input.target,
                                                  origin.x, origin.y, origin.z);
        orient(primary, input);
        primary.fixup("$timer_delay", "" + timer);
        primary.fixup("$skin", "0");
        InstanceDraft@ target_case = builder.instance("destruction_target.target:" + case_resource, input.target + "_case",
                                                      origin.x, origin.y, origin.z);
        orient(target_case, input);
        target_case.fixup("$skin", "0");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        builder.bind_output("CONNECTION_STANDARD", true, input.target, "instance:output;OnTurnedOn");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "instance:output;OnTurnedOff");
    }
}
