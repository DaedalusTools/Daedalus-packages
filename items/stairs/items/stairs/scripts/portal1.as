namespace stairs {
    enum Portal1Stairs { P1_STEPS = 8, P1_PICKERS = 32 }

    string portal1_evidence() {
        return "Portal 1 stairs require resolved authored floor samples.";
    }

    editor::SourceTemplate portal1_source(const array<editor::SourceTemplate> &in sources, const string &in resource) {
        for (uint index = 0; index < sources.length(); ++index)
            if (sources[index].resource == resource) return sources[index];
        return editor::SourceTemplate();
    }

    void append_portal1_block(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        if (portal1_source(input.templates, "stairs:p1_block").resource == "")
            result.diagnostic = "Portal 1 block stairs require their authored template.";
        else result.required_evidence.insertLast(portal1_evidence());
    }

    void append_portal1_top(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        if (portal1_source(input.templates, "stairs:p1_top").resource == "")
            result.diagnostic = "Portal 1 piston stairs require their authored template.";
        else result.required_evidence.insertLast(portal1_evidence());
    }

    editor::FinalTileQueries portal1_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        if (input.incoming_channels.length() == 0 && input.item.property("StartDeployed", "1") != "1")
            return result;
        bool block = input.incoming_channels.length() == 0 && brush_option(input) == "1";
        result.purpose = block ? "p1_block" :
            input.incoming_channels.length() != 0 ? "p1_top_dynamic" : "p1_top";
        if (block) {
            // p1_style/items/stairs/vbsp_config.cfg and positioning.py::brush_at_loc.
            for (int step = 0; step < P1_STEPS; ++step)
                for (int row = 0; row < QUARTERS; ++row)
                    add_probe(result, input, editor::Vector(-48 + step * QUARTER_SIZE,
                        -48 + row * QUARTER_SIZE, -editor::HALF_CELL), editor::Vector(0, 0, 1));
        } else {
            editor::SourceTemplate source = portal1_source(input.templates, "stairs:p1_top");
            for (uint index = 0; index < source.markers.length(); ++index)
                if (source.markers[index].class_name == "bee2_template_colorpicker")
                    add_probe(result, input, source.markers[index].position, editor::Vector(0, 0, 1));
        }
        return result;
    }

    bool portal1_color(const editor::FinalTileFact &in tile, string &out color) {
        if (!tile.presence_is_resolved || tile.faces.length() > 1 || tile.kind == "unresolved") return false;
        if (!tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw") color = "none";
        else if (top_white(tile.kind)) color = "white";
        else if (top_black(tile.kind)) color = "black";
        else return false;
        return true;
    }

    editor::TemplateBrush portal1_group(const editor::FinalTileInput &in input,
                                        const editor::SourceTemplate &in source,
                                        const array<string> &in groups, const string &in target,
                                        const array<string> &in picker_colors, string &out diagnostic) {
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = target == "";
        brush.entity_target = target;
        array<bool> found(groups.length(), false);
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            int selected = groups.find(marker.group);
            if (marker.class_name != "func_detail" || selected < 0) continue;
            found[selected] = true;
            for (uint solid = 0; solid < marker.solids.length(); ++solid)
                brush.solids.insertLast(marker.solids[solid]);
        }
        for (uint index = 0; index < found.length(); ++index)
            if (!found[index]) diagnostic = "Portal 1 stairs are missing an authored group.";
        if (diagnostic != "") return brush;

        array<int> picked_faces;
        int picker = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            if (picker >= int(picker_colors.length()) || marker.field("angles") != "-90 0 0" ||
                marker.field("use_pattern", "0") != "0" || marker.field("remove_brush", "0") != "0" ||
                marker.field("grid_snap", "0") != "0" || marker.field("priority", "0") != "0" ||
                marker.field("tex_white") != "bee2/p1/concrete_modular_floor001c" ||
                marker.field("tex_black") != "") {
                diagnostic = "Portal 1 stairs contain unsupported colorpicker options.";
                return brush;
            }
            array<int> faces = picker_faces(marker);
            if (faces.length() == 0) {
                diagnostic = "Portal 1 stairs require valid colorpicker faces.";
                return brush;
            }
            if (picker_colors[picker] != "none") {
                for (uint face = 0; face < faces.length(); ++face) {
                    if (picked_faces.find(faces[face]) >= 0) continue;
                    picked_faces.insertLast(faces[face]);
                    if (picker_colors[picker] == "white") {
                        editor::AuthoredFaceMaterial material;
                        material.face = faces[face];
                        material.material = marker.field("tex_white");
                        brush.face_materials.insertLast(material);
                    }
                }
            }
            ++picker;
        }
        if (picker != int(picker_colors.length())) {
            diagnostic = "Portal 1 stairs require all colorpicker samples.";
            return brush;
        }
        for (uint solid = 0; solid < source.solids.length(); ++solid) {
            editor::SourceSolid authored = source.solids[solid];
            if (brush.solids.find(authored.identity) < 0) continue;
            for (uint side = 0; side < authored.faces.length(); ++side) {
                editor::SourceFace face = authored.faces[side];
                if (face.material != "METAL/BLACK_WALL_METAL_002B") continue;
                bool overridden = false;
                for (uint material = 0; material < brush.face_materials.length(); ++material)
                    if (brush.face_materials[material].face == face.identity) overridden = true;
                if (!overridden)
                    add_face_texture(brush, face, input.origin, input.item.pose, "black");
            }
        }
        // A picker can reference one static and one moving face. Only retain selected faces.
        for (int index = int(brush.face_materials.length()) - 1; index >= 0; --index) {
            bool selected = false;
            for (uint solid = 0; solid < source.solids.length(); ++solid) {
                if (brush.solids.find(source.solids[solid].identity) < 0) continue;
                for (uint face = 0; face < source.solids[solid].faces.length(); ++face)
                    if (source.solids[solid].faces[face].identity == brush.face_materials[index].face) selected = true;
            }
            if (!selected) brush.face_materials.removeAt(index);
        }
        return brush;
    }

    void portal1_floor(editor::FinalTileEdits &inout result, const editor::FinalTileInput &in input, bool nodraw) {
        for (int cell = 0; cell < 2; ++cell) {
            editor::Vector center = input.origin + math::rotate_local(
                editor::Vector(cell * editor::CELL_SIZE, 0, -editor::HALF_CELL), input.item.pose);
            editor::SurfacePatch patch;
            patch.minimum = center - editor::Vector(editor::HALF_CELL, editor::HALF_CELL, 0);
            patch.maximum = center + editor::Vector(editor::HALF_CELL, editor::HALF_CELL, 0);
            patch.normal = input.item.pose.normal;
            if (nodraw) result.nodraw_patches.insertLast(patch);
            else result.removal_patches.insertLast(patch);
        }
    }

    editor::FinalTileEdits finish_portal1_block(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.tiles.length() != P1_STEPS * QUARTERS) {
            result.diagnostic = "Portal 1 block stairs require all eight step samples.";
            return result;
        }
        array<string> colors;
        for (int step = 0; step < P1_STEPS; ++step) {
            int white = 0, black = 0;
            for (int row = 0; row < QUARTERS; ++row) {
                string color;
                if (!portal1_color(input.tiles[step * QUARTERS + row], color)) {
                    result.diagnostic = "Portal 1 block stair samples must be resolved and classified.";
                    return result;
                }
                if (color == "white") ++white;
                if (color == "black") ++black;
            }
            colors.insertLast(white + black == 0 ? "none" : white > black ? "white" : "black");
        }
        array<string> groups;
        for (int step = 0; step < P1_STEPS; ++step)
            if (colors[step] != "none") groups.insertLast(colors[step] + "_" + (step + 1));
        for (int first = 4; first < P1_STEPS; first += 2) {
            if (colors[first] == "black" && colors[first + 1] == "black")
                groups.insertLast(first == 4 ? "lrg_black_1" : "lrg_black_2");
            else for (int step = first; step <= first + 1; ++step)
                if (colors[step] != "none") groups.insertLast("sml_" + colors[step] + "_" + (step + 1));
        }
        editor::SourceTemplate source = portal1_source(input.templates, "stairs:p1_block");
        if (source.resource == "") {
            result.diagnostic = "Portal 1 block stairs require their authored template.";
            return result;
        }
        editor::TemplateBrush brush = portal1_group(input, source, groups, "", array<string>(), result.diagnostic);
        if (result.diagnostic != "") return result;
        if (brush.solids.length() != 0) result.authored_brushes.insertLast(brush);
        portal1_floor(result, input, true);
        result.resolved_evidence.insertLast(portal1_evidence());
        return result;
    }

    editor::FinalTileEdits finish_portal1_top(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.tiles.length() != P1_PICKERS) {
            result.diagnostic = "Portal 1 piston stairs require all colorpicker samples.";
            return result;
        }
        array<string> colors;
        for (uint index = 0; index < input.tiles.length(); ++index) {
            string color;
            if (!portal1_color(input.tiles[index], color)) {
                result.diagnostic = "Portal 1 piston stair colorpickers must be resolved and classified.";
                return result;
            }
            colors.insertLast(color);
        }
        editor::SourceTemplate source = portal1_source(input.templates, "stairs:p1_top");
        if (source.resource == "") {
            result.diagnostic = "Portal 1 piston stairs require their authored template.";
            return result;
        }
        // Final tile input preserves the queried purpose, while source instance arrays may be empty.
        bool dynamic = input.purpose == "p1_top_dynamic";
        int count = dynamic ? P1_STEPS : 1;
        for (int step = 1; step <= count; ++step) {
            array<string> groups = {dynamic ? "stair_" + step : "static_ext"};
            editor::TemplateBrush brush = portal1_group(input, source, groups,
                dynamic ? input.target + "-stair_door_" + step : "", colors, result.diagnostic);
            if (result.diagnostic != "") return result;
            result.authored_brushes.insertLast(brush);
        }
        portal1_floor(result, input, false);
        result.resolved_evidence.insertLast(portal1_evidence());
        return result;
    }

    void portal1_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool dynamic = input.incoming_channels.length() != 0;
        if (!dynamic && (input.item.property("StartDeployed", "1") != "1" || brush_option(input) != "0"))
            return;
        InstanceDraft@ instance = builder.instance(dynamic ? "stairs:p1_dynamic" : "stairs:p1_static",
            input.target, input.origin.x, input.origin.y, input.origin.z);
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
            int(input.item.pose.forward.z), int(input.item.pose.normal.x), int(input.item.pose.normal.y),
            int(input.item.pose.normal.z));
        if (!dynamic) return;
        instance.input_port("up_rl", "Trigger");
        instance.input_port("up_rl", "CancelPending");
        instance.input_port("down_rl", "Trigger");
        instance.input_port("down_rl", "CancelPending");
        instance.input_port("snd_stop", "PlaySound");

        array<int> offsets = {-48, -16, 16, 48, 80, 112, 114, 176};
        array<string> positions = {"1", "0.5", "0.5", "0.25", "0.2", "0.25", "0.25", "0.125"};
        for (int step = 1; step <= P1_STEPS; ++step) {
            editor::Vector origin = input.origin + math::rotate_local(
                editor::Vector(offsets[step - 1], 0, -112), input.item.pose);
            EntityDraft@ entity = builder.create("func_movelinear", input.target + "-stair_door_" + step,
                origin.x, origin.y, origin.z);
            entity.keyvalue("spawnflags", "0");
            entity.keyvalue("speed", "100");
            entity.keyvalue("movedir", "-90 0 0");
            entity.keyvalue("movedistance", "" + step * 16);
            entity.keyvalue("startposition", positions[step - 1]);
            if (step == P1_STEPS)
                entity.keyvalue("startsound", resource::sound_name("stairs.stairs:p1_platform_travel"));
            entity.output("OnFullyClosed", input.target, "instance:snd_stop;PlaySound", "", 0, -1);
            entity.output("OnFullyOpen", input.target, "instance:snd_stop;PlaySound", "", 0, -1);
        }

        bool inverted = input.item.property("StartDeployed", "1") == "1";
        string relay_name = input.target + "-stairs_spawn";
        EntityDraft@ relay = builder.create("logic_relay", relay_name, input.origin.x, input.origin.y, input.origin.z);
        relay.keyvalue("spawnflags", "0");
        relay.keyvalue("startdisabled", "0");
        relay.output("OnSpawn", "!self", "Trigger", "", 0.1, -1);
        relay.output("OnTrigger", "!self", inverted ? "FireUser2" : "FireUser1", "", 0, 1);
        relay.output("OnUser2", input.target, "instance:up_rl;Trigger", "", 0, -1);
        relay.output("OnUser2", input.target, "instance:down_rl;CancelPending", "", 0, -1);
        relay.output("OnUser1", input.target, "instance:down_rl;Trigger", "", 0, -1);
        relay.output("OnUser1", input.target, "instance:up_rl;CancelPending", "", 0, -1);
        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = builder.create("math_counter", input.target + "-stairs_counter",
                input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
            counter.output("OnHitMax", relay_name, inverted ? "FireUser1" : "FireUser2", "", 0, -1);
            counter.output("OnHitMax", relay_name, "Disable", "", 0, 1);
            counter.output("OnChangedFromMax", relay_name, inverted ? "FireUser2" : "FireUser1", "", 0, -1);
            counter.output("OnChangedFromMax", relay_name, "Disable", "", 0, 1);
        }
    }

    void portal1_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0) return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-stairs_counter", "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-stairs_counter", "Subtract", "1");
        } else {
            bool inverted = input.item.property("StartDeployed", "1") == "1";
            string relay_name = input.target + "-stairs_spawn";
            builder.bind_input("CONNECTION_STANDARD", true, relay_name, inverted ? "FireUser1" : "FireUser2", "");
            builder.bind_input("CONNECTION_STANDARD", true, relay_name, "Disable", "");
            builder.bind_input("CONNECTION_STANDARD", false, relay_name, inverted ? "FireUser2" : "FireUser1", "");
            builder.bind_input("CONNECTION_STANDARD", false, relay_name, "Disable", "");
        }
    }
}
