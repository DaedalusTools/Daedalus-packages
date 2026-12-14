namespace rail {
    class TrackBounds {
        editor::Vector lower, upper, direction;
        int intervals = 0;
        string diagnostic;
    }

    TrackBounds bounds(const editor::Item &in parent, const array<editor::Item> &in related) {
        TrackBounds result; result.lower = result.upper = parent.pose.cell;
        if (related.length() != 4) {
            result.diagnostic = "Rail export requires four authoritative owned extents."; return result;
        }
        array<editor::Item> children;
        editor::Item first = extent(related, 0);
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(related, slot);
            if (child.identity == 0) {
                result.diagnostic = "Rail requires four unique owned extent slots."; return result;
            }
            editor::Vector direction = axis(first.pose, slot), delta = child.pose.cell - parent.pose.cell;
            int distance = int(delta.dot(direction));
            if (child.pose.normal != parent.pose.normal || child.pose.forward != direction || distance < 0 ||
                delta != direction * distance ||
                parseInt(parent.saved("ExtentOffset" + slot, "0")) != distance) {
                result.diagnostic = "Rail saved offsets disagree with its owned extents."; return result;
            }
            children.insertLast(child);
        }
        for (int slot = 0; slot < 4; ++slot) {
            if (children[slot].pose.cell == parent.pose.cell) continue;
            editor::Vector a = children[slot].pose.cell, b = children[(slot + 2) % 4].pose.cell;
            result.lower = editor::Vector(a.x < b.x ? a.x : b.x, a.y < b.y ? a.y : b.y, a.z < b.z ? a.z : b.z);
            result.upper = editor::Vector(a.x > b.x ? a.x : b.x, a.y > b.y ? a.y : b.y, a.z > b.z ? a.z : b.z);
            break;
        }
        editor::Vector delta = result.upper - result.lower;
        result.intervals = int(abs(delta.x) + abs(delta.y) + abs(delta.z));
        if (result.intervals != 0) result.direction = delta * (1.0 / result.intervals);
        for (int slot = 0; slot < 4; ++slot) {
            editor::Vector offset = children[slot].pose.cell - result.lower;
            double distance = offset.dot(result.direction);
            if (result.intervals != 0 && offset != result.direction * distance)
                result.diagnostic = "Rail supports only one straight cardinal track.";
        }
        if (result.intervals != 0 && parent.pose.cell != result.lower && parent.pose.cell != result.upper)
            result.diagnostic = "Rail platform must occupy one of the selected track endpoints.";
        if (result.direction.z != 0 || (parent.pose.normal.z == 0 &&
            (result.intervals == 0 || parent.pose.forward.z != -1)))
            result.diagnostic = "Rail supports horizontal wall travel with an upward platform.";
        return result;
    }

    editor::SpatialQueries spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result; result.item_types = {"rail.platform"}; return result;
    }

    editor::TerrainCellQueries terrain_queries(const editor::ExportInput &in input) {
        editor::TerrainCellQueries result;
        TrackBounds track = bounds(input.item, input.related);
        if (track.diagnostic != "" || track.intervals == 0) return result;
        array<editor::Vector> normals = {editor::Vector(1, 0, 0), editor::Vector(0, 1, 0),
            editor::Vector(0, 0, 1), editor::Vector(-1, 0, 0), editor::Vector(0, -1, 0), editor::Vector(0, 0, -1)};
        for (int end = 0; end < 2; ++end)
            for (uint index = 0; index < normals.length(); ++index) {
                if (normals[index] == input.item.pose.normal * -1) continue;
                editor::TerrainCellQuery query;
                query.cell = (end == 0 ? track.lower : track.upper) + normals[index];
                result.cells.insertLast(query);
            }
        return result;
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {"rail:template_single", "rail:template_bottom", "rail:template_middle", "rail:template_top"};
        return result;
    }

    string speed(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == "trackplatspeed") return input.options[index].value;
        return "100";
    }

    editor::Vector segment_origin(const editor::ExportInput &in input, const editor::Vector &in cell) {
        return input.origin + (cell - input.item.pose.cell) * 128;
    }

    editor::SourceTemplate source(const editor::ExportInput &in input, const string &in resource) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == resource) return input.templates[index];
        return editor::SourceTemplate();
    }

    editor::TemplateBrush segment_brush(const editor::SourceTemplate &in source, const editor::Vector &in origin,
                                        const editor::Vector &in forward, const editor::Vector &in normal) {
        editor::TemplateBrush brush;
        brush.resource = source.resource; brush.origin = origin;
        brush.forward = forward; brush.normal = normal;
        for (uint index = 0; index < source.solids.length(); ++index) {
            editor::SourceSolid solid = source.solids[index];
            if (source.resource == "rail:template_middle" && solid.group != "128") continue;
            brush.solids.insertLast(solid.identity);
            if (normal.z != 0 || forward.z != 0) continue;
            // Only the horizontal wall rim follows the room's upright tile frame.
            for (uint side = 0; side < solid.faces.length(); ++side)
                if (solid.faces[side].material == "METAL/BLACK_WALL_METAL_002B")
                    brush.realign_faces.insertLast(solid.faces[side].identity);
        }
        return brush;
    }

    void add_collision(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::CollisionSource reservation;
        reservation.origin = input.origin; reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape shape;
        shape.minimum = editor::Vector(-64, -64, -64); shape.maximum = editor::Vector(64, 64, -64);
        shape.contents = 128; shape.tag = "rail"; reservation.shapes.insertLast(shape);
        shape.minimum = editor::Vector(-32, -32, -96); shape.maximum = editor::Vector(32, 32, -64);
        shape.contents = 1; reservation.shapes.insertLast(shape);
        shape.minimum = editor::Vector(-64, -64, -64); shape.maximum = editor::Vector(64, 64, 64);
        shape.contents = 64; shape.tag = ""; reservation.shapes.insertLast(shape);
        result.collision_sources.insertLast(reservation);
        result.known_collision_contents = result.known_collision_reservation_contents = 511;
    }

    // Apply the Clean style's track-platform conditions
    // Attach the selected 128-unit template at each track cell.
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        TrackBounds track = bounds(input.item, input.related);
        result.diagnostic = track.diagnostic;
        if (input.spatial_items.length() > 1)
            result.diagnostic = "Rail global track merging with multiple platforms is unsupported.";
        if (input.item.property("SurfaceType") != "glass")
            result.diagnostic = "Rail panel surfaces require final-surface transfer.";
        if (input.item.property("AutoDrop") == "1")
            result.diagnostic = "Rail player-triggered movement requires its selected input overlay.";
        double velocity = parseFloat(speed(input));
        if (!(velocity > 0) || velocity > 1.7976931348623157e308)
            result.diagnostic = "Rail speed must be finite and positive.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Rail accepts only standard input signals.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_BARRIER_ANCHOR_TO_EXTENT")
                result.diagnostic = "Rail has no output signal.";
        if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Rail does not support render-angle overrides.";
        if (result.diagnostic != "") return result;
        add_collision(result, input);
        editor::Vector forward = track.intervals == 0 ? input.item.pose.forward : track.direction;
        for (int index = 0; index <= track.intervals; ++index) {
            string resource = "rail:template_" + (track.intervals == 0 ? "single" :
                              index == 0 ? "bottom" : index == track.intervals ? "top" : "middle");
            editor::SourceTemplate template_source = source(input, resource);
            editor::TemplateBrush brush = segment_brush(template_source,
                segment_origin(input, track.lower + track.direction * index), forward, input.item.pose.normal);
            if (brush.solids.length() == 0) result.diagnostic = "Rail template is missing its authored section.";
            result.brushes.insertLast(brush);
        }
        if (input.incoming_channels.length() == 0 && track.intervals != 0) {
            editor::MapSpawnInput command;
            command.target = input.target + "-platform";
            command.input = input.item.property("Oscillate") == "1" && input.item.property("StartActive") == "1" ?
                            "TurnOn" : "TurnOff";
            result.map_spawn_inputs.insertLast(command);
        }
        return result;
    }

    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        editor::ExportPlan result; result.embedded = false;
        result.known_collision_reservation_contents = 511;
        if (input.related.length() != 1 || input.related[0].type != "rail.platform")
            result.diagnostic = "Rail extent requires exactly one supported owner.";
        else result.diagnostic = bounds(input.related[0], input.partner_related).diagnostic;
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Rail extent cannot have signal connections.";
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::Vector &in forward, const editor::Vector &in normal) {
        instance.orientation(int(forward.x), int(forward.y), int(forward.z),
                             int(normal.x), int(normal.y), int(normal.z));
    }

    InstanceDraft@ instance(EntityBuilder@ builder, const string &in resource, const string &in target,
                            const editor::Vector &in origin, const editor::Vector &in forward,
                            const editor::Vector &in normal) {
        InstanceDraft@ result = builder.instance("rail:" + resource, target, origin.x, origin.y, origin.z);
        orient(result, forward, normal);
        return result;
    }

    bool grate(const editor::ExportInput &in input, int end) {
        if (input.terrain_facts.length() < uint((end + 1) * 5)) return false;
        for (int index = 0; index < 5; ++index)
            if (!input.terrain_facts[end * 5 + index].solid) return false;
        return true;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        TrackBounds track = bounds(input.item, input.related);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector forward = track.intervals == 0 ? input.item.pose.forward : track.direction;
        bool oscillate = input.item.property("Oscillate") == "1";
        for (int index = 0; index <= track.intervals; ++index) {
            editor::Vector cell = track.lower + track.direction * index;
            editor::Vector origin = segment_origin(input, cell);
            bool is_platform = cell == input.item.pose.cell;
            if (track.intervals == 0) {
                instance(builder, "single", "", origin, forward, normal);
            } else {
                bool is_end = index == 0 || index == track.intervals;
                if (is_end && (cell - input.item.pose.cell).dot(input.item.pose.forward) <= 0 &&
                    grate(input, index == 0 ? 0 : 1))
                    instance(builder, "bottom_grate", "", origin, input.item.pose.forward, normal);
                instance(builder, index == 0 ? "bottom" : index == track.intervals ? "top" : "middle",
                         "", origin, forward, normal);
            }
            if (!is_platform) continue;
            string resource = track.intervals == 0 ? "platform_static" : oscillate ? "platform_oscillate" : "platform";
            InstanceDraft@ platform = instance(builder, resource, input.target, origin, input.item.pose.forward, normal);
            platform.fixup("$model", resource::engine_path("rail:platform_runtime_model"));
            platform.fixup("$skin", "0"); platform.fixup("$speed", speed(input));
            platform.fixup("$connectioncount", "" + input.incoming_channels.length());
            platform.fixup("$start_active", oscillate ? input.item.property("StartActive") : "0");
            platform.fixup("$starting_position", input.item.property("StartingPosition"));
            platform.fixup("$travel_distance", input.item.property("TravelDistance"));
            platform.fixup("$travel_direction", input.item.property("TravelDirection"));
            if (track.intervals != 0) {
                platform.input_port("platform", "TurnOn"); platform.input_port("platform", "TurnOff");
            }
            instance(builder, "platform_glass", input.target, origin, input.item.pose.forward, normal);
        }
        if (input.incoming_channels.length() > 1) {
            bool inverted = oscillate && input.item.property("StartActive") == "1";
            EntityDraft@ counter = builder.create("math_counter", input.target + "-counter",
                                                   input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0"); counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0"); counter.keyvalue("StartDisabled", "0");
            counter.output("OnUser2", "!self", "Add", "1", 0, -1);
            counter.output("OnUser1", "!self", "Subtract", "1", 0, -1);
            counter.output("OnHitMax", input.target, inverted ? "instance:platform;TurnOff" :
                           "instance:platform;TurnOn", "", 0, -1);
            counter.output("OnChangedFromMax", input.target, inverted ? "instance:platform;TurnOn" :
                           "instance:platform;TurnOff", "", 0, -1);
        }
    }

    void extent_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {}

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0) return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-counter", "FireUser2");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-counter", "FireUser1");
            return;
        }
        bool inverted = input.item.property("Oscillate") == "1" && input.item.property("StartActive") == "1";
        builder.bind_input("CONNECTION_STANDARD", true, input.target,
                           inverted ? "instance:platform;TurnOff" : "instance:platform;TurnOn");
        builder.bind_input("CONNECTION_STANDARD", false, input.target,
                           inverted ? "instance:platform;TurnOn" : "instance:platform;TurnOff");
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result; result.features = {"trackPlatform", "panel"}; return result;
    }
}
