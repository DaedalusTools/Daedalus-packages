namespace stairs {
    enum DynamicStairGeometry { DYNAMIC_TOPS = 4, DYNAMIC_PICKERS = 32 }

    editor::SourceTemplate dynamic_top_source(const array<editor::SourceTemplate> &in sources) {
        for (uint index = 0; index < sources.length(); ++index)
            if (sources[index].resource == "stairs:dynamic_template") return sources[index];
        return editor::SourceTemplate();
    }

    string validate_dynamic_top(const editor::SourceTemplate &in source) {
        if (source.resource != "stairs:dynamic_template") return "Dynamic stairs require their authored template.";
        int pickers = 0, groups = 0, configurations = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name == "bee2_template_colorpicker") {
                ++pickers;
                if (marker.group.findFirst("stair_") != 0 || marker.field("angles") != "-90 0 0" ||
                    marker.field("use_pattern", "0") != "0" || marker.field("remove_brush", "0") != "1" ||
                    marker.field("grid_snap", "0") != "0" || marker.field("priority", "0") != "0" ||
                    marker.field("tex_white") != "" || marker.field("tex_black") != "" || top_picker_face(marker) < 0)
                    return "Dynamic stairs contain unsupported colorpicker options.";
            } else if (marker.class_name == "func_detail") {
                ++groups;
            } else if (marker.class_name == "bee2_template_conf") {
                ++configurations;
                if (marker.field("realign_faces") != "774 681 602 755 803 665")
                    return "Dynamic stairs require their authored world-alignment declaration.";
            }
        }
        if (pickers != DYNAMIC_PICKERS || groups != DYNAMIC_TOPS || configurations != 1)
            return "Dynamic stairs require all four authored groups and colorpickers.";
        return "";
    }

    void append_dynamic_tops(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::SourceTemplate source = dynamic_top_source(input.templates);
        result.diagnostic = validate_dynamic_top(source);
        if (result.diagnostic != "") return;
        array<int> realigned = {774, 681, 602, 755, 803, 665};
        for (int step = 1; step <= DYNAMIC_TOPS; ++step) {
            string group = "stair_" + step;
            editor::TemplateBrush brush;
            brush.resource = source.resource;
            brush.origin = input.origin;
            brush.forward = input.item.pose.forward;
            brush.normal = input.item.pose.normal;
            brush.entity_target = input.target + "-brush_step_" + step;
            for (uint index = 0; index < source.markers.length(); ++index) {
                editor::SourceMarker marker = source.markers[index];
                if (marker.class_name == "func_detail" && marker.group == group)
                    for (uint solid = 0; solid < marker.solids.length(); ++solid)
                        brush.solids.insertLast(marker.solids[solid]);
            }
            if (brush.solids.length() == 0) {
                result.diagnostic = "Dynamic stairs are missing an authored moving step.";
                return;
            }
            int tile_faces = 0;
            for (uint index = 0; index < source.solids.length(); ++index) {
                editor::SourceSolid solid = source.solids[index];
                if (brush.solids.find(solid.identity) < 0) continue;
                for (uint side = 0; side < solid.faces.length(); ++side) {
                    editor::SourceFace face = solid.faces[side];
                    if (realigned.find(face.identity) >= 0) brush.realign_faces.insertLast(face.identity);
                    if (face.material == "METAL/BLACK_WALL_METAL_002B") {
                        add_texture(brush, face, input, "black");
                        ++tile_faces;
                    } else if (face.material == "ANIM_WP/FRAMEWORK/BACKPANELS_CHEAP" ||
                               face.material == "ANIM_WP/FRAMEWORK/SQUAREBEAMS") {
                        add_texture(brush, face, input);
                        brush.textures[brush.textures.length() - 1].special =
                            face.material == "ANIM_WP/FRAMEWORK/BACKPANELS_CHEAP" ? "behind" : "edge";
                    } else if (face.material == "METAL/BLACK_WALL_METAL_002D") {
                        editor::AuthoredFaceMaterial material;
                        material.face = face.identity;
                        material.material = resource::material_name("stairs:portal_edge");
                        brush.face_materials.insertLast(material);
                    } else if (face.material != "TOOLS/TOOLSNODRAW") {
                        result.diagnostic = "Dynamic stairs contain unsupported authored materials.";
                        return;
                    }
                }
            }
            if (tile_faces != DYNAMIC_PICKERS / DYNAMIC_TOPS) {
                result.diagnostic = "Dynamic stairs require all authored Normal 4x4 faces.";
                return;
            }
            result.brushes.insertLast(brush);
        }
        result.required_evidence.insertLast(top_evidence());
    }

    editor::FinalTileQueries dynamic_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        result.purpose = "dynamic";
        editor::SourceTemplate source = dynamic_top_source(input.templates);
        if (validate_dynamic_top(source) != "") return result;
        for (uint index = 0; index < source.markers.length(); ++index)
            if (source.markers[index].class_name == "bee2_template_colorpicker")
                add_probe(result, input, source.markers[index].position, editor::Vector(0, 0, 1));
        return result;
    }

    editor::FinalTileEdits finish_dynamic_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        editor::SourceTemplate source = dynamic_top_source(input.templates);
        result.diagnostic = validate_dynamic_top(source);
        if (result.diagnostic != "") return result;
        if (input.tiles.length() != DYNAMIC_PICKERS) {
            result.diagnostic = "Dynamic stairs require all final colorpicker samples.";
            return result;
        }
        int picker = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            editor::FinalTileFact tile = input.tiles[picker++];
            if (!tile.presence_is_resolved || tile.faces.length() > 1 || tile.kind == "unresolved") {
                result.diagnostic = "Dynamic stair colorpicker source tiles must be resolved.";
                return result;
            }
            if (!tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw") continue;
            if (!top_white(tile.kind) && !top_black(tile.kind)) {
                result.diagnostic = "Dynamic stair colorpickers require classified source tiles.";
                return result;
            }
            if (top_white(tile.kind)) {
                editor::FinalTileTextureColorEdit edit;
                edit.face = top_picker_face(marker);
                edit.color = "white";
                result.texture_color_edits.insertLast(edit);
            }
        }
        for (int cell = 0; cell < 2; ++cell) {
            editor::Vector center = input.origin + math::rotate_local(
                editor::Vector(cell * editor::CELL_SIZE, 0, -editor::HALF_CELL), input.item.pose);
            editor::SurfacePatch patch;
            patch.minimum = center - editor::Vector(editor::HALF_CELL, editor::HALF_CELL, 0);
            patch.maximum = center + editor::Vector(editor::HALF_CELL, editor::HALF_CELL, 0);
            patch.normal = input.item.pose.normal;
            result.removal_patches.insertLast(patch);
        }
        result.resolved_evidence.insertLast(top_evidence());
        return result;
    }
}
