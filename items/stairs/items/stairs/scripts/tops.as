namespace stairs {
    enum StaticStairGeometry {
        TOP_PICKERS = 32,
        TOP_GROUPS = 4
    }

    string top_evidence() {
        return "Static stair tops require final colorpicker and source-tile resolution.";
    }

    editor::SourceTemplate static_top_source(const array<editor::SourceTemplate> &in sources) {
        for (uint index = 0; index < sources.length(); ++index)
            if (sources[index].resource == "stairs:static_template") return sources[index];
        return editor::SourceTemplate();
    }

    int top_picker_face(const editor::SourceMarker &in marker) {
        string text = marker.field("faces");
        uint consumed = 0;
        int face = int(parseInt(text, 10, consumed));
        if (face <= 0 || consumed != text.length()) return -1;
        return face;
    }

    string validate_static_top(const editor::SourceTemplate &in source) {
        if (source.resource != "stairs:static_template")
            return "Static stairs require their selected authored template.";
        int pickers = 0, groups = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name == "bee2_template_colorpicker") {
                ++pickers;
                if (marker.field("angles") != "-90 0 0" || marker.field("use_pattern", "0") != "0" ||
                    marker.field("remove_brush", "0") != "1" || marker.field("grid_snap", "0") != "0" ||
                    marker.field("priority", "0") != "0" || marker.field("tex_white") != "" ||
                    marker.field("tex_black") != "" || top_picker_face(marker) < 0)
                    return "Static stairs contain unsupported colorpicker options.";
            } else if (marker.class_name == "func_detail") {
                ++groups;
            }
        }
        if (pickers != TOP_PICKERS || groups != TOP_GROUPS)
            return "Static stairs require all selected authored groups and colorpickers.";
        return "";
    }

    void append_static_tops(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::SourceTemplate source = static_top_source(input.templates);
        result.diagnostic = validate_static_top(source);
        if (result.diagnostic != "") return;
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = true;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "func_detail") continue;
            for (uint solid = 0; solid < marker.solids.length(); ++solid)
                brush.solids.insertLast(marker.solids[solid]);
        }
        int texture_faces = 0;
        for (uint index = 0; index < source.solids.length(); ++index) {
            editor::SourceSolid solid = source.solids[index];
            if (brush.solids.find(solid.identity) < 0) continue;
            for (uint side = 0; side < solid.faces.length(); ++side) {
                editor::SourceFace face = solid.faces[side];
                if (face.material == "METAL/BLACK_WALL_METAL_002B") {
                    add_texture(brush, face, input, "black");
                    ++texture_faces;
                } else if (face.material == "ANIM_WP/FRAMEWORK/BACKPANELS_CHEAP" ||
                           face.material == "ANIM_WP/FRAMEWORK/SQUAREBEAMS") {
                    // template_brush.py::TEX_TYPES maps these authored faces to Special behind/edge.
                    add_texture(brush, face, input);
                    brush.textures[brush.textures.length() - 1].special =
                        face.material == "ANIM_WP/FRAMEWORK/BACKPANELS_CHEAP" ? "behind" : "edge";
                } else if (face.material != "TOOLS/TOOLSNODRAW" &&
                           face.material != "METAL/BLACK_WALL_METAL_002D") {
                    result.diagnostic = "Static stairs contain unsupported authored materials.";
                    return;
                }
            }
        }
        if (brush.solids.length() == 0 || texture_faces != TOP_PICKERS) {
            result.diagnostic = "Static stairs require all authored Normal 4x4 faces.";
            return;
        }
        result.brushes.insertLast(brush);
        result.required_evidence.insertLast(top_evidence());
    }

    editor::FinalTileQueries top_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        editor::SourceTemplate source = static_top_source(input.templates);
        if (validate_static_top(source) != "") return result;
        // template_brush.py::retexture_template samples unpatterned pickers before removing their tiles.
        for (uint index = 0; index < source.markers.length(); ++index)
            if (source.markers[index].class_name == "bee2_template_colorpicker")
                add_probe(result, input, source.markers[index].position, editor::Vector(0, 0, 1));
        return result;
    }

    bool top_white(const string &in kind) {
        return kind == "white" || kind == "white_4x4" || kind == "goo_side_white";
    }

    bool top_black(const string &in kind) {
        return kind == "black" || kind == "black_4x4" || kind == "goo_side_black";
    }

    editor::FinalTileEdits finish_top_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        editor::SourceTemplate source = static_top_source(input.templates);
        result.diagnostic = validate_static_top(source);
        if (result.diagnostic != "") return result;
        int picker = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            editor::FinalTileFact tile = input.tiles[picker++];
            if (!tile.presence_is_resolved || tile.faces.length() > 1 || tile.kind == "unresolved") {
                result.diagnostic = "Static stair colorpicker source tiles must be resolved.";
                return result;
            }
            if (!tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw") continue;
            if (!top_white(tile.kind) && !top_black(tile.kind)) {
                result.diagnostic = "Static stair colorpickers require classified source tiles.";
                return result;
            }
            if (top_white(tile.kind)) {
                editor::FinalTileTextureColorEdit edit;
                edit.face = top_picker_face(marker);
                edit.color = "white";
                result.texture_color_edits.insertLast(edit);
            }
            editor::SurfacePatch patch;
            patch.minimum = tile.position - editor::Vector(HALF_QUARTER, HALF_QUARTER, 0);
            patch.maximum = tile.position + editor::Vector(HALF_QUARTER, HALF_QUARTER, 0);
            patch.normal = tile.normal;
            result.removal_patches.insertLast(patch);
        }
        result.resolved_evidence.insertLast(top_evidence());
        return result;
    }
}
