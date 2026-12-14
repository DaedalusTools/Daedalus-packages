namespace laser_receiver {
    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {"laser:catcher_center", "laser:catcher_offset",
                            "laser:relay_center", "laser:relay_offset",
                            "laser:catcher_light", "laser:catcher_seal"};
        return result;
    }

    editor::SourceTemplate source(const editor::ExportInput &in input, const string &in resource) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == resource)
                return input.templates[index];
        return editor::SourceTemplate();
    }

    string body_resource(const editor::ExportInput &in input) {
        return "laser:" + input.item.child;
    }

    bool entity_solid(const editor::SourceTemplate &in body, int identity) {
        for (uint marker = 0; marker < body.markers.length(); ++marker)
            if (body.markers[marker].solids.find(identity) >= 0)
                return true;
        return false;
    }

    string target(const string &in prefix, const string &in name) {
        return name.length() == 0 || name.substr(0, 1) == "@" || name.substr(0, 1) == "!" ?
               name : prefix + "-" + name;
    }

    int catcher_orientation(const editor::ExportInput &in input) {
        return laser::orientation_index(input.item.property("CatcherOrientation", "default"));
    }

    int yaw(const editor::ExportInput &in input) {
        const array<int> yaws = {270, 180, 90, 0, 270};
        return yaws[catcher_orientation(input)];
    }

    string resolved(const string &in value, int yaw) {
        string result = value;
        int index = result.findFirst("$yaw");
        while (index >= 0) {
            result = result.substr(0, index) + yaw + result.substr(index + 4);
            index = result.findFirst("$yaw");
        }
        return result;
    }

    editor::Vector parse_angles(const string &in value) {
        int first = value.findFirst(" ");
        int second = value.findFirst(" ", first + 1);
        return editor::Vector(parseFloat(value.substr(0, first)),
                              parseFloat(value.substr(first + 1, second - first - 1)),
                              parseFloat(value.substr(second + 1)));
    }

    void orient(EntityDraft@ entity, const editor::Vector &in angles, const editor::Pose &in pose) {
        double radians = math::radians_per_degree();
        double sp = sin(angles.x * radians), cp = cos(angles.x * radians);
        double sy = sin(angles.y * radians), cy = cos(angles.y * radians);
        double sr = sin(angles.z * radians), cr = cos(angles.z * radians);
        editor::Vector forward = math::rotate_local(editor::Vector(cp * cy, cp * sy, -sp), pose);
        editor::Vector normal = math::rotate_local(editor::Vector(cr * sp * cy + sr * sy,
                                                                  cr * sp * sy - sr * cy, cr * cp), pose);
        entity.orientation(int(round(forward.x)), int(round(forward.y)), int(round(forward.z)),
                           int(round(normal.x)), int(round(normal.y)), int(round(normal.z)));
    }

    string marker_target(const editor::SourceMarker &in marker, const string &in prefix) {
        string name = marker.field("targetname");
        if (name.length() == 0 && marker.class_name == "func_noportal_volume")
            name = "noportal";
        return target(prefix, name);
    }

    string counter_target(const editor::ExportInput &in input) {
        return "@daedalus_receiver_and_" + input.item.identity;
    }

    string physical_target(const editor::ExportInput &in input) {
        editor::SourceTemplate body = source(input, body_resource(input));
        string class_name = is_catcher(input.item.child) ? "prop_laser_catcher" : "prop_laser_relay";
        for (uint index = 0; index < body.markers.length(); ++index)
            if (body.markers[index].class_name == class_name)
                return marker_target(body.markers[index], input.target);
        return "";
    }

    EntityDraft@ emit_marker(EntityBuilder@ builder, const editor::SourceMarker &in marker,
                             const editor::ExportInput &in input, const editor::Vector &in origin) {
        editor::Vector position = origin + math::rotate_local(marker.position, input.item.pose);
        EntityDraft@ entity = builder.create(marker.class_name, marker_target(marker, input.target),
                                              position.x, position.y, position.z);
        for (uint index = 0; index < marker.fields.length(); ++index) {
            string key = marker.fields[index].name;
            string value = resolved(marker.fields[index].value, yaw(input));
            if (value.findFirst("$") >= 0)
                builder.reject_export("Laser receiver has an unresolved authored field: " + key);
            if (key == "angles")
                orient(entity, parse_angles(value), input.item.pose);
            else if (key != "id" && key != "classname" && key != "origin" && key != "targetname" && key != "src_fix_skins")
                entity.keyvalue(key, value);
        }
        for (uint index = 0; index < marker.outputs.length(); ++index) {
            editor::EntityOutput output = marker.outputs[index];
            entity.output(output.event, target(input.target, output.target), output.input,
                          resolved(output.parameter, yaw(input)), output.delay, output.fire_count);
        }
        return entity;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool catcher = is_catcher(input.item.child), offset = is_offset(input.item.child);
        bool offset_model = catcher && offset && catcher_orientation(input) != 0;
        editor::SourceTemplate body = source(input, body_resource(input));
        for (uint index = 0; index < body.markers.length(); ++index) {
            editor::SourceMarker marker = body.markers[index];
            string class_name = marker.class_name;
            if (class_name == "func_instance_parms" || class_name == "comp_kv_setter")
                continue;
            if (class_name != "func_noportal_volume" && class_name != "light" &&
                class_name != (catcher ? "prop_laser_catcher" : "prop_laser_relay"))
                builder.reject_export("Unsupported authored laser receiver entity: " + class_name);
            EntityDraft@ entity = emit_marker(builder, marker, input, input.origin);
            if (class_name == "prop_laser_catcher" || class_name == "prop_laser_relay") {
                if (offset_model)
                    for (uint setter = 0; setter < body.markers.length(); ++setter)
                        if (body.markers[setter].class_name == "comp_kv_setter")
                            entity.keyvalue("model", body.markers[setter].field("kv_value_global"));
                if (input.incoming_channels.length() != 0) {
                    entity.output("OnPowered", counter_target(input), "Add", "1", 0, -1);
                    entity.output("OnUnpowered", counter_target(input), "Subtract", "1", 0, -1);
                }
                if (class_name == "prop_laser_catcher" && marker.field("src_fix_skins", "1") != "0") {
                    bool alternate = marker.field("SkinType", "0") == "1";
                    entity.output("OnPowered", "!self", "Skin", alternate ? "3" : "1", 0, -1);
                    entity.output("OnUnpowered", "!self", "Skin", alternate ? "2" : "0", 0, -1);
                }
            }
        }
        if (catcher && offset) {
            editor::Vector origin = input.origin + input.item.pose.forward * -32;
            if (offset_model)
                origin = origin + laser::rotated_forward(input.item.pose, yaw(input)) * 14;
            editor::SourceTemplate light = source(input, "laser:catcher_light");
            for (uint index = 0; index < light.markers.length(); ++index)
                if (light.markers[index].class_name == "light")
                    emit_marker(builder, light.markers[index], input, origin);
        }
        if (input.incoming_channels.length() != 0) {
            EntityDraft@ counter = builder.create("math_counter", counter_target(input),
                                                   input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + (input.incoming_channels.length() + 1));
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
        }
    }

    editor::TemplateBrush brush(const editor::SourceTemplate &in body, const editor::ExportInput &in input) {
        editor::TemplateBrush result;
        result.resource = body.resource;
        result.origin = input.origin;
        result.forward = input.item.pose.forward;
        result.normal = input.item.pose.normal;
        for (uint index = 0; index < body.solids.length(); ++index)
            if (!entity_solid(body, body.solids[index].identity))
                result.solids.insertLast(body.solids[index].identity);
        return result;
    }

    void add_reservations(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                          bool catcher, bool offset) {
        const uint solid = 1, antlines = 128;
        editor::CollisionSource source;
        source.origin = input.origin;
        source.forward = input.item.pose.forward;
        source.normal = input.item.pose.normal;
        // dis_beams/items/{catcher,relay}/editoritems.txt: complete Collisions reservations, not runtime model hulls.
        editor::CollisionShape base;
        base.minimum = editor::Vector(offset ? -63 : -32, -32, -96);
        base.maximum = editor::Vector(offset ? 0 : 32, 32, catcher ? -56 : -54);
        base.contents = solid | antlines;
        base.tag = catcher ? "" : "base";
        source.shapes.insertLast(base);
        if (!catcher) {
            editor::CollisionShape pillar;
            pillar.minimum = editor::Vector(offset ? -46 : -14, -14, -54);
            pillar.maximum = editor::Vector(offset ? -18 : 14, 14, -28);
            pillar.contents = solid;
            pillar.tag = "pillar";
            source.shapes.insertLast(pillar);
        }
        result.collision_sources.insertLast(source);
        result.known_collision_reservation_contents = 511;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = true;
        bool catcher = is_catcher(input.item.child), offset = is_offset(input.item.child);
        string subtype = input.item.property("CatcherOrientation", "default");
        if (catcher && laser::orientation_index(subtype) < 0)
            result.diagnostic = "Laser catcher requires a valid orientation.";
        else if (catcher && offset && input.item.subtype != catcher_orientation(input))
            result.diagnostic = "Laser catcher orientation disagrees with its selected subtype.";
        else if (!laser::is_axis(input.item.pose.forward) || !laser::is_axis(input.item.pose.normal) ||
                 input.item.pose.forward.dot(input.item.pose.normal) != 0 ||
                 input.item.render_angles != editor::Vector())
            result.diagnostic = "Laser receiver export requires a cardinal mounted orientation.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Laser receiver supports only standard signal connections.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Laser receiver supports only standard signal connections.";
        if (result.diagnostic.length() != 0)
            return result;
        if (catcher) {
            // Preserve authored catcher seals while keeping adjacent terrain subdivisions exposed.
            result.embedded = false;
            result.cutouts.insertLast(laser::recess_cavity(input, offset, 32));
            laser::add_recess_lining(result, laser::body_origin(input, offset) - input.item.pose.normal * 64,
                                     input.item.pose.forward, input.item.pose.normal, 32, offset ? 26 : 31);
        }
        add_reservations(result, input, catcher, offset);
        editor::SourceTemplate body = source(input, body_resource(input));
        if (body.solids.length() == 0 || physical_target(input).length() == 0) {
            result.diagnostic = "Laser receiver requires its captured authored body and detector.";
            return result;
        }
        editor::TemplateBrush world = brush(body, input);
        add_body_textures(world, body, input);
        result.brushes.insertLast(world);
        for (uint index = 0; index < body.markers.length(); ++index)
            if (body.markers[index].solids.length() != 0) {
                editor::TemplateBrush volume = world;
                volume.solids = body.markers[index].solids;
                volume.textures.resize(0);
                volume.entity_target = marker_target(body.markers[index], input.target);
                result.brushes.insertLast(volume);
            }
        if (catcher && offset && catcher_orientation(input) != 1)
            result.brushes.insertLast(brush(source(input, "laser:catcher_seal"), input));
        if (!catcher) {
            editor::BackingFace backing;
            backing.voxel = input.item.pose.cell - input.item.pose.normal;
            backing.normal = input.item.pose.normal;
            result.backing_faces.insertLast(backing);
        }
        result.required_evidence.insertLast(surface_evidence());
        if ((input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) &&
            !input.has_routed_endpoints)
            result.required_evidence.insertLast("Laser receiver requires shared antline/indicator routing and placement.");
        return result;
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        bool inputs = input.incoming_channels.length() != 0;
        string output = inputs ? counter_target(input) : physical_target(input);
        builder.bind_output("CONNECTION_STANDARD", true, output, inputs ? "OnHitMax" : "OnPowered");
        builder.bind_output("CONNECTION_STANDARD", false, output, inputs ? "OnChangedFromMax" : "OnUnpowered");
        if (inputs) {
            builder.bind_input("CONNECTION_STANDARD", true, output, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, output, "Subtract", "1");
        }
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features.insertLast("LaserCatcher");
        if (!is_catcher(input.item.child))
            result.features.insertLast("LaserRelay");
        return result;
    }
}
