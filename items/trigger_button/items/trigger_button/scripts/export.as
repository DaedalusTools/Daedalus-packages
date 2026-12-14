namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
}

namespace trigger_button {
    enum ExportConstants {
        TILE_WIDTH = 32,
        HALF_TILE_WIDTH = 16,
        SURFACE_DEPTH = 4,
        BUTTON_ORIGIN_RISE = 96,
        BASE_SURFACE_COUNT = 16,
        PILLAR_SURFACE_COUNT = 64,
        TOTAL_SURFACE_COUNT = BASE_SURFACE_COUNT + PILLAR_SURFACE_COUNT
    }

    class SurfaceTile {
        editor::Vector center, minimum, maximum;
        editor::SurfaceClaim region;
    }

    editor::SourceTemplate find_template(const editor::ExportInput &in input, const string &in resource) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == resource)
                return input.templates[index];
        return editor::SourceTemplate();
    }

    bool is_surface_marker(const string &in class_name) {
        return class_name == "bee2_template_tilesetter" || class_name == "bee2_template_colorpicker";
    }

    bool is_entity_solid(const editor::SourceTemplate &in source, int identity) {
        for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index)
            for (uint solid_index = 0; solid_index < source.markers[marker_index].solids.length(); ++solid_index)
                if (source.markers[marker_index].solids[solid_index] == identity)
                    return true;
        return false;
    }

    array<editor::Vector> surface_markers(const editor::SourceTemplate &in source) {
        array<editor::Vector> result;
        for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
            editor::SourceMarker marker = source.markers[marker_index];
            if (!is_surface_marker(marker.class_name))
                continue;
            bool found = false;
            uint insertion = result.length();
            for (uint existing = 0; existing < result.length(); ++existing) {
                if (result[existing] == marker.position)
                    found = true;
                if (insertion == result.length() &&
                    (marker.position.x < result[existing].x ||
                     (marker.position.x == result[existing].x && marker.position.y < result[existing].y)))
                    insertion = existing;
            }
            if (!found)
                result.insertAt(insertion, marker.position);
        }
        return result;
    }

    editor::Vector trigger_button_origin(const editor::ExportInput &in input) {
        return input.origin + editor::Vector(0, 0, BUTTON_ORIGIN_RISE);
    }

    editor::Vector grid_phase(const editor::ExportInput &in input) {
        return editor::Vector(input.item.pose.phase_x * TILE_WIDTH,
                              input.item.pose.phase_y * TILE_WIDTH,
                              input.item.pose.phase_z * TILE_WIDTH);
    }

    string surface_palette(bool white, const editor::Vector &in normal) {
        return (white ? "white." : "black.") +
            (normal.z > 0 ? "floor" : normal.z < 0 ? "ceiling" : "wall");
    }

    editor::SurfaceProbes surface_probes(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        editor::SourceTemplate base = find_template(input, "trigger_button.trigger_button:weighted_base_template");
        editor::SourceTemplate pillar = find_template(input, "trigger_button.trigger_button:pillar_template");
        array<editor::Vector> base_markers = surface_markers(base);
        if (base_markers.length() != BASE_SURFACE_COUNT)
            return result;

        for (uint index = 0; index < base_markers.length(); ++index) {
            editor::SurfaceProbe probe;
            probe.position = input.origin + math::rotate_local(base_markers[index], input.item.pose);
            probe.normal = input.item.pose.normal;
            probe.require_plain_terrain = true;
            probe.include_owners = true;
            result.probes.insertLast(probe);
        }
        editor::Vector pillar_origin = trigger_button_origin(input);
        for (uint index = 0; index < pillar.markers.length(); ++index) {
            editor::SourceMarker marker = pillar.markers[index];
            if (marker.class_name != "bee2_template_tilesetter")
                continue;
            editor::Vector local_normal;
            if (!tilesetter_normal(marker, local_normal))
                return editor::SurfaceProbes();
            editor::SurfaceProbe probe;
            probe.position = pillar_origin + math::rotate_local(marker.position, input.item.pose);
            probe.normal = math::rotate_local(local_normal, input.item.pose);
            probe.require_plain_terrain = true;
            probe.include_owners = true;
            result.probes.insertLast(probe);
        }
        return result;
    }

    bool is_valid_group(const string &in group) {
        return group == "" || group == "common" || group == "single" || group == "multi";
    }

    bool is_selected_group(const string &in group, bool single) {
        return group == "" || group == "common" || group == (single ? "single" : "multi");
    }

    string source_tile_size(string material) {
        for (uint index = 0; index < material.length(); ++index)
            if (material[index] >= 65 && material[index] <= 90)
                material[index] += 32;
        const array<string> materials = {
            "metal/black_wall_metal_002a", "metal/black_wall_metal_002b", "metal/black_wall_metal_002c",
            "metal/black_wall_metal_002e", "tile/white_wall_tile001a", "tile/white_wall_tile003a",
            "tile/white_wall_tile003b", "tile/white_wall_tile003c", "tile/white_wall_tile003f",
            "tile/white_wall_tile003h", "tile/white_wall_state"
        };
        const array<string> sizes = {
            "2x2", "4x4", "1x1", "2x1", "1x1", "1x1", "1x1", "2x2", "4x4", "1x1", "2x2"
        };
        int index = materials.find(material);
        return index < 0 ? "" : sizes[index];
    }

    string pillar_tile_size(const string &in material) {
        string normalized = material;
        for (uint index = 0; index < normalized.length(); ++index)
            if (normalized[index] >= 65 && normalized[index] <= 90)
                normalized[index] += 32;
        if (normalized.length() >= 5 && normalized.substr(normalized.length() - 5) == "_002a")
            return "2x2";
        if (normalized.length() >= 5 && normalized.substr(normalized.length() - 5) == "_002b")
            return "4x4";
        if (normalized.length() >= 5 && normalized.substr(normalized.length() - 5) == "_002c")
            return "1x1";
        return "";
    }

    editor::SourceFace source_face(const editor::SourceTemplate &in source, int identity) {
        for (uint solid_index = 0; solid_index < source.solids.length(); ++solid_index)
            for (uint face_index = 0; face_index < source.solids[solid_index].faces.length(); ++face_index)
                if (source.solids[solid_index].faces[face_index].identity == identity)
                    return source.solids[solid_index].faces[face_index];
        return editor::SourceFace();
    }

    SurfaceTile surface_tile(const editor::Vector &in local, const editor::ExportInput &in input) {
        SurfaceTile result;
        result.center = input.origin + math::rotate_local(local, input.item.pose);
        editor::Vector normal = input.item.pose.normal;
        result.minimum = result.center - editor::Vector(
            normal.x == 0 ? HALF_TILE_WIDTH : normal.x > 0 ? SURFACE_DEPTH : 0,
            normal.y == 0 ? HALF_TILE_WIDTH : normal.y > 0 ? SURFACE_DEPTH : 0,
            normal.z == 0 ? HALF_TILE_WIDTH : normal.z > 0 ? SURFACE_DEPTH : 0);
        result.maximum = result.center + editor::Vector(
            normal.x == 0 ? HALF_TILE_WIDTH : normal.x < 0 ? SURFACE_DEPTH : 0,
            normal.y == 0 ? HALF_TILE_WIDTH : normal.y < 0 ? SURFACE_DEPTH : 0,
            normal.z == 0 ? HALF_TILE_WIDTH : normal.z < 0 ? SURFACE_DEPTH : 0);
        result.region.minimum = result.minimum;
        result.region.maximum = result.maximum;
        result.region.axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        if (normal.x != 0)
            result.region.minimum.x = result.region.maximum.x = result.center.x;
        if (normal.y != 0)
            result.region.minimum.y = result.region.maximum.y = result.center.y;
        if (normal.z != 0)
            result.region.minimum.z = result.region.maximum.z = result.center.z;
        return result;
    }

    bool is_grid_aligned(const editor::Vector &in position, const editor::Vector &in normal) {
        editor::Vector grid = (position - editor::Vector(
            normal.x == 0 ? HALF_TILE_WIDTH : 0,
            normal.y == 0 ? HALF_TILE_WIDTH : 0,
            normal.z == 0 ? HALF_TILE_WIDTH : 0)) * (1.0 / TILE_WIDTH);
        return grid.x == int(grid.x) && grid.y == int(grid.y) && grid.z == int(grid.z);
    }

    array<int> picker_faces(const editor::SourceMarker &in picker) {
        array<int> result;
        string text = picker.field("faces");
        uint index = 0;
        while (index < text.length()) {
            if (text[index] == 32 || (text[index] >= 9 && text[index] <= 13)) {
                ++index;
                continue;
            }
            uint end = index;
            while (end < text.length() && text[end] != 32 && (text[end] < 9 || text[end] > 13))
                ++end;
            string word = text.substr(index, end - index);
            uint consumed = 0;
            int64 face = parseInt(word, 10, consumed);
            if (consumed != word.length() || face <= 0 || face > 2147483647 ||
                result.find(int(face)) >= 0)
                return array<int>();
            result.insertLast(int(face));
            index = end;
        }
        return result;
    }

    int tile_index(const array<editor::Vector> &in markers, const editor::Vector &in position) {
        for (uint index = 0; index < markers.length(); ++index)
            if (markers[index] == position)
                return int(index);
        return -1;
    }

    bool has_standard_channels(const editor::ExportInput &in input) {
        if (input.incoming_channels.length() != 0)
            return false;
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD")
                return false;
        return true;
    }

    bool tilesetter_normal(const editor::SourceMarker &in marker, editor::Vector &out normal) {
        string angles = marker.field("angles", "0 0 0");
        if (angles == "0 0 0") {
            normal = editor::Vector(0, 0, 1);
            return true;
        }
        if (angles == "0 0 90") {
            normal = editor::Vector(0, 1, 0);
            return true;
        }
        if (angles == "0 90 90") {
            normal = editor::Vector(-1, 0, 0);
            return true;
        }
        if (angles == "0 180 90") {
            normal = editor::Vector(0, -1, 0);
            return true;
        }
        if (angles == "0 270 90") {
            normal = editor::Vector(1, 0, 0);
            return true;
        }
        return false;
    }

    void append_surface_claim(editor::ExportPlan &inout result, const SurfaceTile &in tile) {
        result.complete_regions.insertLast(tile.region);
    }

    void append_seal(editor::ExportPlan &inout result, const SurfaceTile &in tile,
                     const editor::Vector &in forward, const editor::Vector &in normal) {
        result.cutouts.insertLast(editor::Region());
        uint cutout_index = result.cutouts.length() - 1;
        result.cutouts[cutout_index].minimum = tile.minimum;
        result.cutouts[cutout_index].maximum = tile.maximum;
        result.claims.insertLast(tile.region);
        editor::SurfaceSlab slab;
        slab.center = tile.center;
        slab.forward = forward;
        slab.normal = normal;
        slab.half_width = slab.half_height = HALF_TILE_WIDTH;
        slab.depth = SURFACE_DEPTH;
        slab.material = resource::material_name("tool_materials:nodraw");
        result.slabs.insertLast(slab);
    }

    void append_weighted_base(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                              const editor::SourceTemplate &in source) {
        array<editor::Vector> markers = surface_markers(source);
        if (markers.length() != BASE_SURFACE_COUNT || input.surfaces.length() < markers.length()) {
            result.diagnostic = "Trigger Button weighted template requires sixteen surface probes.";
            return;
        }
        for (uint index = 1; index < markers.length(); ++index)
            if (markers[index].x != markers[0].x + int(index / 4) * TILE_WIDTH ||
                markers[index].y != markers[0].y + int(index % 4) * TILE_WIDTH ||
                markers[index].z != markers[0].z) {
                result.diagnostic = "Trigger Button weighted template markers must form a 4x4 grid.";
                return;
            }

        array<SurfaceTile> tiles;
        bool has_white = false, has_black = false, is_aligned = true;
        for (uint index = 0; index < markers.length(); ++index) {
            if (!input.surfaces[index].exists || input.surfaces[index].owners.length() != 0) {
                result.diagnostic = "Trigger Button requires a complete, unshared plain backing surface.";
                return;
            }
            tiles.insertLast(surface_tile(markers[index], input));
            is_aligned = is_aligned && is_grid_aligned(tiles[index].center, input.item.pose.normal);
            if (input.surfaces[index].white)
                has_white = true;
            else
                has_black = true;
        }
        if (!is_aligned) {
            result.diagnostic = "Trigger Button weighted surface must align to the 32-unit grid.";
            return;
        }
        bool single = !(has_white && has_black);
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = trigger_button_origin(input);
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = true;

        for (int pass = 0; pass < 2; ++pass)
            for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
                editor::SourceMarker marker = source.markers[marker_index];
                if (marker.class_name != "func_detail")
                    continue;
                if (!is_valid_group(marker.group)) {
                    result.diagnostic = "Trigger Button weighted template has an unsupported visgroup.";
                    return;
                }
                bool is_common = marker.group == "" || marker.group == "common";
                if (is_selected_group(marker.group, single) && is_common == (pass == 0))
                    for (uint solid_index = 0; solid_index < marker.solids.length(); ++solid_index)
                        brush.solids.insertLast(marker.solids[solid_index]);
            }

        array<bool> suppressed(BASE_SURFACE_COUNT, false);
        array<editor::SourceMarker> pickers;
        for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
            editor::SourceMarker marker = source.markers[marker_index];
            if (!is_surface_marker(marker.class_name))
                continue;
            if (!is_valid_group(marker.group)) {
                result.diagnostic = "Trigger Button weighted template has an unsupported marker visgroup.";
                return;
            }
            if (!is_selected_group(marker.group, single))
                continue;
            int tile = tile_index(markers, marker.position);
            if (tile < 0) {
                result.diagnostic = "Trigger Button weighted marker does not match an authored surface tile.";
                return;
            }
            if (marker.class_name == "bee2_template_tilesetter") {
                if (marker.field("skin") != "4") {
                    result.diagnostic = "Trigger Button weighted template requires NODRAW tilesetters.";
                    return;
                }
                suppressed[tile] = true;
                continue;
            }
            string use_pattern = marker.field("use_pattern");
            string remove_brush = marker.field("remove_brush");
            if ((use_pattern != "0" && use_pattern != "1") ||
                (remove_brush != "0" && remove_brush != "2") ||
                marker.field("tex_white") != "" || marker.field("tex_black") != "") {
                result.diagnostic = "Trigger Button weighted template uses unsupported color-picker settings.";
                return;
            }
            uint insertion = pickers.length();
            for (uint previous = 0; previous < pickers.length(); ++previous)
                if (parseInt(marker.field("priority", "0")) >
                    parseInt(pickers[previous].field("priority", "0"))) {
                    insertion = previous;
                    break;
                }
            pickers.insertAt(insertion, marker);
        }

        array<int> patterned, colored;
        array<editor::TextureRequest> color_requests;
        for (uint picker_index = 0; picker_index < pickers.length(); ++picker_index) {
            editor::SourceMarker picker = pickers[picker_index];
            int tile = tile_index(markers, picker.position);
            bool removes = picker.field("remove_brush") == "2";
            if (removes)
                suppressed[tile] = true;
            array<int> faces = picker_faces(picker);
            if (faces.length() == 0) {
                result.diagnostic = "Trigger Button weighted template has an invalid color-picker face list.";
                return;
            }
            if (picker.field("use_pattern") == "1") {
                editor::PatternRequest pattern;
                pattern.position = picker.position - editor::Vector(0, 0, BUTTON_ORIGIN_RISE);
                pattern.normal = editor::Vector(0, 0, 1);
                for (uint face_index = 0; face_index < faces.length(); ++face_index)
                    if (patterned.find(faces[face_index]) < 0) {
                        patterned.insertLast(faces[face_index]);
                        pattern.faces.insertLast(faces[face_index]);
                    }
                if (pattern.faces.length() != 0)
                    brush.patterns.insertLast(pattern);
            } else {
                for (uint face_index = 0; face_index < faces.length(); ++face_index) {
                    int face_id = faces[face_index];
                    if (colored.find(face_id) >= 0)
                        continue;
                    colored.insertLast(face_id);
                    editor::SourceFace face = source_face(source, face_id);
                    string size = source_tile_size(face.material);
                    if (face.identity != face_id || size == "") {
                        result.diagnostic = "Trigger Button color-picker face lacks a selected Normal recipe.";
                        return;
                    }
                    editor::TextureRequest texture;
                    texture.face = face_id;
                    texture.position = input.origin + math::rotate_local(picker.position, input.item.pose) +
                        grid_phase(input);
                    texture.normal = math::rotate_local(editor::Vector(0, 0, 1), input.item.pose);
                    texture.palette = surface_palette(input.surfaces[uint(tile)].white, texture.normal);
                    texture.tile_size = size;
                    texture.upright = false;
                    color_requests.insertLast(texture);
                }
            }
        }
        for (uint index = 0; index < color_requests.length(); ++index)
            if (patterned.find(color_requests[index].face) < 0)
                brush.textures.insertLast(color_requests[index]);

        result.brushes.insertLast(brush);
        for (uint index = 0; index < tiles.length(); ++index) {
            append_surface_claim(result, tiles[index]);
            if (suppressed[index])
                append_seal(result, tiles[index], input.item.pose.forward, input.item.pose.normal);
        }
    }

    void append_pillar(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                       const editor::SourceTemplate &in source) {
        uint surface_offset = BASE_SURFACE_COUNT;
        editor::Vector origin = trigger_button_origin(input);
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = false;
        for (uint solid_index = 0; solid_index < source.solids.length(); ++solid_index) {
            editor::SourceSolid solid = source.solids[solid_index];
            if (is_entity_solid(source, solid.identity))
                continue;
            brush.solids.insertLast(solid.identity);
            uint textured_faces = 0;
            for (uint face_index = 0; face_index < solid.faces.length(); ++face_index) {
                editor::SourceFace face = solid.faces[face_index];
                string material = face.material;
                for (uint character = 0; character < material.length(); ++character)
                    if (material[character] >= 65 && material[character] <= 90)
                        material[character] += 32;
                if (material == "tools/toolsnodraw")
                    continue;
                string size = pillar_tile_size(face.material);
                if (size == "") {
                    result.diagnostic = "Trigger Button pillar source has an unsupported Normal texture material.";
                    return;
                }
                editor::Vector normal = math::rotate_local(face.normal, input.item.pose);
                editor::TextureRequest texture;
                texture.face = face.identity;
                texture.position = origin + math::rotate_local(face.center, input.item.pose) +
                    editor::Vector(input.item.pose.phase_x * TILE_WIDTH,
                                   input.item.pose.phase_y * TILE_WIDTH,
                                   input.item.pose.phase_z * TILE_WIDTH);
                texture.normal = normal;
                texture.palette = input.backing_face_is_portalable ? "white." : "black.";
                texture.palette += normal.z > 0 ? "floor" : normal.z < 0 ? "ceiling" : "wall";
                texture.tile_size = size;
                texture.upright = false;
                brush.textures.insertLast(texture);
                ++textured_faces;
            }
            if (textured_faces == 0) {
                result.diagnostic = "Trigger Button pillar source solid has no classified texture faces.";
                return;
            }
        }
        if (brush.solids.length() == 0) {
            result.diagnostic = "Trigger Button pillar source has no world brush solids.";
            return;
        }

        uint setter_index = 0;
        for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
            editor::SourceMarker marker = source.markers[marker_index];
            if (marker.class_name != "bee2_template_tilesetter")
                continue;
            if (marker.field("skin") != "4" || setter_index + surface_offset >= input.surfaces.length()) {
                result.diagnostic = "Trigger Button pillar tilesetters lack matching surface probes.";
                return;
            }
            editor::Vector local_normal;
            if (!tilesetter_normal(marker, local_normal)) {
                result.diagnostic = "Trigger Button pillar template has an unsupported tilesetter orientation.";
                return;
            }
            editor::Vector center = origin + math::rotate_local(marker.position, input.item.pose);
            editor::Vector normal = math::rotate_local(local_normal, input.item.pose);
            const editor::SurfaceFact surface = input.surfaces[surface_offset + setter_index];
            ++setter_index;
            if (!surface.exists || surface.owners.length() != 0)
                continue;
            SurfaceTile tile;
            tile.center = center;
            tile.minimum = center - editor::Vector(
                normal.x != 0 ? (normal.x > 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH,
                normal.y != 0 ? (normal.y > 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH,
                normal.z != 0 ? (normal.z > 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH);
            tile.maximum = center + editor::Vector(
                normal.x != 0 ? (normal.x < 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH,
                normal.y != 0 ? (normal.y < 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH,
                normal.z != 0 ? (normal.z < 0 ? SURFACE_DEPTH : 0) : HALF_TILE_WIDTH);
            tile.region.minimum = tile.minimum;
            tile.region.maximum = tile.maximum;
            tile.region.axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
            if (normal.x != 0)
                tile.region.minimum.x = tile.region.maximum.x = center.x;
            if (normal.y != 0)
                tile.region.minimum.y = tile.region.maximum.y = center.y;
            if (normal.z != 0)
                tile.region.minimum.z = tile.region.maximum.z = center.z;

            bool duplicate = false;
            for (uint prior = 0; prior < result.cutouts.length(); ++prior)
                if (result.cutouts[prior].minimum == tile.minimum &&
                    result.cutouts[prior].maximum == tile.maximum)
                    duplicate = true;
            if (duplicate)
                continue;
            editor::Vector tangent = input.item.pose.forward.dot(normal) == 0
                ? input.item.pose.forward
                : input.item.pose.normal.cross(input.item.pose.forward);
            append_seal(result, tile, tangent, normal);
        }
        if (setter_index != PILLAR_SURFACE_COUNT) {
            result.diagnostic = "Trigger Button pillar template must declare sixty-four tilesetters.";
            return;
        }
        result.brushes.insertLast(brush);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.overlay_free_sources.insertLast("trigger_button.trigger_button:weighted_trigger_instance");
        if (!has_standard_channels(input)) {
            result.diagnostic = "Trigger Button has no inputs and supports only standard signal outputs.";
            return result;
        }
        if (input.item.subtype != 0 || input.item.properties.length() != 0 ||
            input.item.render_angles != editor::Vector() || input.item.pose.normal != editor::Vector(0, 0, 1)) {
            result.diagnostic = "Trigger Button supports only its unmodified upright floor configuration.";
            return result;
        }
        for (uint index = 0; index < input.item.state.length(); ++index) {
            uint consumed = 0;
            int64 saved_errors = parseInt(input.item.state[index].value, 10, consumed);
            if (input.item.state[index].name != "errors" || consumed != input.item.state[index].value.length() ||
                saved_errors < 0) {
                result.diagnostic = "Trigger Button has no timer, inversion, or custom saved settings.";
                return result;
            }
        }

        editor::SourceTemplate base = find_template(input, "trigger_button.trigger_button:weighted_base_template");
        editor::SourceTemplate pillar = find_template(input, "trigger_button.trigger_button:pillar_template");
        if (base.resource == "" || pillar.resource == "") {
            result.diagnostic = "Trigger Button is missing an authored Clean template.";
            return result;
        }
        if (input.surfaces.length() != TOTAL_SURFACE_COUNT) {
            result.diagnostic = "Trigger Button requires sixteen base and sixty-four pillar surface probes.";
            return result;
        }

        editor::Vector origin = trigger_button_origin(input);
        result.required_resources.insertLast(resource::engine_path("trigger_button.trigger_button:button_runtime_model"));
        result.required_resources.insertLast(resource::engine_path("trigger_button.trigger_button:button_script"));
        append_weighted_base(result, input, base);
        if (result.diagnostic != "")
            return result;
        append_pillar(result, input, pillar);
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (!has_standard_channels(input) || input.item.pose.normal != editor::Vector(0, 0, 1))
            return;
        editor::Vector origin = trigger_button_origin(input);
        InstanceDraft@ button = builder.instance(
            "trigger_button.trigger_button:weighted_trigger_instance", input.target, origin.x, origin.y, origin.z);
        orient(button, input);
        button.output_port("btn", "OnPressed");
        button.output_port("btn", "OnUnPressed");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (!has_standard_channels(input) || input.item.pose.normal != editor::Vector(0, 0, 1))
            return;
        builder.bind_output("CONNECTION_STANDARD", true, input.target, "instance:btn;OnPressed");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "instance:btn;OnUnPressed");
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected) {
                result.diagnostic = "Trigger Button selected Normal recipe cannot resolve an authored face.";
                return result;
            }
            result.materials.insertLast(input.samples[index]);
        }
        return result;
    }
}
