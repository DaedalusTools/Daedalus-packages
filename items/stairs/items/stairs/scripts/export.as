namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
}

namespace stairs {
    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        result.keys = {"VALVE_TEST_ELEM:allowbrushstair"};
        return result;
    }

    string brush_option(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == "VALVE_TEST_ELEM:allowbrushstair")
                return input.options[index].value;
        return "";
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        bool is_clean = input.content.style == "BEE2_CLEAN";
        bool is_p1 = input.content.style == "BEE2_PORTAL_1";
        if (!is_clean && !is_p1) {
            result.diagnostic = "Stairs require the selected Clean or Portal 1 style.";
        } else if (input.item.subtype != -1 && input.item.subtype != 0) {
            result.diagnostic = "Stairs have no alternate subtype.";
        } else if (input.item.render_angles != editor::Vector() ||
                   input.item.pose.normal != editor::Vector(0, 0, 1) ||
                   !((abs(input.item.pose.forward.x) == 1 && input.item.pose.forward.y == 0) ||
                     (abs(input.item.pose.forward.y) == 1 && input.item.pose.forward.x == 0)) ||
                   input.item.pose.forward.z != 0) {
            result.diagnostic = "Stairs require a cardinal floor mount without render-angle overrides.";
        } else if (input.outgoing_channels.length() != 0) {
            result.diagnostic = "Stairs have no output signal.";
        } else if (input.item.property("StartDeployed", "1") != "0" &&
                   input.item.property("StartDeployed", "1") != "1") {
            result.diagnostic = "Stairs require a boolean StartDeployed value.";
        } else if (input.incoming_channels.length() != 0) {
            if (is_p1)
                append_portal1_top(result, input);
            else
                append_dynamic_tops(result, input);
            return result;
        } else if (is_p1) {
            if (input.item.property("StartDeployed", "1") == "1")
                if (brush_option(input) == "1") append_portal1_block(result, input);
                else if (brush_option(input) == "0") append_portal1_top(result, input);
                else result.diagnostic = "Stairs require the selected Allow Block Stairs option.";
            // p1_style/items/stairs/vbsp_config.cfg: unconnected, retracted
            // removes the instance without changing the existing surface.
            return result;
        } else {
            editor::Pose pose = input.item.pose;
            if (input.item.property("StartDeployed", "1") == "1" && brush_option(input) == "0") {
                append_static_tops(result, input);
                return result;
            }
            editor::Vector phased = input.origin + editor::Vector(
                pose.phase_x * 32, pose.phase_y * 32, pose.phase_z * 32);
            if (pose.phase_x < 0 || pose.phase_x >= QUARTERS ||
                pose.phase_y < 0 || pose.phase_y >= QUARTERS ||
                pose.phase_z < 0 || pose.phase_z >= QUARTERS ||
                (phased.x - editor::CELL_CENTER) / editor::CELL_SIZE != floor((phased.x - editor::CELL_CENTER) / editor::CELL_SIZE) ||
                (phased.y - editor::CELL_CENTER) / editor::CELL_SIZE != floor((phased.y - editor::CELL_CENTER) / editor::CELL_SIZE)) {
                result.diagnostic = "Stairs require aligned source tile-pattern groups.";
                return result;
            }
            if (input.item.property("StartDeployed", "1") == "1") {
                string option = brush_option(input);
                if (option == "1") append_block(result, input);
                else result.diagnostic = "Stairs require the selected Allow Block Stairs option.";
                return result;
            }
            // Clean stairs/vbsp_config.cfg: unconnected, retracted removes the
            // instance and sets the whole 8x4 footprint to 4x4.
            for (int cell = 0; cell < 2; ++cell) {
                editor::Vector center = input.origin + math::rotate_local(
                    editor::Vector(cell * editor::CELL_SIZE, 0, -editor::HALF_CELL), input.item.pose);
                editor::Vector radius(editor::HALF_CELL, editor::HALF_CELL, 0);
                editor::TilePatternPatch patch;
                patch.minimum = center - radius;
                patch.maximum = center + radius;
                patch.normal = input.item.pose.normal;
                patch.pattern = "4x4";
                result.tile_patches.insertLast(patch);
            }
        }
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.content.style == "BEE2_PORTAL_1") {
            portal1_entities(builder, input);
            return;
        }
        if (input.content.style != "BEE2_CLEAN") return;
        if (input.incoming_channels.length() != 0) {
            InstanceDraft@ dynamic_instance = builder.instance("stairs:dynamic_instance", input.target,
                input.origin.x, input.origin.y, input.origin.z);
            dynamic_instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                int(input.item.pose.forward.z), int(input.item.pose.normal.x), int(input.item.pose.normal.y),
                int(input.item.pose.normal.z));
            dynamic_instance.fixup("$connectioncount", "" + input.incoming_channels.length());
            dynamic_instance.fixup("$start_deployed", input.item.property("StartDeployed", "1"));
            dynamic_instance.input_port("counter", "Add");
            dynamic_instance.input_port("counter", "Subtract");
            for (int step = 1; step <= DYNAMIC_TOPS; ++step) {
                editor::Vector origin = input.origin + math::rotate_local(
                    editor::Vector(-32 + (step - 1) * 64, 0, -65), input.item.pose);
                EntityDraft@ entity = builder.create("func_brush", input.target + "-brush_step_" + step,
                                                     origin.x, origin.y, origin.z);
                entity.keyvalue("spawnflags", "2");
                entity.keyvalue("parentname", input.target + "-model_arms");
                entity.keyvalue("parent_attachment_point", "panel_attach_0" + step);
            }
            return;
        }
        if (input.item.property("StartDeployed", "1") != "1" || brush_option(input) != "0") return;
        InstanceDraft@ instance = builder.instance("stairs:static_instance",
                                                   input.target, input.origin.x, input.origin.y, input.origin.z);
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.content.style == "BEE2_PORTAL_1") {
            portal1_signals(builder, input);
            return;
        }
        if (input.content.style != "BEE2_CLEAN" || input.incoming_channels.length() == 0) return;
        builder.bind_input("CONNECTION_STANDARD", true, input.target, "instance:counter;Add", "1");
        builder.bind_input("CONNECTION_STANDARD", false, input.target, "instance:counter;Subtract", "1");
    }
}
