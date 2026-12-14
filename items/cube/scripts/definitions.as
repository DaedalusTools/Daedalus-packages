namespace cube {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "CubeType";
        result.target_name = "cu";
        result.handle = editor::HANDLE_SIX_POSITIONS;
        result.preview_handle_state = 2;
        result.invalid_surfaces = 6;
        result.can_anchor_on_barriers = result.can_anchor_on_fields = true;
        result.export_offset = editor::Vector(64, 64, 64);
        result.property_effects.insertLast(editor::Field("DropperEnabled", "4294967295"));
        array<string> names = {"Weighted Cube", "Companion Cube", "Reflection Cube", "Edgeless Safety Cube", "Franken Cube"};
        array<string> models = {"cube:prev_cube_mdl", "cube.cube:prev_cubecompanion_mdl", "cube.cube:prev_cubelaser_mdl", "cube.cube:prev_cubesphere_mdl", "cube.cube:prev_frankenturret_mdl"};
        array<string> falling = {"cube.cube:prev_cube_falling_mdl", "cube.cube:prev_comp_cube_falling_mdl", "cube.cube:prev_laser_cube_falling_mdl",
                                 "cube.cube:prev_cubesphere_falling_mdl", "cube.cube:prev_frankenturret_falling_mdl"};
        array<string> icons = {"weighted_icon", "companion_icon", "reflection_icon", "sphere_icon", "franken_icon"};
        array<string> identities = {"weighted", "companion", "reflection", "sphere", "franken"};
        array<string> events = {"ANIM_IDLE", "ANIM_EDITING_ACTIVATE", "ANIM_EDITING_DEACTIVATE", "ANIM_FALLING_IDLE",
                                "ANIM_FALLING_EDITING_ACTIVATE", "ANIM_FALLING_EDITING_DEACTIVATE",
                                "ANIM_FALLING_TO_GROUND", "ANIM_GROUND_TO_FALLING",
                                "ANIM_FALLING_TO_GROUND_EDITING", "ANIM_GROUND_TO_FALLING_EDITING"};
        array<string> sequences = {"0", "2", "3", "1", "4", "5", "7", "9", "6", "8"};
        for (uint index = 0; index < names.length(); ++index) {
            editor::Variant variant;
            variant.id = identities[index];
            variant.name = variant.tooltip = names[index];
            variant.icon = "cube.cube:" + icons[index];
            variant.models.insertLast(editor::Asset(models[index]));
            variant.models.insertLast(editor::Asset(falling[index], index == 2 ? "cube.cube:prev_mats_cuberedirection_png" : ""));
            for (uint event = 0; event < events.length(); ++event)
                variant.animations.insertLast(editor::Field(events[event], sequences[event]));
            variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceCube"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandCube"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseCube"));
            variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveCube"));
            result.variants.insertLast(variant);
        }
        editor::Voxel voxel;
        voxel.collide_type = voxel.collide_against = 2;
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y)
                for (int z = 0; z <= 1; ++z)
                    voxel.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, z)));
        result.voxels.insertLast(voxel);
        return result;
    }
}

namespace dropper {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "cd";
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.invalid_surfaces = 5;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.property_effects.insertLast(editor::Field("DropperEnabled", "4294967295"));
        result.property_effects.insertLast(editor::Field("ConnectionCount", "1"));
        result.hidden_properties.insertLast("ItemFallStraightDown");
        editor::Variant variant;
        variant.id = "standard";
        variant.name = "Cube Dropper";
        variant.in_palette = false;
        variant.models.insertLast(editor::Asset("cube.dropper:prev_dropper_mdl"));
        variant.animations.insertLast(editor::Field("ANIM_IDLE", "0"));
        variant.animations.insertLast(editor::Field("ANIM_EDITING_ACTIVATE", "1"));
        variant.animations.insertLast(editor::Field("ANIM_EDITING_DEACTIVATE", "2"));
        variant.animations.insertLast(editor::Field("ANIM_DISAPPEAR", "3"));
        variant.animations.insertLast(editor::Field("ANIM_REAPPEAR", "4"));
        result.variants.insertLast(variant);
        editor::Voxel voxel;
        result.voxels.insertLast(voxel);
        voxel.embedded = true; voxel.anchor = false;
        voxel.position = editor::Vector(0, 0, -1);
        voxel.collide_type = voxel.collide_against = 0;
        result.voxels.insertLast(voxel);
        editor::EmbeddedSolid solid;
        solid.center = editor::Vector(64, 64, 128);
        solid.dimensions = editor::Vector(128, 128, 4);
        solid.grid = 3;
        result.embedded_solids.insertLast(solid);
        for (int side = 0; side < 4; ++side)
            for (int slot = 0; slot < 2; ++slot) {
                editor::ConnectionPoint point;
                if (side < 2) {
                    point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                    point.position = editor::Vector(side == 0 ? -1 : 8, 3 + slot, 0);
                    point.signage_offset = editor::Vector(side == 0 ? -2 : 9, slot == 0 ? 2 : 5, 0);
                } else {
                    point.direction = editor::Vector(0, side == 2 ? 1 : -1, 0);
                    point.position = editor::Vector(3 + slot, side == 2 ? -1 : 8, 0);
                    point.signage_offset = editor::Vector(slot == 0 ? 2 : 5, side == 2 ? -2 : 9, 0);
                }

                result.connection_points.insertLast(point);
            }
        return result;
    }
}

namespace cube_package {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "AutoDrop" || input.property == "AutoRespawn") {
            result.enabled = input.item.property("DropperEnabled", "1") != "0";
        } else if (input.property == "CubeType") {
            result.feedback = "focus";
        } else if (input.property == "DropperEnabled") {
            if (input.accepted != "" && input.previous != input.accepted)
                result.feedback = input.accepted == "1" ? "enable" : "disable";
        } else {
            result.control = "none";
        }
        return result;
    }
}
