namespace fizzler {
    bool same_patch(const editor::SurfacePatch &in first, const editor::SurfacePatch &in second) {
        return first.minimum == second.minimum && first.maximum == second.maximum && first.normal == second.normal;
    }
    void append_backing(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        // The Clean style places tiles behind the field models.
        for (uint index = 0; index < input.field_spans.length(); ++index) {
            editor::FieldSpan span = input.field_spans[index];
            editor::Vector direction = forward(span), up = math::absolute(span.up);
            editor::Vector width = axis_vector(3 - axis_index(direction) - axis_index(up));
            for (int endpoint = 0; endpoint < 2; ++endpoint) {
                editor::Vector origin = endpoint == 0 ? span.minimum : span.maximum;
                // Quarter-shifted wall planes do not change tangential strip centering.
                bool centered = wrap(origin.dot(width), 64) == 0 && wrap(origin.dot(up), 64) == 0;
                if (wrap(origin.dot(math::absolute(direction)), 32) != 0 ||
                    (!centered && (wrap(origin.dot(width), 32) != 16 || wrap(origin.dot(up), 32) != 0))) {
                    result.diagnostic = "Fizzler backing is not aligned to source quarter-tile samples.";
                    return;
                }
                for (int strip = 0; strip < (centered ? 1 : 4); ++strip) {
                    editor::Vector center = origin + up * (centered ? 0 : -48 + strip * 32);
                    editor::Vector half = width * 16 + up * (centered ? 64 : 16);
                    editor::SurfacePatch patch;
                    patch.minimum = center - half; patch.maximum = center + half;
                    patch.normal = direction * (endpoint == 0 ? 1 : -1);
                    bool found = false;
                    for (uint old = 0; old < result.nodraw_patches.length(); ++old)
                        if (same_patch(result.nodraw_patches[old], patch)) found = true;
                    if (found) continue;
                    result.nodraw_patches.insertLast(patch);
                    editor::SurfaceClaim claim;
                    claim.axis = axis_index(direction); claim.minimum = patch.minimum; claim.maximum = patch.maximum;
                    bool claimed = false;
                    for (uint old = 0; old < result.claims.length(); ++old)
                        if (result.claims[old].axis == claim.axis && result.claims[old].minimum == claim.minimum &&
                            result.claims[old].maximum == claim.maximum) claimed = true;
                    if (!claimed) result.claims.insertLast(claim);
                }
            }

        }
    }
    editor::ExportPlan backing_surfaces(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        append_backing(result, input);
        return result;
    }
    uint collision_contents(const editor::SourceMarker &in marker) {
        const array<string> names = {"solid", "decoration", "grating", "glass", "bridge", "fizzler", "temporary", "antlines", "oob"};
        uint contents = 0;
        for (uint index = 0; index < names.length(); ++index)
            if (marker.field("coll_" + names[index], "0") == "1") contents |= uint(1) << index;
        return contents;
    }
    void append_collisions(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::SourceTemplate source = input.templates[0];
        array<editor::CollisionShape> shapes;
        for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
            editor::SourceMarker marker = source.markers[marker_index];
            bool convex = marker.class_name == "bee2_collision_volume";
            if (!convex && marker.class_name != "bee2_collision_bbox") continue;
            for (uint selected = 0; selected < marker.solids.length(); ++selected)
                for (uint index = 0; index < source.solids.length(); ++index) {
                    editor::SourceSolid solid = source.solids[index];
                    if (solid.identity != marker.solids[selected]) continue;
                    editor::CollisionShape shape;
                    shape.contents = collision_contents(marker); shape.convex = convex;
                    shape.minimum = shape.maximum = solid.faces[0].points[0];
                    for (uint face = 0; face < solid.faces.length(); ++face) {
                        editor::SourceFace side = solid.faces[face];
                        for (uint vertex = 0; vertex < side.points.length(); ++vertex) {
                            editor::Vector point = side.points[vertex];
                            shape.minimum = math::minimum(shape.minimum, point);
                            shape.maximum = math::maximum(shape.maximum, point);
                        }
                        if (convex) {
                            editor::Plane plane;
                            plane.normal = side.normal; plane.distance = side.normal.dot(side.points[0]);
                            shape.planes.insertLast(plane);
                        }
                    }
                    editor::Vector center = (shape.minimum + shape.maximum) * 0.5;
                    for (uint plane = 0; plane < shape.planes.length(); ++plane)
                        if (shape.planes[plane].normal.dot(center) < shape.planes[plane].distance) {
                            shape.planes[plane].normal = shape.planes[plane].normal * -1;
                            shape.planes[plane].distance *= -1;
                        }
                    shapes.insertLast(shape);
                }
        }
        // generate_fizzlers(): reservations only, not a claim about runtime model hulls.
        result.known_collision_reservation_contents = 511;
        for (uint index = 0; index < input.field_spans.length(); ++index)
            for (int endpoint = 0; endpoint < 2; ++endpoint) {
                editor::FieldSpan span = input.field_spans[index];
                editor::CollisionSource contribution;
                contribution.origin = endpoint == 0 ? span.minimum : span.maximum;
                contribution.normal = forward(span) * (endpoint == 0 ? 1 : -1);
                contribution.forward = span.up.cross(contribution.normal);
                contribution.shapes = shapes;
                result.collision_sources.insertLast(contribution);
            }
    }
    double round_even(double value) {
        double lower = floor(value), fraction = value - lower;
        return fraction < 0.5 ? lower : fraction > 0.5 ? lower + 1 : wrap(abs(lower), 2) == 0 ? lower : lower + 1;
    }
    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        if (deadly(input) || !option(input, "blackentiles")) return result;
        // precomp/fizzler.py::_edit_border_tiles: source TILES keys, ties-to-even and selected quarters.
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        for (uint index = 0; index < input.field_spans.length(); ++index) {
            editor::FieldSpan span = input.field_spans[index];
            editor::Vector direction = forward(span), up = math::absolute(span.up);
            editor::Vector width = axis_vector(3 - axis_index(direction) - axis_index(up));
            editor::Vector minimum = span.minimum + phase;
            double width_center = floor(minimum.dot(width) / 128) * 128 + 64;
            double side = round_even(((minimum.dot(width) - width_center + 48) / 32) * 100) / 100;
            array<int> quarters = {int(round_even(side - 0.25)), int(round_even(side + 0.25))};
            minimum = minimum + width * (width_center - minimum.dot(width));
            for (int offset = 64; offset < int(floor(length(span) + 0.5)); offset += 128)
                for (int top = 0; top < 2; ++top)
                    for (int along = 0; along < 4; ++along)
                        for (uint across = 0; across < quarters.length(); ++across) {
                            if (across == 1 && quarters[0] == quarters[1]) continue;
                            editor::FinalTileProbe probe;
                            probe.position = minimum + direction * offset + up * (top == 0 ? 64 : -64) +
                                             math::absolute(direction) * ((along - 1.5) * 32) +
                                             width * ((quarters[across] - 1.5) * 32) - phase;
                            probe.normal = up * (top == 0 ? -1 : 1);
                            result.probes.insertLast(probe);
                        }
        }
        return result;
    }
    bool is_white(const string &in kind) { return kind == "white" || kind == "white_4x4" || kind == "goo_side_white"; }
    bool is_black(const string &in kind) { return kind == "black" || kind == "black_4x4" || kind == "goo_side_black"; }
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        for (uint index = 0; index < input.tiles.length(); ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved) { result.diagnostic = "Fizzler blackening found unresolved tile presence."; return result; }
            if (!tile.has_source_tile_entry) continue;
            if (tile.kind == "nodraw" || tile.kind == "void" || is_black(tile.kind)) continue;
            if (!is_white(tile.kind) || tile.faces.length() == 0) {
                result.diagnostic = "Fizzler blackening requires a recognized editable final tile."; return result;
            }
            for (uint face_index = 0; face_index < tile.faces.length(); ++face_index) {
                editor::FinalTileFace face = tile.faces[face_index];
                if (face.kind != tile.kind || face.axis != axis_index(tile.normal) ||
                    face.sign != int(math::component(tile.normal, face.axis)) ||
                    abs(face.plane - math::component(tile.position, face.axis)) > 0.00001) {
                    result.diagnostic = "Fizzler blackening found conflicting final tile faces."; return result;
                }
                for (int axis = 0; axis < 3; ++axis)
                    if (abs(math::component(face.maximum - face.minimum, axis) - (axis == face.axis ? 0 : 32)) > 0.00001) {
                        result.diagnostic = "Fizzler blackening requires exact final 32-unit quarter faces."; return result;
                    }
                editor::SurfacePatch patch;
                patch.minimum = face.minimum; patch.maximum = face.maximum; patch.normal = tile.normal; patch.color = "black";
                bool duplicate = false;
                for (uint old = 0; old < result.color_patches.length(); ++old)
                    if (same_patch(result.color_patches[old], patch)) duplicate = true;
                if (!duplicate) result.color_patches.insertLast(patch);
            }
        }
        result.resolved_evidence.insertLast(blackening_evidence());
        return result;
    }
}
