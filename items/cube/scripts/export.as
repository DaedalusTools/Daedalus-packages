namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double vector_length(const editor::Vector &in value) from "math";
    import double horizontal_length(const editor::Vector &in value) from "math";
    import double radians_per_degree() from "math";
    import double degrees_per_radian() from "math";
}

namespace cube_package {
    int cube_type_index(const string &in value) {
        const array<string> types = {"weighted", "companion", "reflection", "sphere", "franken"};
        return types.find(value);
    }

    string option(const editor::ExportInput &in input, const string &in name, const string &in fallback = "0") {
        for (uint i = 0; i < input.options.length(); ++i)
            if (input.options[i].name == name) return input.options[i].value;
        return fallback;
    }

    string rejection(const editor::ExportInput &in input) {
        if (cube_type_index(input.item.property("CubeType", "weighted")) == 2) {
            if (option(input, "lasercubehelper") != "0")
                return "Selected reflection cube helper addon is not implemented.";
            if (parseFloat(option(input, "wakelasercubes")) != 0)
                return "Selected reflection cube wake global is not implemented.";
        }
        if (input.item.child == "dropper" && option(input, "blockcubeghostpaircollision") != "0")
            return "Selected cube ghost-pair collision overlay is not implemented.";
        return "";
    }

    bool long_shaft(const editor::ExportInput &in input) {
        for (uint i = 0; i < input.embedded_voxels.length(); ++i)
            if ((input.embedded_voxels[i] - input.item.pose.cell).dot(input.item.pose.normal) <= -2)
                return true;
        return false;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        bool dropper = input.item.child == "dropper";
        if ((input.item.property("DropperEnabled", "1") != "0") != dropper) return result;
        const array<string> names = {"standard", "companion", "reflect", "sphere", "franken"};
        int type = cube_type_index(input.item.property("CubeType", "weighted"));
        if (type < 0 || type >= int(names.length())) return result;
        result.features.insertLast("cube");
        array<string> suffixes = {names[type], type == 3 ? "sphereshaped" : "notsphereshaped"};
        if (type != 1) suffixes.insertLast("notcompanion");
        for (uint i = 0; i < suffixes.length(); ++i) {
            result.features.insertLast("cube" + suffixes[i]);
            result.features.insertLast((dropper ? "cubedropper" : "cubedropperless") + suffixes[i]);
        }
        if (dropper) result.features.insertLast("cubedropper");
        return result;
    }

    void signal_ports(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.item.child != "dropper" || input.item.property("DropperEnabled", "1") == "0") return;
        for (uint i = 0; i < input.incoming_channels.length(); ++i)
            if (input.incoming_channels[i] != "CONNECTION_STANDARD")
                return;
        if (input.incoming_channels.length() <= 1)
            builder.bind_input("CONNECTION_STANDARD", true, input.target, "instance:spawn_man;SetStateATrue");
        else {
            string counter = "@daedalus_cube_dropper_counter_" + input.item.identity;
            builder.bind_input("CONNECTION_STANDARD", true, counter, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter, "Subtract", "1");
        }
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint i = 0; i < input.samples.length(); ++i) {
            if (!input.samples[i].selected) {
                result.diagnostic = "Cube dropper cap selected Normal recipe cannot resolve its source tile or topology.";
                return result;
            }
            result.materials.insertLast(input.samples[i]);
        }
        return result;
    }
}

namespace cube {
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        // valve/test_elements/items/cube/editoritems.txt explicitly declares empty Collisions.
        result.known_collision_reservation_contents = 511;
        if (input.item.property("DropperEnabled", "1") != "0") {
            if (input.partner.identity == 0)
                result.diagnostic = "Enabled cube requires its CONNECTION_BOX_DROPPER partner.";
        } else result.diagnostic = cube_package::rejection(input);
        return result;
    }

}

namespace dropper {
    editor::ResourceRequests template_resources(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources.insertLast("cube:cap");
        return result;
    }

    bool is_surface_marker(const editor::SourceMarker &in marker) {
        return marker.class_name == "bee2_template_tilesetter" || marker.class_name == "bee2_template_colorpicker";
    }

    editor::SurfaceProbes surface_probes(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        if (input.item.property("DropperEnabled", "1") == "0") return result;
        for (uint i = 0; i < input.templates[0].markers.length(); ++i) {
            const editor::SourceMarker marker = input.templates[0].markers[i];
            if (!is_surface_marker(marker)) continue;
            editor::SurfaceProbe probe;
            probe.position = input.origin + math::rotate_local(marker.position, input.item.pose);
            probe.normal = input.item.pose.normal;
            result.probes.insertLast(probe);
        }
        return result;
    }

    array<int> face_ids(const string &in text) {
        array<int> result;
        uint cursor = 0;
        while (cursor < text.length()) {
            if (text[cursor] <= 32) { ++cursor; continue; }
            uint consumed = 0;
            int identity = int(parseInt(text.substr(cursor), 10, consumed));
            if (consumed == 0) break;
            result.insertLast(identity);
            cursor += consumed;
        }
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.known_collision_reservation_contents = 511;
        if (input.item.property("DropperEnabled", "1") == "0") {
            result.embedded = false; return result;
        }
        // valve/test_elements/items/cube/editoritems.txt: dropper Collisions BBox.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape shape;
        shape.minimum = editor::Vector(-60, -60, -96);
        shape.maximum = editor::Vector(60, 60, 46);
        shape.contents = 1;
        reservation.shapes.insertLast(shape);
        result.collision_sources.insertLast(reservation);
        result.diagnostic = cube_package::rejection(input);
        for (uint i = 0; i < input.incoming_channels.length(); ++i)
            if (input.incoming_channels[i] != "CONNECTION_STANDARD")
                result.diagnostic = "Clean cube dropper requires standard input signals.";
        if (input.templates.length() != 1) {
            result.diagnostic = "Cube dropper cap source is missing."; return result;
        }
        editor::SourceTemplate source = input.templates[0];
        bool white = false, black = false, missing = false;
        array<int> fact_index(source.markers.length(), -1);
        uint next = 0;
        for (uint i = 0; i < source.markers.length(); ++i) {
            if (!is_surface_marker(source.markers[i])) continue;
            fact_index[i] = int(next++);
            if (source.markers[i].class_name != "bee2_template_tilesetter") continue;
            editor::SurfaceFact fact = input.surfaces[fact_index[i]];
            if (!fact.exists) missing = true;
            else if (fact.white) white = true;
            else black = true;
        }
        bool single = !missing && (!white || !black);
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        array<int> chosen_faces;
        array<bool> face_colors;
        if (!single) {
            array<uint> pickers;
            for (uint i = 0; i < source.markers.length(); ++i)
                if (source.markers[i].class_name == "bee2_template_colorpicker") {
                    uint at = pickers.length();
                    int priority = int(parseInt(source.markers[i].field("priority", "0")));
                    for (uint j = 0; j < pickers.length(); ++j)
                        if (priority > int(parseInt(source.markers[pickers[j]].field("priority", "0")))) { at = j; break; }
                    pickers.insertAt(at, i);
                }
            for (uint i = 0; i < pickers.length(); ++i) {
                uint marker = pickers[i];
                array<int> faces = face_ids(source.markers[marker].field("faces"));
                bool color = input.surfaces[fact_index[marker]].exists && input.surfaces[fact_index[marker]].white;
                for (uint f = 0; f < faces.length(); ++f)
                    if (chosen_faces.find(faces[f]) < 0) {
                        chosen_faces.insertLast(faces[f]); face_colors.insertLast(color);
                    }
            }
        }
        for (uint s = 0; s < source.solids.length(); ++s) {
            const editor::SourceSolid solid = source.solids[s];
            if (solid.group != (single ? "single" : "multi")) continue;
            brush.solids.insertLast(solid.identity);
            for (uint f = 0; f < solid.faces.length(); ++f) {
                editor::SourceFace face = solid.faces[f];
                int chosen = chosen_faces.find(face.identity);
                if (single ? face.material != "METAL/BLACK_WALL_METAL_002B" : chosen < 0) continue;
                bool color = single ? white : face_colors[chosen];
                editor::Vector inward = math::rotate_local(face.normal, input.item.pose);
                editor::TextureRequest texture;
                texture.face = face.identity;
                texture.position = input.origin + math::rotate_local(face.center, input.item.pose) - inward;
                texture.position = texture.position + editor::Vector(
                    input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
                // precomp/texturing.py apply(): mirror Z after the authored Side.normal().
                texture.normal = editor::Vector(inward.x, inward.y, -inward.z);
                texture.palette = (color ? "white." : "black.") +
                    (texture.normal.z > 0 ? "floor" : texture.normal.z < 0 ? "ceiling" : "wall");
                texture.tile_size = "4x4";
                brush.textures.insertLast(texture);
            }
        }
        if (brush.solids.length() == 0) {
            result.diagnostic = "Cube dropper cap selected group has no solids."; return result;
        }
        result.brushes.insertLast(brush);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector center = input.origin - normal * 64;
        editor::SurfaceClaim claim;
        claim.axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        editor::Vector extent(normal.x == 0 ? 64 : 0, normal.y == 0 ? 64 : 0, normal.z == 0 ? 64 : 0);
        claim.minimum = center - extent; claim.maximum = center + extent;
        result.claims.insertLast(claim);
        editor::BackingFace backing;
        backing.voxel = input.item.pose.cell - normal; backing.normal = normal;
        result.backing_faces.insertLast(backing);
        result.lock_feedback = true;
        result.feedback_target = input.target;
        result.feedback_event = "instance:close_trig;OnEndTouchAll";
        return result;
    }

    // make_cube()/generate_cubes(), third_party\bee2\src\precomp\cubes.py;
    // shaft/respawn/locking semantics are shared with the authored package assets.
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.item.property("DropperEnabled", "1") == "0") return;
        // core/resources/instances/global_pti_ents.vmf, entity 609.
        EntityDraft@ filter = builder.shared("cube_not_fizzling", "filter_activator_class",
                                              "@daedalus_cube_not_fizzling", 0, 0, 0);
        filter.keyvalue("filterclass", "simple_physics_prop");
        filter.keyvalue("Negated", "1");
        filter.output("OnFail", "!caller", "FireUser2", "", 0, -1);
        filter.output("OnPass", "!caller", "FireUser1", "", 0, -1);
        bool long_shaft = cube_package::long_shaft(input);
        editor::Vector origin = input.origin;
        editor::Pose pose = input.item.pose;
        InstanceDraft@ body = builder.instance("cube:dropper", input.target, origin.x, origin.y, origin.z);
        body.orientation(int(pose.forward.x), int(pose.forward.y), int(pose.forward.z),
                         int(pose.normal.x), int(pose.normal.y), int(pose.normal.z));
        body.fixup("$item_fall_straight_down", cube_package::option(input, "cubefallstraightdown",
            input.item.property("ItemFallStraightDown", "1")));
        body.input_port("spawn_man", "SetStateATrue");
        InstanceDraft@ shaft = builder.instance(long_shaft ? "cube:shaft_long" : "cube:shaft_short",
                                                 input.target, origin.x, origin.y, origin.z);
        shaft.orientation(int(pose.forward.x), int(pose.forward.y), int(pose.forward.z),
                          int(pose.normal.x), int(pose.normal.y), int(pose.normal.z));
        shaft.output_port("close_trig", "OnEndTouchAll");
        int type = cube_package::cube_type_index(input.item.property("CubeType", "weighted"));
        if (input.spawn_contribution.present) {
            const array<string> variants = {"weighted", "companion", "reflection", "sphere", "franken"};
            type = variants.find(input.spawn_contribution.variant);
        }
        if (type < 0 || type > 4) { builder.reject_export("Invalid dropper cube type."); return; }
        editor::Vector position = origin + pose.normal * (long_shaft ? -512 : -128) +
            editor::Vector(0, 0, input.spawn_contribution.present ? input.spawn_contribution.floor_offset : 20);
        EntityDraft@ cube = builder.create(type == 4 ? "prop_monster_box" : "prop_weighted_cube",
                                            input.target + "-box", position.x, position.y, position.z);
        if (type == 4) {
            editor::Vector forward = pose.forward * -1, normal = pose.normal * -1;
            double radians = 25.5 * math::radians_per_degree();
            editor::Vector tilted = forward * cos(radians) - normal * sin(radians);
            editor::Vector left = normal.cross(forward);
            double horizontal = math::horizontal_length(tilted);
            double degrees_per_radian_factor = math::degrees_per_radian();
            cube.angles(atan2(-tilted.z, horizontal) * degrees_per_radian_factor,
                (horizontal > 0.001 ? atan2(tilted.y, tilted.x) : atan2(-left.x, left.y)) *
                    degrees_per_radian_factor,
                (horizontal > 0.001 ? atan2(left.z, left.y * tilted.x - left.x * tilted.y) : 0) *
                    degrees_per_radian_factor);
            cube.keyvalue("StartAsBox", "1"); cube.keyvalue("AllowSilentDissolve", "1");
        } else {
            cube.orientation(-int(pose.forward.x), -int(pose.forward.y), -int(pose.forward.z),
                             -int(pose.normal.x), -int(pose.normal.y), -int(pose.normal.z));
            const array<string> models = {resource::engine_path("cube:metal_box"), resource::engine_path("cube:metal_box"),
                resource::engine_path("cube:reflection_cube"), resource::engine_path("cube:sphere")};
            const array<string> skins = {"0 2", "1 4", "0", "0 1"};
            cube.keyvalue("CubeType", "" + type); cube.keyvalue("model", models[type]);
            cube.keyvalue("NewSkins", "1"); cube.keyvalue("SkinType", "0");
            cube.keyvalue("skin", type == 1 ? "1" : "0"); cube.keyvalue("skinset", skins[type]);
            cube.keyvalue("AllowFunnel", "0");
        }
        cube.keyvalue("PaintPower", "4");
        if (input.item.property("AutoRespawn", "0") != "0") {
            cube.output("OnFizzled", input.target + "-spawn_man", "SetStateATrue", "", 0, -1);
            cube.output("OnFizzled", type == 1 ? "@voice_ccube_redrop" : "@voice_cube_redrop", "FireUser1", "", 0, 1);
        }
        if (type == 4) {
            cube.output("OnUser4", "!self", "DisablePortalFunnel", "", 0, 1);
            cube.output("OnPlayerPickup", "@voice_franken_pickup", "FireUser1", "", 0, 1);
        }
        cube.output("OnPlayerPickup", "@voice_anycube_pickup", "FireUser1", "", 0, 1);
        for (uint i = 0; i < input.spawn_contribution.fields.length(); ++i)
            cube.keyvalue(input.spawn_contribution.fields[i].name, input.spawn_contribution.fields[i].value);
        for (uint i = 0; i < input.spawn_contribution.spawned_outputs.length(); ++i) {
            editor::EntityOutput output = input.spawn_contribution.spawned_outputs[i];
            cube.output(output.event, output.target, output.input, output.parameter, output.delay, output.fire_count);
        }
        EntityDraft@ finish = builder.create("comp_kv_setter", "", origin.x, origin.y, origin.z);
        finish.keyvalue("target", input.target + "-close_trig");
        for (uint i = 0; i < input.spawn_contribution.completion_outputs.length(); ++i) {
            editor::EntityOutput output = input.spawn_contribution.completion_outputs[i];
            finish.output(output.event, output.target, output.input, output.parameter, output.delay, output.fire_count);
        }
        finish.output("OnEndTouchAll", "!activator", "EnablePortalFunnel", "", 0, -1);
        if (type == 4) finish.output("OnEndTouchAll", "!activator", "BecomeMonster", "", 0.2, -1);
        if (input.item.property("AutoDrop", "0") != "0") {
            EntityDraft@ entrance = builder.create("logic_relay", "@relay_spawn_on_entrance", origin.x, origin.y, origin.z);
            entrance.output("OnTrigger", input.target + "-spawn_man", "SetStateATrue", "", 0, -1);
        }
        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = builder.create("math_counter", "@daedalus_cube_dropper_counter_" + input.item.identity,
                                                   origin.x, origin.y, origin.z);
            counter.keyvalue("min", "0"); counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0");
            counter.output("OnHitMax", input.target, "instance:spawn_man;SetStateATrue", "", 0, -1);
        }
    }
}
