namespace stairs {
    enum BlockStairGeometry {
        QUARTER_SIZE = 32,
        HALF_QUARTER = 16,
        FIRST_RAISED_STEP = 2,
        LAST_STEP = 8,
        RAISED_STEP_COUNT = 7,
        PICKER_COUNT = RAISED_STEP_COUNT * QUARTERS,
        SETTER_COUNT = 36
    }

    string block_evidence() {
        return "Block stairs require resolved step colors, colorpickers and unforced side setters.";
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {"stairs:block", "stairs:static_template", "stairs:dynamic_template",
                            "stairs:wall_template", "stairs:p1_block", "stairs:p1_top"};
        return result;
    }

    editor::SourceTemplate block_source(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "stairs:block") return input.templates[index];
        return editor::SourceTemplate();
    }

    array<string> white_groups() {
        return {"white_2", "white_3", "white_4", "sml_white_5",
                "sml_white_6", "sml_white_7", "sml_white_8"};
    }

    editor::Vector setter_normal(const editor::SourceMarker &in marker) {
        string angles = marker.field("angles");
        if (angles == "0 0 90") return editor::Vector(0, -1, 0);
        if (angles == "0 180 90") return editor::Vector(0, 1, 0);
        if (angles == "0 270 90") return editor::Vector(-1, 0, 0);
        return editor::Vector();
    }

    string validate_block_source(const editor::SourceTemplate &in source) {
        if (source.resource != "stairs:block") return "Block stairs require their captured authored template.";
        int pickers = 0, setters = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name == "bee2_template_colorpicker") {
                ++pickers;
                if (marker.group != "" || marker.field("angles") != "-90 0 0" ||
                    marker.field("use_pattern", "0") != "0" || marker.field("remove_brush", "0") != "0" ||
                    marker.field("grid_snap", "0") != "0" || marker.field("priority", "0") != "0" ||
                    marker.field("tex_white") != "" || marker.field("tex_black") != "")
                    return "Block stairs contain unsupported colorpicker options.";
            } else if (marker.class_name == "bee2_template_tilesetter") {
                ++setters;
                if (marker.group != "clip" || marker.field("skin") != "4" ||
                    marker.field("force", "0") != "0" || marker.field("color") != "tile" ||
                    marker.field("color_picker") != "" || setter_normal(marker) == editor::Vector())
                    return "Block stairs contain unsupported tile setter options.";
            }
        }
        if (pickers != PICKER_COUNT || setters != SETTER_COUNT)
            return "Block stairs require all captured colorpickers and tile setters.";
        return "";
    }

    editor::Vector absolute(const editor::Vector &in value) {
        return editor::Vector(abs(value.x), abs(value.y), abs(value.z));
    }

    void add_face_texture(editor::TemplateBrush &inout brush, const editor::SourceFace &in face,
                          const editor::Vector &in origin, const editor::Pose &in pose,
                          const string &in color = "white", const string &in tile_size = "4x4") {
        // texturing.py::apply uses plane-point bounds, minus the authored face normal;
        // floor/ceiling generator selection negates only the world normal's Z component.
        editor::Vector world_normal = math::rotate_local(face.normal, pose);
        editor::Vector texture_normal(world_normal.x, world_normal.y, -world_normal.z);
        editor::TextureRequest texture;
        texture.face = face.identity;
        texture.position = origin + math::rotate_local(face.center - face.normal, pose) +
            editor::Vector(pose.phase_x * QUARTER_SIZE, pose.phase_y * QUARTER_SIZE, pose.phase_z * QUARTER_SIZE);
        texture.normal = texture_normal;
        texture.palette = color + (texture_normal.z > 0 ? ".floor" :
                                   texture_normal.z < 0 ? ".ceiling" : ".wall");
        texture.tile_size = tile_size;
        texture.upright = false;
        texture.preserve_recipe = true;
        brush.textures.insertLast(texture);
    }

    void add_texture(editor::TemplateBrush &inout brush, const editor::SourceFace &in face,
                     const editor::ExportInput &in input, const string &in color = "white") {
        add_face_texture(brush, face, input.origin, input.item.pose, color);
    }

    void append_block(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::SourceTemplate source = block_source(input);
        result.diagnostic = validate_block_source(source);
        if (result.diagnostic != "") return;
        result.required_evidence.insertLast(block_evidence());
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected) {
                result.diagnostic = "Stairs require selected Normal 4x4 texture recipes.";
                return result;
            }
            result.materials.insertLast(input.samples[index]);
        }
        return result;
    }

    void add_probe(editor::FinalTileQueries &inout result, const editor::ExportInput &in input,
                   const editor::Vector &in position, const editor::Vector &in normal) {
        editor::FinalTileProbe probe;
        probe.position = input.origin + math::rotate_local(position, input.item.pose);
        probe.normal = math::rotate_local(normal, input.item.pose);
        result.probes.insertLast(probe);
    }

    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        if (input.content.style == "BEE2_PORTAL_1")
            return portal1_tile_queries(input);
        if (input.content.style == "BEE2_CLEAN" && input.incoming_channels.length() != 0)
            return dynamic_tile_queries(input);
        if (input.content.style == "BEE2_CLEAN" && input.incoming_channels.length() == 0 &&
            input.item.property("StartDeployed", "1") == "1" && brush_option(input) == "0")
            return top_tile_queries(input);
        if (input.item.property("StartDeployed", "1") != "1" || brush_option(input) != "1" ||
            input.incoming_channels.length() != 0) return result;
        editor::SourceTemplate source = block_source(input);
        if (validate_block_source(source) != "") return result;
        // positioning.py::brush_at_loc offsets ReadSurfType by local Z=-64.
        for (int step = FIRST_RAISED_STEP; step <= LAST_STEP; ++step)
            for (int row = 0; row < QUARTERS; ++row)
                add_probe(result, input,
                    editor::Vector(-editor::HALF_CELL + HALF_QUARTER + (step - 1) * QUARTER_SIZE,
                                   -editor::HALF_CELL + HALF_QUARTER + row * QUARTER_SIZE, -editor::HALF_CELL),
                    editor::Vector(0, 0, 1));
        // template_brush.py::parse_template uses picker forward and setter up.
        for (uint index = 0; index < source.markers.length(); ++index)
            if (source.markers[index].class_name == "bee2_template_colorpicker")
                add_probe(result, input, source.markers[index].position, editor::Vector(0, 0, 1));
        for (uint index = 0; index < source.markers.length(); ++index)
            if (source.markers[index].class_name == "bee2_template_tilesetter")
                add_probe(result, input, source.markers[index].position, setter_normal(source.markers[index]));
        return result;
    }

    array<int> picker_faces(const editor::SourceMarker &in picker) {
        array<int> faces;
        string text = picker.field("faces");
        uint cursor = 0;
        while (cursor < text.length()) {
            uint consumed = 0;
            int face = int(parseInt(text.substr(cursor), 10, consumed));
            if (consumed == 0) return array<int>();
            faces.insertLast(face);
            cursor += consumed;
            while (cursor < text.length() && text.substr(cursor, 1) == " ") ++cursor;
        }
        return faces;
    }

    editor::TemplateBrush selected_block_brush(const editor::FinalTileInput &in input,
                                                const editor::SourceTemplate &in source,
                                                const array<string> &in step_colors,
                                                string &out diagnostic) {
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        // Keep playerclip from obscuring the snapshot that selected these groups.
        brush.detail = true;
        array<string> groups;
        for (int step = FIRST_RAISED_STEP; step <= LAST_STEP; ++step) {
            string color = step_colors[step - FIRST_RAISED_STEP];
            if (color == "none") continue;
            if (step < 5) groups.insertLast(color + "_" + step);
            else if ((step == 5 || step == 7) && color == "black" &&
                     step_colors[step - FIRST_RAISED_STEP + 1] == "black") {
                groups.insertLast(step == 5 ? "lrg_black_1" : "lrg_black_2");
                ++step;
            } else groups.insertLast("sml_" + color + "_" + step);
        }
        array<bool> found;
        found.resize(groups.length());
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "func_detail") continue;
            int group = groups.find(marker.group);
            if (group < 0) continue;
            found[group] = true;
            for (uint solid = 0; solid < marker.solids.length(); ++solid)
                brush.solids.insertLast(marker.solids[solid]);
        }
        bool clip_found = false;
        for (uint index = 0; index < source.solids.length(); ++index) {
            editor::SourceSolid solid = source.solids[index];
            if (solid.group == "clip") {
                clip_found = true;
                brush.solids.insertLast(solid.identity);
            }
        }
        for (uint index = 0; index < found.length(); ++index)
            if (!found[index]) diagnostic = "Block stairs are missing a selected authored step group.";
        if (!clip_found) diagnostic = "Block stairs are missing their authored playerclip.";
        if (diagnostic != "") return brush;
        for (uint index = 0; index < source.solids.length(); ++index) {
            editor::SourceSolid solid = source.solids[index];
            if (brush.solids.find(solid.identity) < 0) continue;
            for (uint side = 0; side < solid.faces.length(); ++side) {
                editor::SourceFace face = solid.faces[side];
                if (face.material == "TILE/WHITE_WALL_TILE003F")
                    add_face_texture(brush, face, input.origin, input.item.pose);
                else if (face.material == "METAL/BLACK_WALL_METAL_002A" ||
                         face.material == "METAL/BLACK_WALL_METAL_002B")
                    add_face_texture(brush, face, input.origin, input.item.pose, "black",
                                     face.material == "METAL/BLACK_WALL_METAL_002A" ? "2x2" : "4x4");
                else if (face.material == "ANIM_WP/FRAMEWORK/SQUAREBEAMS") {
                    add_face_texture(brush, face, input.origin, input.item.pose);
                    brush.textures[brush.textures.length() - 1].special = "edge";
                } else if (face.material != "TOOLS/TOOLSNODRAW" && face.material != "TOOLS/TOOLSPLAYERCLIP") {
                    diagnostic = "Block stairs contain unsupported selected authored materials.";
                    return brush;
                }
            }
        }
        return brush;
    }

    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.purpose == "p1_block")
            return finish_portal1_block(input);
        if (input.purpose == "p1_top" || input.purpose == "p1_top_dynamic")
            return finish_portal1_top(input);
        if (input.purpose == "dynamic")
            return finish_dynamic_tiles(input);
        if (input.tiles.length() == uint(TOP_PICKERS))
            return finish_top_tiles(input);
        if (input.item.property("StartDeployed", "1") != "1") return result;
        const int floor_count = RAISED_STEP_COUNT * QUARTERS;
        if (input.tiles.length() != uint(floor_count + PICKER_COUNT + SETTER_COUNT)) {
            result.diagnostic = "Block stairs require all final floor, picker and setter samples.";
            return result;
        }
        editor::Vector minimum = input.tiles[0].position, maximum = minimum;
        int white_in_step = 0, black_in_step = 0;
        array<string> step_colors;
        for (int index = 0; index < floor_count + PICKER_COUNT; ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved || tile.faces.length() > 1 || tile.kind == "unresolved") {
                result.diagnostic = "Block stairs require resolved floor and colorpicker source tiles.";
                return result;
            }
            bool missing_color = !tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw";
            bool white = tile.has_source_tile_entry &&
                (tile.kind == "white" || tile.kind == "white_4x4" || tile.kind == "goo_side_white");
            bool black = tile.has_source_tile_entry &&
                (tile.kind == "black" || tile.kind == "black_4x4" || tile.kind == "goo_side_black");
            if (!missing_color && !white && !black) {
                result.diagnostic = "Block stairs require classified floor and colorpicker source tiles.";
                return result;
            }
            if (index < floor_count) {
                if (white) ++white_in_step;
                if (black) ++black_in_step;
                if (index % QUARTERS == QUARTERS - 1) {
                    step_colors.insertLast(white_in_step == 0 && black_in_step == 0 ? "none" :
                                           white_in_step > black_in_step ? "white" : "black");
                    white_in_step = black_in_step = 0;
                }
                minimum = editor::Vector(minimum.x < tile.position.x ? minimum.x : tile.position.x,
                                         minimum.y < tile.position.y ? minimum.y : tile.position.y, minimum.z);
                maximum = editor::Vector(maximum.x > tile.position.x ? maximum.x : tile.position.x,
                                         maximum.y > tile.position.y ? maximum.y : tile.position.y, maximum.z);
            }
        }
        editor::SourceTemplate source;
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "stairs:block") source = input.templates[index];
        result.diagnostic = validate_block_source(source);
        if (result.diagnostic != "") return result;
        editor::TemplateBrush brush = selected_block_brush(input, source, step_colors, result.diagnostic);
        if (result.diagnostic != "") return result;
        if (step_colors[LAST_STEP - FIRST_RAISED_STEP] == "black") {
            editor::SourceTemplate wall;
            for (uint index = 0; index < input.templates.length(); ++index)
                if (input.templates[index].resource == "stairs:wall_template") wall = input.templates[index];
            int face = -1;
            for (uint solid = 0; solid < wall.solids.length(); ++solid)
                for (uint side = 0; side < wall.solids[solid].faces.length(); ++side)
                    if (wall.solids[solid].faces[side].normal == editor::Vector(-1, 0, 0)) {
                        if (face >= 0) {
                            result.diagnostic = "Stair wall scaling template has ambiguous mounting faces.";
                            return result;
                        }
                        face = wall.solids[solid].faces[side].identity;
                    }
            if (face < 0) {
                result.diagnostic = "Black step 8 requires its authored back-wall scaling template.";
                return result;
            }
            editor::Vector center = input.origin + math::rotate_local(editor::Vector(192, 0, 0), input.item.pose);
            editor::Vector direction = math::rotate_local(editor::Vector(-1, 0, 0), input.item.pose);
            editor::Vector radius = (editor::Vector(1, 1, 1) - absolute(direction)) * editor::HALF_CELL;
            editor::SurfaceTexturePatch patch;
            patch.minimum = center - radius;
            patch.maximum = center + radius;
            patch.normal = direction;
            patch.template_resource = wall.resource;
            patch.template_face = face;
            patch.template_origin = input.origin;
            patch.template_forward = input.item.pose.forward;
            patch.template_normal = input.item.pose.normal;
            result.texture_patches.insertLast(patch);
        }
        array<int> picked_faces;
        int picker_index = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            editor::FinalTileFact tile = input.tiles[floor_count + picker_index++];
            if (!tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw") continue;
            array<int> faces = picker_faces(marker);
            if (faces.length() == 0) {
                result.diagnostic = "Block stairs require valid authored colorpicker face references.";
                return result;
            }
            string color = top_white(tile.kind) ? "white" : "black";
            for (uint request = 0; request < brush.textures.length(); ++request) {
                editor::TextureRequest texture = brush.textures[request];
                if (texture.special != "" || faces.find(texture.face) < 0 ||
                    picked_faces.find(texture.face) >= 0) continue;
                int separator = texture.palette.findFirst(".");
                if (separator < 0) {
                    result.diagnostic = "Block stairs require a directional Normal texture palette.";
                    return result;
                }
                brush.textures[request].palette = color + texture.palette.substr(separator);
                picked_faces.insertLast(texture.face);
            }
        }
        if (picker_index != PICKER_COUNT) {
            result.diagnostic = "Block stairs require their captured colorpicker template.";
            return result;
        }
        for (int index = floor_count + PICKER_COUNT; index < int(input.tiles.length()); ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved || tile.kind == "unresolved" || tile.faces.length() > 1) {
                result.diagnostic = "Block stair side and rear tile presence must be resolved.";
                return result;
            }
            if (!tile.has_source_tile_entry || tile.kind == "void" || tile.kind == "nodraw") continue;
            if (tile.kind != "white" && tile.kind != "white_4x4" && tile.kind != "black" &&
                tile.kind != "black_4x4" && tile.kind != "goo_side_white" && tile.kind != "goo_side_black") {
                result.diagnostic = "Block stair setters require classified source tiles.";
                return result;
            }
            editor::Vector radius = (editor::Vector(1, 1, 1) - absolute(tile.normal)) * HALF_QUARTER;
            editor::SurfacePatch patch;
            patch.minimum = tile.position - radius;
            patch.maximum = tile.position + radius;
            patch.normal = tile.normal;
            result.nodraw_patches.insertLast(patch);
        }
        editor::SurfacePatch floor;
        floor.minimum = minimum - editor::Vector(HALF_QUARTER, HALF_QUARTER, 0);
        floor.maximum = maximum + editor::Vector(HALF_QUARTER, HALF_QUARTER, 0);
        floor.normal = editor::Vector(0, 0, 1);
        result.nodraw_patches.insertLast(floor);
        result.authored_brushes.insertLast(brush);
        result.resolved_evidence.insertLast(block_evidence());
        return result;
    }
}
