namespace observation {
    editor::TerrainCellQueries export_terrain_queries(const editor::ExportInput &in input) {
        return terrain_queries(input.item);
    }

    editor::Vector section_midpoint(const editor::ExportInput &in input, int first, int sections) {
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        return input.origin - input.item.pose.normal * 64 +
               side * (first * 64 + sections * 32);
    }

    void append_region_point(editor::Region &inout result, const editor::Vector &in point) {
        if (point.x < result.minimum.x) result.minimum.x = point.x;
        if (point.y < result.minimum.y) result.minimum.y = point.y;
        if (point.z < result.minimum.z) result.minimum.z = point.z;
        if (point.x > result.maximum.x) result.maximum.x = point.x;
        if (point.y > result.maximum.y) result.maximum.y = point.y;
        if (point.z > result.maximum.z) result.maximum.z = point.z;
    }

    editor::Region opening_region(const editor::ExportInput &in input, const Span &in span) {
        editor::Region result;
        result.minimum = editor::Vector(1000000000, 1000000000, 1000000000);
        result.maximum = editor::Vector(-1000000000, -1000000000, -1000000000);
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector plane = input.origin - normal * 64;
        double left = span.first * 64, right = span.last * 64;
        for (int corner = 0; corner < 8; ++corner) {
            editor::Vector point = plane + side * ((corner & 1) != 0 ? right : left) +
                                   editor::Vector(0, 0, (corner & 2) != 0 ? 64 : -64) -
                                   normal * ((corner & 4) != 0 ? 128 : 0);
            append_region_point(result, point);
        }
        return result;
    }

    void append_slab(editor::ExportPlan &inout result, const editor::Vector &in center,
                     const editor::Vector &in forward, const editor::Vector &in normal,
                     double half_width, double half_height, double depth, const string &in material,
                     const editor::Vector &in texture_origin, const editor::Vector &in texture_u,
                     const editor::Vector &in texture_v, double u_offset, double v_offset) {
        editor::SurfaceSlab slab;
        slab.center = center;
        slab.forward = forward;
        slab.normal = normal;
        slab.half_width = half_width;
        slab.half_height = half_height;
        slab.depth = depth;
        slab.material = resource::material_name(material);
        // Hidden end faces can otherwise form degenerate VBSP polygons that block VRAD light traces.
        slab.other_faces_material = resource::material_name("observation:nodraw");
        slab.has_texture_projection = true;
        slab.texture_origin = texture_origin;
        slab.texture_u = texture_u;
        slab.texture_v = texture_v;
        slab.texture_u_offset = u_offset;
        slab.texture_v_offset = v_offset;
        result.slabs.insertLast(slab);
    }

    void append_room_shell(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                           const Span &in span) {
        editor::Vector normal = input.item.pose.normal;
        editor::Vector up(0, 0, 1);
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector center = section_midpoint(input, span.first, span.last - span.first);
        // The stock frame covers the last unit; stop the lining behind the chamber wall
        // so its end faces cannot replace the wall's independently mapped tile faces.
        editor::Vector middle = center - normal * 64.5;
        double half_width = (span.last - span.first) * 32;
        // Keep lining faces inside the recess so VBSP cannot choose coincident terrain faces.
        double inset = 0.25;
        // Authored axes and offsets come from observation_room_256_horiz.vmf.
        append_slab(result, middle - up * (64 - inset), normal, up, half_width, 63.5, 8 + inset, "observation:room_floor",
                    center, normal, side * -1, -256, 256);
        append_slab(result, middle + up * (64 - inset), normal, up * -1, half_width, 63.5, 8 + inset, "observation:room_ceiling",
                    center, normal * -1, side, 256, -256);
        append_slab(result, middle - side * (half_width - inset), normal, side, 64, 63.5, 8 + inset, "observation:room_wall",
                    center, normal * -1, up * -1, 52, 256);
        append_slab(result, middle + side * (half_width - inset), normal, side * -1, 64, 63.5, 8 + inset, "observation:room_wall",
                    center, normal, up * -1, 0, 256);
        append_slab(result, center - normal * (128 - inset), up, normal, half_width + 8, 64 + 8, 8 + inset,
                    "observation:room_wall", center, side, up * -1, 36, 256);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        if (input.incoming_channels.length() != 0)
            result.diagnostic = "Observation rooms have no signal ports.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_OBSERVATION_TO_EXTENT")
                result.diagnostic = "Observation rooms have no signal ports.";
        if (input.item.pose.normal.z != 0) {
            result.diagnostic = "Observation rooms require a wall attachment.";
            return result;
        }
        Span span = effective_span(input.item, input.terrain_facts);
        if (!span.supported) {
            result.diagnostic = "Observation room requires a continuous 64u-supported wall span.";
            return result;
        }
        result.cutouts.insertLast(opening_region(input, span));
        append_room_shell(result, input, span);
        editor::CollisionSource source;
        source.origin = section_midpoint(input, span.first, span.last - span.first);
        source.forward = input.item.pose.normal;
        source.normal = editor::Vector(0, 0, 1);
        editor::CollisionShape shape;
        shape.minimum = editor::Vector(-2, -(span.last - span.first) * 32, -64);
        shape.maximum = editor::Vector(2, (span.last - span.first) * 32, 64);
        shape.contents = 1;
        source.shapes.insertLast(shape);
        result.collision_sources.insertLast(source);
        result.known_collision_contents = 1;
        result.known_collision_reservation_contents = 511;
        result.required_resources = {
            resource::engine_path("observation:game_window_128"),
            resource::engine_path("observation:game_window_64"),
            resource::engine_path("observation:glass_128"),
            resource::engine_path("observation:glass_64")
        };
        return result;
    }

    void append_static_model(EntityBuilder@ builder, const editor::ExportInput &in input,
                             const editor::Vector &in position, const string &in resource,
                             bool reverse, bool casts_shadows) {
        EntityDraft@ model = builder.create("prop_static", "", position.x, position.y, position.z);
        editor::Vector facing = input.item.pose.normal * (reverse ? -1 : 1);
        model.orientation(int(facing.x), int(facing.y), int(facing.z), 0, 0, 1);
        model.keyvalue("model", resource);
        model.keyvalue("skin", "0");
        model.keyvalue("solid", "6");
        model.keyvalue("disableshadows", casts_shadows ? "0" : "1");
        model.keyvalue("disableselfshadowing", "0");
        model.keyvalue("drawinfastreflection", "1");
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        Span span = effective_span(input.item, input.terrain_facts);
        if (!span.supported) {
            builder.reject_export("Observation room export requires supported terrain.");
            return;
        }
        editor::Vector normal = input.item.pose.normal;
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector center = section_midpoint(input, span.first, span.last - span.first);
        editor::Region barrier;
        barrier.minimum = editor::Vector(1000000000, 1000000000, 1000000000);
        barrier.maximum = editor::Vector(-1000000000, -1000000000, -1000000000);
        double half_width = (span.last - span.first) * 32;
        for (int corner = 0; corner < 8; ++corner)
            append_region_point(barrier, center + side * ((corner & 1) != 0 ? half_width : -half_width) +
                                editor::Vector(0, 0, (corner & 2) != 0 ? 64 : -64) +
                                normal * ((corner & 4) != 0 ? 2 : -2));
        EntityDraft@ collision = builder.create("func_detail", "", 0, 0, 0);
        collision.box(PlacementFrame(), barrier.minimum.x, barrier.minimum.y, barrier.minimum.z,
                      barrier.maximum.x, barrier.maximum.y, barrier.maximum.z,
                      resource::material_name("observation:invisible"));
        int first = span.first;
        while (first < span.last) {
            int sections = span.last - first < 2 ? span.last - first : 2;
            bool full = sections == 2;
            editor::Vector position = section_midpoint(input, first, sections);
            editor::Vector frame = position - normal * 8 + editor::Vector(0, 0, -64);
            append_static_model(builder, input, frame,
                                resource::engine_path(full ? "observation:game_window_128" :
                                                            "observation:game_window_64"), true, true);
            // observation_room_256_horiz.vmf disables glass shadows so the room lights reach the chamber.
            append_static_model(builder, input, position - normal * 3,
                                resource::engine_path(full ? "observation:glass_128" :
                                                            "observation:glass_64"), false, false);
            first += sections;
        }
        // observation_room_256_horiz.vmf: the entrance triggers every global relay,
        // while each room's relay controls only its own lights and sound.
        string light_target = input.target + "-observation-light";
        string projector_target = input.target + "-observation-projector";
        string sound_target = input.target + "-observation-sound";
        editor::Vector light_position = center - normal * 72 + editor::Vector(0, 0, 16);
        for (int first_light = span.first; first_light < span.last; first_light += 2) {
            int sections = span.last - first_light < 2 ? 1 : 2;
            editor::Vector position = section_midpoint(input, first_light, sections) - normal * 72 +
                                      editor::Vector(0, 0, 16);
            for (int ambient = 0; ambient < 2; ++ambient) {
                EntityDraft@ light = builder.create("light", ambient == 0 ? light_target : "",
                                                   position.x, position.y, position.z);
                light.keyvalue("_light", ambient == 0 ? "183 204 218 250" : "183 204 218 15");
                light.keyvalue("_lightHDR", ambient == 0 ? "183 204 218 250" : "183 204 218 15");
                light.keyvalue("_constant_attn", "200000");
                light.keyvalue("_quadratic_attn", "1");
                light.keyvalue("spawnflags", "1");
            }
        }
        EntityDraft@ projector = builder.create("env_projectedtexture", projector_target,
                                                 light_position.x, light_position.y, light_position.z);
        double yaw = normal.x > 0 ? 0 : normal.y > 0 ? 90 : normal.x < 0 ? 180 : 270;
        projector.angles(8, yaw, -180);
        projector.keyvalue("pitch", "8");
        projector.keyvalue("style", "10");
        projector.keyvalue("spawnflags", "0");
        projector.keyvalue("lightcolor", "123 156 181 100");
        projector.keyvalue("brightnessscale", "2");
        projector.keyvalue("lightfov", "90");
        projector.keyvalue("nearz", "20");
        projector.keyvalue("farz", "1024");
        projector.keyvalue("enableshadows", "1");
        projector.keyvalue("texturename", "effects/flashlight002");
        EntityDraft@ sound = builder.create("ambient_generic", sound_target,
                                            light_position.x, light_position.y, light_position.z);
        sound.keyvalue("message", "World.LightPowerOnMd");
        sound.keyvalue("health", "10");
        sound.keyvalue("radius", "1250");
        sound.keyvalue("spawnflags", "48");
        EntityDraft@ relay = builder.create("logic_relay", "@relay_lights_on",
                                            light_position.x, light_position.y, light_position.z);
        relay.output("OnTrigger", sound_target, "PlaySound", "", 0, -1);
        relay.output("OnTrigger", projector_target, "TurnOn", "", 0, -1);
        relay.output("OnTrigger", light_target, "TurnOn", "", 0, -1);
        relay.output("OnUser4", projector_target, "Kill", "", 0, -1);
    }
}
