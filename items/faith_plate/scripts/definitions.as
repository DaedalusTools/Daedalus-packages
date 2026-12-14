namespace faith_plate {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "PlateSize")
            result.feedback = "focus";
        else if (input.property != "StartEnabled")
            result.control = "none";
        return result;
    }

    editor::PropertyMenuPlan large_property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property != "StartEnabled" && input.property != "PlateSize")
            result.control = "none";
        return result;
    }

    bool large(const editor::Item &in item) {
        return item.child == "large_plate" || item.property("PlateSize", "small") == "large";
    }
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result; result.visible = !input.item.hidden; result.terrain_clearance_depth = 1; return result;
    }
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        bool target = is_target(input.item), legacy_large = input.item.child == "large_plate";
        result.target_name = target ? "targ" : "fp";
        result.handle = editor::HANDLE_VERTICAL_CONTROL; result.export_offset = editor::Vector(64, 64, 64);
        result.occupies_voxel = !target;
        if (target) result.render_color = 0xffeadd92;
        else {
            result.input_channels = {"CONNECTION_STANDARD"};
            result.hidden_properties = {"CatapultSpeed", "TargetName", "ConnectionCount"};
            result.property_effects.insertLast(editor::Field("ConnectionCount", "1"));
            if (!legacy_large) result.subtype_property = "PlateSize";
        }
        for (int index = 0; index < (target || legacy_large ? 1 : 2); ++index) {
            bool triple = legacy_large || index == 1;
            editor::Variant variant;
            variant.id = target ? "target" : triple ? "large" : "small";
            variant.name = variant.tooltip = target ? "Faith Plate Target" : triple ? "Large Faith Plate" : "Faith Plate";
            variant.in_palette = !target && !legacy_large;
            if (!target) variant.icon = triple ? "faith_plate:large_icon" : "faith_plate.plate:icon";
            variant.models.insertLast(editor::Asset(target ? "editor_contract:prev_target_handle_mdl" :
                                                   triple ? "faith_plate:large_editor_model" : "faith_plate.plate:prev_faithplate_mdl"));
            variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"));
            variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveOther"));
            result.variants.insertLast(variant);
        }
        editor::Voxel voxel;
        voxel.collide_type = target ? 0 : 1; voxel.collide_against = target ? 0 : 101;
        editor::VoxelSurface face; face.has_position = false; face.has_normal = true;
        face.normal = editor::Vector(0, 0, 1); voxel.surfaces.insertLast(face);
        result.voxels.insertLast(voxel);
        if (target) return result;
        voxel = editor::Voxel();
        voxel.position = editor::Vector(0, 0, -1); voxel.embedded = true; voxel.anchor = false;
        voxel.collide_type = voxel.collide_against = 0;
        result.voxels.insertLast(voxel);
        editor::EmbeddedSolid first, second;
        first.center = editor::Vector(64, 16, 128); first.dimensions = editor::Vector(64, 32, 4); first.grid = 3;
        second.center = editor::Vector(48, 112, 128); second.dimensions = editor::Vector(96, 32, 4); second.grid = 3;
        result.embedded_solids = {first, second};
        array<editor::Vector> positions = {
            editor::Vector(-1, 3, 0), editor::Vector(-1, 4, 0), editor::Vector(8, 3, 0), editor::Vector(8, 4, 0),
            editor::Vector(3, -2, 0), editor::Vector(5, -1, 0), editor::Vector(2, 9, 0), editor::Vector(4, 9, 0)};
        array<editor::Vector> signage = {
            editor::Vector(-2, 2, 0), editor::Vector(-2, 5, 0), editor::Vector(9, 2, 0), editor::Vector(9, 5, 0),
            editor::Vector(2, -1, 0), editor::Vector(4, -2, 0), editor::Vector(3, 8, 0), editor::Vector(5, 8, 0)};
        for (uint index = 0; index < positions.length(); ++index) {
            editor::ConnectionPoint point; point.position = positions[index]; point.signage_offset = signage[index];
            point.direction = index < 2 ? editor::Vector(1, 0, 0) : index < 4 ? editor::Vector(-1, 0, 0) :
                              index < 6 ? editor::Vector(0, 1, 0) : editor::Vector(0, -1, 0);
            point.priority = point.group = index < 2 ? 0 : index < 4 ? 2 : 1;
            result.connection_points.insertLast(point);
        }
        return result;
    }
    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        if (!is_target(input.item)) result.features = {"FaithPlate"};
        return result;
    }
}
