namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double radians_per_degree() from "math";
}

namespace angled_shape {
    enum ExportConstants {
        ANGLED_TILE_SAMPLE_HALF_SIZE = 16,
        ANGLED_ALL_MAP_COLLISION_CONTENTS = 0x1ff
    }

    string angle(const editor::Item &in item) {
        return item.property("Angle", "60");
    }

    bool is_supported_angle(const string &in value) {
        return value == "60" || value == "45" || value == "30";
    }

    bool supports_overlay_transfer(const editor::Item &in item, bool corner) {
        return corner || angle(item) != "60";
    }

    bool overlays_enabled(const editor::Item &in item, bool corner) {
        return supports_overlay_transfer(item, corner) && item.property("TransferOverlays", "1") != "0";
    }

    string resource_id(const editor::Item &in item, bool corner) {
        return "angled_shape:" + (corner ? "corner_" : "block_") + angle(item) + "_template";
    }

    string template_resource(const editor::ExportInput &in input, bool corner) {
        return resource_id(input.item, corner);
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input, bool corner) {
        editor::ResourceRequests result;
        // Export resource requests are cached per definition, before an item's Angle is available.
        const array<string> angles = {"60", "45", "30"};
        for (uint index = 0; index < angles.length(); ++index)
            result.resources.insertLast("angled_shape:" + (corner ? "corner_" : "block_") +
                                        angles[index] + "_template");
        return result;
    }

    int selected_template(const editor::ExportInput &in input, bool corner) {
        string resource = template_resource(input, corner);
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == resource) return int(index);
        return -1;
    }

    editor::ResourceRequests block_templates(const editor::ItemInput &in input) {
        return templates(input, false);
    }

    editor::ResourceRequests corner_templates(const editor::ItemInput &in input) {
        return templates(input, true);
    }

    editor::Vector component_absolute(const editor::Vector &in value) {
        return editor::Vector(abs(value.x), abs(value.y), abs(value.z));
    }

    double component(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    void set_component(editor::Vector &inout value, int axis, double coordinate) {
        if (axis == 0) value.x = coordinate;
        else if (axis == 1) value.y = coordinate;
        else value.z = coordinate;
    }

    bool parse_integer_vector(const string &in text, editor::Vector &out result) {
        array<int> components;
        uint cursor = 0;
        while (cursor < text.length() && components.length() < 3) {
            while (cursor < text.length() && text[cursor] <= 32) ++cursor;
            if (cursor == text.length()) break;
            uint consumed = 0;
            int value = int(parseInt(text.substr(cursor), 10, consumed));
            if (consumed == 0) return false;
            components.insertLast(value);
            cursor += consumed;
        }
        while (cursor < text.length() && text[cursor] <= 32) ++cursor;
        if (components.length() != 3 || cursor != text.length()) return false;
        result = editor::Vector(components[0], components[1], components[2]);
        return true;
    }

    bool append_face_ids(const string &in text, array<int> &out identities) {
        uint cursor = 0;
        while (cursor < text.length()) {
            while (cursor < text.length() && text[cursor] <= 32) ++cursor;
            if (cursor == text.length()) break;
            uint consumed = 0;
            int identity = int(parseInt(text.substr(cursor), 10, consumed));
            if (consumed == 0 || identity <= 0) return false;
            for (uint index = 0; index < identities.length(); ++index)
                if (identities[index] == identity) return false;
            identities.insertLast(identity);
            cursor += consumed;
        }
        return identities.length() != 0;
    }

    editor::Vector template_marker_normal(const string &in angles, bool &out is_valid) {
        editor::Vector degrees;
        is_valid = parse_integer_vector(angles, degrees) &&
                   degrees.x == round(degrees.x / 90) * 90 &&
                   degrees.y == round(degrees.y / 90) * 90 &&
                   degrees.z == round(degrees.z / 90) * 90;
        if (!is_valid) return editor::Vector();
        double radians_per_degree_factor = math::radians_per_degree();
        double pitch = degrees.x * radians_per_degree_factor, yaw = degrees.y * radians_per_degree_factor,
               roll = degrees.z * radians_per_degree_factor;
        double cp = cos(pitch), sp = sin(pitch), cy = cos(yaw), sy = sin(yaw);
        double cr = cos(roll), sr = sin(roll);
        editor::Vector normal(round(cr * sp * cy + sy * sr),
                             round(cr * sp * sy - cy * sr), round(cp * cr));
        is_valid = abs(normal.x) + abs(normal.y) + abs(normal.z) == 1;
        return normal;
    }

    editor::Vector world_position(const editor::ExportInput &in input, const editor::Vector &in local) {
        return input.origin + math::rotate_local(local, input.item.pose);
    }

    string source_tile_size(const string &in material) {
        if (material == "TILE/WHITE_WALL_TILE003A" || material == "TILE/WHITE_WALL_TILE003H")
            return "1x1";
        if (material == "TILE/WHITE_WALL_TILE003C" || material == "TILE/WHITE_WALL_STATE")
            return "2x2";
        if (material == "TILE/WHITE_WALL_TILE003F")
            return "4x4";
        return "";
    }

    string tile_palette(const editor::ExportInput &in input) {
        bool white = input.item.property("InvertPortalability", "0") == "0";
        editor::Vector normal = input.item.pose.normal;
        return (white ? "white." : "black.") + (normal.z > 0 ? "floor" : normal.z < 0 ? "ceiling" : "wall");
    }

    bool add_template_textures(const editor::ExportInput &in input, const editor::SourceTemplate &in source,
                               editor::TemplateBrush &inout brush) {
        string palette = tile_palette(input);
        editor::Vector support_plane = input.origin - input.item.pose.normal * editor::HALF_CELL;
        for (uint solid_index = 0; solid_index < source.solids.length(); ++solid_index) {
            const editor::SourceSolid solid = source.solids[solid_index];
            for (uint face_index = 0; face_index < solid.faces.length(); ++face_index) {
                const editor::SourceFace face = solid.faces[face_index];
                if (face.material == "TOOLS/TOOLSNODRAW") continue;
                string tile_size = source_tile_size(face.material);
                if (tile_size == "") return false;
                editor::Vector position = world_position(input, face.center);
                position = position - input.item.pose.normal *
                           ((position - support_plane).dot(input.item.pose.normal));
                position = position + editor::Vector(input.item.pose.phase_x * 32,
                                                     input.item.pose.phase_y * 32,
                                                     input.item.pose.phase_z * 32);
                editor::TextureRequest texture;
                texture.face = face.identity;
                texture.position = position;
                texture.normal = input.item.pose.normal;
                texture.palette = palette;
                texture.tile_size = tile_size;
                texture.upright = false;
                brush.textures.insertLast(texture);
            }
        }
        return brush.textures.length() != 0;
    }

    bool overlay_target_faces(const editor::ExportInput &in input, const editor::SourceTemplate &in source,
                              array<editor::FinalOverlayTransferFace> &out faces) {
        array<int> target_ids;
        for (uint index = 0; index < source.markers.length(); ++index) {
            const editor::SourceMarker marker = source.markers[index];
            if (marker.class_name == "bee2_template_conf" &&
                !append_face_ids(marker.field("overlay_faces"), target_ids))
                return false;
        }
        if (target_ids.length() == 0) return false;
        for (uint target_index = 0; target_index < target_ids.length(); ++target_index) {
            bool found = false;
            for (uint solid_index = 0; solid_index < source.solids.length(); ++solid_index) {
                const editor::SourceSolid solid = source.solids[solid_index];
                for (uint face_index = 0; face_index < solid.faces.length(); ++face_index) {
                    const editor::SourceFace face = solid.faces[face_index];
                    if (face.identity != target_ids[target_index]) continue;
                    if (face.material == "TOOLS/TOOLSNODRAW" || face.points.length() != 3 ||
                        face.vertices.length() < 3) return false;
                    editor::FinalOverlayTransferFace target;
                    for (uint point = 0; point < face.points.length(); ++point)
                        target.plane_points.insertLast(world_position(input, face.points[point]));
                    for (uint vertex = 0; vertex < face.vertices.length(); ++vertex)
                        target.vertices.insertLast(world_position(input, face.vertices[vertex]));
                    faces.insertLast(target);
                    found = true;
                }
            }
            if (!found) return false;
        }
        return true;
    }

    editor::FinalOverlaySourceProbe overlay_source_probe(const editor::ExportInput &in input,
                                                         const array<editor::FinalOverlayTransferFace> &in faces) {
        editor::FinalOverlaySourceProbe probe;
        editor::Vector center = input.origin - input.item.pose.normal * editor::HALF_CELL;
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32,
                             input.item.pose.phase_z * 32);
        center = center + phase;
        editor::Vector extent = (editor::Vector(1.0, 1.0, 1.0) -
                                 component_absolute(input.item.pose.normal)) * editor::HALF_CELL;
        probe.minimum = center - extent;
        probe.maximum = center + extent;
        probe.normal = input.item.pose.normal;
        probe.transfer_target_faces = faces;
        return probe;
    }

    editor::Vector marker_normal(const editor::SourceMarker &in marker, bool &out is_valid) {
        return template_marker_normal(marker.field("angles", "0 0 0"), is_valid);
    }

    bool append_markers(const editor::ExportInput &in input, const editor::SourceTemplate &in source,
                        editor::ExportPlan &inout result) {
        bool has_tile_marker = false;
        for (uint index = 0; index < source.markers.length(); ++index) {
            const editor::SourceMarker marker = source.markers[index];
            bool is_tile_setter = marker.class_name == "bee2_template_tilesetter";
            bool is_barrier_clear = marker.class_name == "bee2_template_barrier_voxel_clear";
            bool is_barrier_setter = marker.class_name == "bee2_template_barriersetter";
            if (!is_tile_setter && !is_barrier_clear && !is_barrier_setter) continue;
            if (marker.group != "") return false;
            editor::AuthoredSpatialMarker output;
            output.position = world_position(input, marker.position);
            if (is_tile_setter) {
                if (marker.field("skin") != "4" ||
                    (marker.field("force") != "" && marker.field("force") != "0")) return false;
                bool valid_normal;
                editor::Vector normal = marker_normal(marker, valid_normal);
                if (!valid_normal) return false;
                output.kind = marker.class_name;
                output.normal = math::rotate_local(normal, input.item.pose);
                has_tile_marker = true;
                editor::Vector minimum = output.position - editor::Vector(ANGLED_TILE_SAMPLE_HALF_SIZE,
                                                                          ANGLED_TILE_SAMPLE_HALF_SIZE,
                                                                          ANGLED_TILE_SAMPLE_HALF_SIZE);
                editor::Vector maximum = output.position + editor::Vector(ANGLED_TILE_SAMPLE_HALF_SIZE,
                                                                          ANGLED_TILE_SAMPLE_HALF_SIZE,
                                                                          ANGLED_TILE_SAMPLE_HALF_SIZE);
                for (int axis = 0; axis < 3; ++axis)
                    if (component(output.normal, axis) != 0) {
                        set_component(minimum, axis, component(output.position, axis));
                        set_component(maximum, axis, component(output.position, axis));
                    }
                editor::SurfacePatch patch;
                patch.minimum = minimum;
                patch.maximum = maximum;
                patch.normal = output.normal;
                result.nodraw_patches.insertLast(patch);
                continue;
            } else if (is_barrier_clear) {
                output.kind = marker.class_name;
            } else if (is_barrier_setter) {
                if (marker.field("barrierid") != "") return false;
                bool valid_normal;
                editor::Vector normal = marker_normal(marker, valid_normal);
                if (!valid_normal) return false;
                output.kind = marker.class_name;
                output.normal = math::rotate_local(normal, input.item.pose);
            }
            result.authored_spatial_markers.insertLast(output);
        }
        return has_tile_marker;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input, bool corner) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_reservation_contents = ANGLED_ALL_MAP_COLLISION_CONTENTS;
        if (!is_supported_angle(angle(input.item))) {
            result.diagnostic = "Angled shape requires an Angle of 60, 45, or 30 degrees.";
            return result;
        }
        if (input.item.property("InvertPortalability", "0") != "0" &&
            input.item.property("InvertPortalability") != "1") {
            result.diagnostic = "Angled shape InvertPortalability must be 0 or 1.";
            return result;
        }
        if (input.item.property("TransferOverlays", "1") != "0" &&
            input.item.property("TransferOverlays") != "1") {
            result.diagnostic = "Angled shape TransferOverlays must be 0 or 1.";
            return result;
        }
        if (input.item.render_angles != editor::Vector()) {
            result.diagnostic = "Angled shape does not support render-angle overrides.";
            return result;
        }
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) {
            result.diagnostic = "Angled shape has no signal ports.";
            return result;
        }
        int template_index = selected_template(input, corner);
        if (template_index < 0) {
            result.diagnostic = "Angled shape authored template is missing or does not match its selected angle.";
            return result;
        }

        const editor::SourceTemplate source = input.templates[template_index];
        if (overlays_enabled(input.item, corner)) {
            array<editor::FinalOverlayTransferFace> target_faces;
            if (!overlay_target_faces(input, source, target_faces)) {
                result.diagnostic = "Angled shape template overlay_faces must reference authored visible faces.";
                return result;
            }
        }
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        for (uint index = 0; index < source.solids.length(); ++index)
            brush.solids.insertLast(source.solids[index].identity);
        if (brush.solids.length() == 0 || !add_template_textures(input, source, brush)) {
            result.diagnostic = "Angled shape template has missing solids or unsupported authored tile materials.";
            return result;
        }
        result.brushes.insertLast(brush);

        int normal_axis = input.item.pose.normal.x != 0 ? 0 :
                         input.item.pose.normal.y != 0 ? 1 : 2;
        editor::Vector center = input.origin - input.item.pose.normal * editor::HALF_CELL;
        editor::Vector extent = (editor::Vector(1.0, 1.0, 1.0) -
                                 component_absolute(input.item.pose.normal)) * editor::HALF_CELL;
        editor::SurfaceClaim claim;
        claim.axis = normal_axis;
        claim.minimum = center - extent;
        claim.maximum = center + extent;
        result.claims.insertLast(claim);

        if (!append_markers(input, source, result)) {
            result.diagnostic = "Angled shape template has unsupported markers or no tile-setter markers.";
            return result;
        }
        return result;
    }

    editor::ExportPlan block_export_plan(const editor::ExportInput &in input) {
        return export_plan(input, false);
    }

    editor::ExportPlan corner_export_plan(const editor::ExportInput &in input) {
        return export_plan(input, true);
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {}

    editor::FinalTileQueries export_tile_queries(const editor::ExportInput &in input, bool corner) {
        editor::FinalTileQueries result;
        result.overlays_enabled = overlays_enabled(input.item, corner);
        int template_index = selected_template(input, corner);
        if (!result.overlays_enabled || !is_supported_angle(angle(input.item)) || template_index < 0)
            return result;
        array<editor::FinalOverlayTransferFace> target_faces;
        if (!overlay_target_faces(input, input.templates[template_index], target_faces)) return result;
        result.overlay_source_probes.insertLast(overlay_source_probe(input, target_faces));
        return result;
    }

    editor::FinalTileQueries block_tile_queries(const editor::ExportInput &in input) {
        return export_tile_queries(input, false);
    }

    editor::FinalTileQueries corner_tile_queries(const editor::ExportInput &in input) {
        return export_tile_queries(input, true);
    }

    editor::FinalTileEdits finish_overlay_queries(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (!input.overlays_enabled) return result;
        if (input.overlay_source_results.length() != 1) {
            result.diagnostic = "Angled shape overlay transfer requires one complete source-face query.";
            return result;
        }
        const editor::FinalOverlaySourceResult sources = input.overlay_source_results[0];
        if (!sources.is_complete) {
            result.diagnostic = "Angled shape overlay transfer cannot resolve every existing overlay source plan.";
            return result;
        }
        for (uint index = 0; index < sources.sources.length(); ++index) {
            editor::FinalOverlayTransfer transfer;
            transfer.source_probe_index = 0;
            transfer.source_index = index;
            transfer.transfer_probe_target_faces = true;
            result.overlay_transfers.insertLast(transfer);
        }
        return result;
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected) {
                result.diagnostic = "Angled shape cannot resolve the selected Normal tile on its mounting face.";
                return result;
            }
            result.materials.insertLast(input.samples[index]);
        }
        return result;
    }
}
