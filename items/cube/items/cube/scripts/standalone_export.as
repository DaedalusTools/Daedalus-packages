namespace cube {
    editor::PointEntities standalone_plan(const editor::ExportInput &in input) {
        editor::PointEntities result;
        if (input.item.property("DropperEnabled", "1") != "0")
            return result;
        int type = cube_package::cube_type_index(input.item.property("CubeType", "weighted"));
        if (type < 0 || type > 4) {
            result.diagnostic = "Invalid cube type.";
            return result;
        }
        editor::Vector floor = input.origin - input.item.pose.normal * 42;
        editor::PointEntity entity;
        entity.class_name = type == 4 ? "prop_monster_box" : "prop_weighted_cube";
        entity.target = input.target + "-box";
        double offset = input.spawn_contribution.present ? input.spawn_contribution.floor_offset : (type == 4 ? 24 : 20);
        entity.origin = floor + editor::Vector(0, 0, offset);
        entity.forward = input.item.pose.forward * -1;
        entity.normal = input.item.pose.normal;
        entity.fields.insertLast(editor::Field("PaintPower", "4"));
        if (type == 4) {
            entity.fields.insertLast(editor::Field("StartAsBox", "0"));
            entity.fields.insertLast(editor::Field("AllowSilentDissolve", "1"));
        } else {
            const array<string> models = {
                resource::engine_path("cube:metal_box"), resource::engine_path("cube:metal_box"),
                resource::engine_path("cube:reflection_cube"), resource::engine_path("cube:sphere")};
            const array<string> skins = {"0 2", "1 4", "0", "0 1"};
            entity.fields.insertLast(editor::Field("CubeType", "" + type));
            entity.fields.insertLast(editor::Field("model", models[type]));
            entity.fields.insertLast(editor::Field("NewSkins", "1"));
            entity.fields.insertLast(editor::Field("SkinType", "0"));
            entity.fields.insertLast(editor::Field("skin", type == 1 ? "1" : "0"));
            entity.fields.insertLast(editor::Field("skinset", skins[type]));
            entity.fields.insertLast(editor::Field("AllowFunnel", "1"));
        }
        for (uint index = 0; index < input.spawn_contribution.fields.length(); ++index) {
            editor::Field field = input.spawn_contribution.fields[index];
            bool replaced = false;
            for (uint existing = 0; existing < entity.fields.length(); ++existing)
                if (entity.fields[existing].name == field.name) {
                    entity.fields[existing] = field; replaced = true; break;
                }
            if (!replaced) entity.fields.insertLast(field);
        }
        entity.outputs.insertLast(output("OnUser1", "!self", "Dissolve", "", 0, -1));
        entity.outputs.insertLast(output("OnFizzled", type == 1 ? "@voice_ccube_dest" : "@voice_cube_dest",
                                         "FireUser1", "", 0, 1));
        if (type == 4)
            entity.outputs.insertLast(output("OnPlayerPickup", "@voice_franken_pickup", "FireUser1", "", 0, 1));
        entity.outputs.insertLast(output("OnPlayerPickup", "@voice_anycube_pickup", "FireUser1", "", 0, 1));
        for (uint index = 0; index < input.spawn_contribution.standalone_outputs.length(); ++index)
            entity.outputs.insertLast(input.spawn_contribution.standalone_outputs[index]);
        result.entities.insertLast(entity);
        editor::PointEntity spawn_template;
        spawn_template.class_name = "point_template";
        spawn_template.target = "@template_spawn_3";
        spawn_template.origin = floor + editor::Vector(0, 0, 48);
        spawn_template.fields.insertLast(editor::Field("spawnflags", "2"));
        spawn_template.fields.insertLast(editor::Field("Template01", entity.target));
        for (uint index = 0; index < input.spawn_contribution.template_fields.length(); ++index)
            spawn_template.fields.insertLast(input.spawn_contribution.template_fields[index]);
        spawn_template.outputs = input.spawn_contribution.template_outputs;
        result.entities.insertLast(spawn_template);
        editor::PointEntity initializer;
        initializer.class_name = "logic_auto";
        initializer.shared_key = "cube:map_start_templates";
        initializer.origin = editor::Vector(16, 16, 16);
        initializer.fields.insertLast(editor::Field("spawnflags", "0"));
        initializer.outputs.insertLast(output("OnMapSpawn", "@template_spawn_3", "ForceSpawn", "", 1.5, 1));
        result.entities.insertLast(initializer);
        return result;
    }

    editor::EntityOutput output(const string &in event, const string &in target, const string &in input,
                                const string &in parameter, double delay, int fire_count) {
        editor::EntityOutput result;
        result.event = event; result.target = target; result.input = input;
        result.parameter = parameter; result.delay = delay; result.fire_count = fire_count;
        return result;
    }

    // Clean make_cube()/generate_cubes(), third_party\bee2\src\precomp\cubes.py.
    void build_standalone(EntityBuilder@ builder, const string &in cube_type, const string &in target,
                          const PlacementFrame &in placement) {
        const array<string> types = {"weighted", "companion", "reflection", "sphere", "franken"};
        const int type = types.find(cube_type);
        if (type < 0) {
            builder.reject_export("Unknown standalone cube type: " + cube_type);
            return;
        }

        editor::ExportInput request;
        request.item.properties = {editor::Field("CubeType", cube_type), editor::Field("DropperEnabled", "0")};
        request.item.pose.forward = editor::Vector(placement.forward_x, placement.forward_y, placement.forward_z);
        request.item.pose.normal = editor::Vector(placement.up_x, placement.up_y, placement.up_z);
        request.origin = editor::Vector(placement.world_x, placement.world_y, placement.world_z);
        request.target = target;
        editor::PointEntities plan = standalone_plan(request);
        for (uint index = 0; index < plan.entities.length(); ++index) {
            editor::PointEntity source = plan.entities[index];
            EntityDraft@ entity;
            if (source.shared_key == "")
                @entity = builder.create(source.class_name, source.target, source.origin.x, source.origin.y, source.origin.z);
            else
                @entity = builder.shared(source.shared_key.substr(source.shared_key.findFirst(":") + 1),
                                          source.class_name, source.target,
                                          source.origin.x, source.origin.y, source.origin.z);
            entity.orientation(int(source.forward.x), int(source.forward.y), int(source.forward.z),
                               int(source.normal.x), int(source.normal.y), int(source.normal.z));
            for (uint field = 0; field < source.fields.length(); ++field)
                entity.keyvalue(source.fields[field].name, source.fields[field].value);
            for (uint output_index = 0; output_index < source.outputs.length(); ++output_index) {
                editor::EntityOutput command = source.outputs[output_index];
                entity.output(command.event, command.target, command.input, command.parameter, command.delay, command.fire_count);
            }
        }
    }
}
