namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double vector_length(const editor::Vector &in value) from "math";
    import double radians_per_degree() from "math";
}

namespace funnel {
    editor::SourceTemplate source(const editor::ExportInput &in input, const string &in resource) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "funnel.emitter:" + resource) return input.templates[index];
        return editor::SourceTemplate();
    }

    bool selected(const string &in group, const string &in choice) { return group == "" || group == choice; }

    editor::SurfaceProbes surface_probes(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        // Clean frame selection includes quarter-cell centers.
        for (int x = -48; x <= 48; x += 32)
            for (int y = -48; y <= 48; y += 32) {
                editor::SurfaceProbe probe;
                probe.position = input.origin + math::rotate_local(editor::Vector(x, y, -64), input.item.pose);
                probe.normal = input.item.pose.normal;
                probe.require_plain_terrain = probe.include_owners = true;
                result.probes.insertLast(probe);
            }
        return result;
    }

    array<int> picker_faces(const editor::SourceMarker &in marker) {
        array<int> result;
        string text = marker.field("faces");
        uint index = 0;
        while (index < text.length()) {
            if (text[index] == 32 || (text[index] >= 9 && text[index] <= 13)) { ++index; continue; }
            uint end = index;
            while (end < text.length() && text[end] != 32 && (text[end] < 9 || text[end] > 13)) ++end;
            string word = text.substr(index, end - index);
            uint consumed = 0;
            int64 face = parseInt(word, 10, consumed);
            if (consumed != word.length()) return array<int>();
            result.insertLast(int(face));
            index = end;
        }
        return result;
    }

    editor::Vector face_center(const editor::SourceFace &in face) {
        editor::Vector low = face.vertices[0], high = low;
        for (uint index = 1; index < face.vertices.length(); ++index) {
            editor::Vector point = face.vertices[index];
            low = editor::Vector(point.x < low.x ? point.x : low.x, point.y < low.y ? point.y : low.y,
                                 point.z < low.z ? point.z : low.z);
            high = editor::Vector(point.x > high.x ? point.x : high.x, point.y > high.y ? point.y : high.y,
                                  point.z > high.z ? point.z : high.z);
        }
        return (low + high) * 0.5;
    }

    void normal_texture(editor::TemplateBrush &inout brush, const editor::SourceFace &in face,
                        const editor::ExportInput &in input) {
        editor::TextureRequest texture;
        texture.face = face.identity;
        editor::Vector world_normal = math::rotate_local(face.normal, input.item.pose);
        editor::Vector normal(world_normal.x, world_normal.y, -world_normal.z);
        string orientation = normal.z > 0.8 ? "floor" : normal.z < -0.8 ? "ceiling" : "wall";
        if (orientation != "wall") texture.normal = editor::Vector(0, 0, normal.z > 0 ? 1 : -1);
        else if (abs(normal.x) >= abs(normal.y)) texture.normal = editor::Vector(normal.x < 0 ? -1 : 1, 0, 0);
        else texture.normal = editor::Vector(0, normal.y < 0 ? -1 : 1, 0);
        texture.position = input.origin + math::rotate_local(face_center(face) - face.normal, input.item.pose) +
            editor::Vector(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        texture.palette = "white." + orientation;
        texture.tile_size = "4x4";
        texture.upright = false;
        texture.preserve_recipe = true;
        brush.textures.insertLast(texture);
    }

    void append_frame(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        if (input.surfaces.length() != 16) {
            result.diagnostic = "Funnel frame requires sixteen backing quarters.";
            return;
        }
        bool white = false, black = false;
        for (uint index = 0; index < input.surfaces.length(); ++index) {
            if (!input.surfaces[index].exists || input.surfaces[index].owners.length() != 0) {
                result.diagnostic = "Funnel frame requires exposed plain terrain without competing item ownership.";
                return;
            }
            white = white || input.surfaces[index].white;
            black = black || !input.surfaces[index].white;
        }
        string group = white && black ? "multi" : "single";
        editor::SourceTemplate frame = source(input, "frame");
        editor::TemplateBrush world, detail;
        world.resource = detail.resource = frame.resource;
        world.origin = detail.origin = input.origin;
        world.forward = detail.forward = input.item.pose.forward;
        world.normal = detail.normal = input.item.pose.normal;
        detail.detail = true;
        array<int> entity_solids, patterned;
        for (uint index = 0; index < frame.markers.length(); ++index) {
            editor::SourceMarker marker = frame.markers[index];
            for (uint solid = 0; solid < marker.solids.length(); ++solid) {
                entity_solids.insertLast(marker.solids[solid]);
                if (marker.class_name == "func_detail" && selected(marker.group, group))
                    detail.solids.insertLast(marker.solids[solid]);
            }
        }
        for (uint index = 0; index < frame.markers.length(); ++index) {
            editor::SourceMarker marker = frame.markers[index];
            if (!selected(marker.group, group)) continue;
            bool picker = marker.class_name == "bee2_template_colorpicker";
            bool setter = marker.class_name == "bee2_template_tilesetter";
            if (!picker && !setter) continue;
            if ((picker && (marker.field("use_pattern") != "1" ||
                           (marker.field("remove_brush") != "0" && marker.field("remove_brush") != "1"))) ||
                (setter && (marker.field("skin") != "5" || marker.field("force", "0") != "0"))) {
                result.diagnostic = "Unsupported funnel frame marker policy.";
                return;
            }
            if (picker) {
                editor::PatternRequest pattern;
                pattern.position = marker.position;
                pattern.normal = editor::Vector(0, 0, 1);
                array<int> faces = picker_faces(marker);
                for (uint face = 0; face < faces.length(); ++face) {
                    if (patterned.find(faces[face]) >= 0) {
                        result.diagnostic = "Funnel frame has duplicate pattern faces.";
                        return;
                    }
                    patterned.insertLast(faces[face]);
                }
                for (uint face = 0; face < faces.length(); ++face) {
                    bool in_detail = false;
                    for (uint solid = 0; solid < frame.solids.length(); ++solid)
                        if (detail.solids.find(frame.solids[solid].identity) >= 0)
                            for (uint side = 0; side < frame.solids[solid].faces.length(); ++side)
                                in_detail = in_detail || frame.solids[solid].faces[side].identity == faces[face];
                    if (in_detail) {
                        editor::PatternRequest request = pattern;
                        request.faces = {faces[face]};
                        detail.patterns.insertLast(request);
                    } else pattern.faces.insertLast(faces[face]);
                }
                if (pattern.faces.length() != 0) world.patterns.insertLast(pattern);
            }
            if (setter || marker.field("remove_brush") == "1") {
                editor::SurfacePatch patch;
                editor::Vector center = input.origin + math::rotate_local(marker.position, input.item.pose);
                patch.normal = input.item.pose.normal;
                editor::Vector radius(patch.normal.x == 0 ? 16 : 0, patch.normal.y == 0 ? 16 : 0,
                                      patch.normal.z == 0 ? 16 : 0);
                patch.minimum = center - radius;
                patch.maximum = center + radius;
                bool duplicate = false;
                for (uint previous = 0; previous < result.removal_patches.length(); ++previous)
                    duplicate = duplicate || result.removal_patches[previous].minimum == patch.minimum;
                if (!duplicate) result.removal_patches.insertLast(patch);
            }
        }
        for (uint index = 0; index < frame.solids.length(); ++index) {
            editor::SourceSolid solid = frame.solids[index];
            bool is_detail = detail.solids.find(solid.identity) >= 0;
            if (!is_detail && (entity_solids.find(solid.identity) >= 0 || !selected(solid.group, group))) continue;
            if (!is_detail) world.solids.insertLast(solid.identity);
            for (uint face = 0; face < solid.faces.length(); ++face)
                if (solid.faces[face].material == "TILE/WHITE_WALL_TILE003F" &&
                    patterned.find(solid.faces[face].identity) < 0) {
                    if (is_detail) normal_texture(detail, solid.faces[face], input);
                    else normal_texture(world, solid.faces[face], input);
                }
        }
        if (world.solids.length() == 0 || detail.solids.length() == 0) {
            result.diagnostic = "Funnel frame requires authored world and detail geometry.";
            return;
        }
        result.brushes.insertLast(world);
        result.brushes.insertLast(detail);
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected) {
                result.diagnostic = "Funnel frame requires resolved Normal texture recipes.";
                return result;
            }
            result.materials.insertLast(input.samples[index]);
        }
        return result;
    }
}
