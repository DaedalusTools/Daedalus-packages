namespace laser_receiver {
    string surface_evidence() {
        return "Laser receiver requires selected body material/tile replacement and embedded mount surface reconciliation.";
    }

    bool body_material(const string &in material) {
        return material == "TOOLS/TOOLSBLACK" || material == "TOOLS/TOOLSBLACK_NOPORTAL_NOFOG";
    }

    editor::Vector phase(const editor::ExportInput &in input) {
        return editor::Vector(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
    }

    void add_body_textures(editor::TemplateBrush &inout brush, const editor::SourceTemplate &in body,
                            const editor::ExportInput &in input) {
        for (uint solid = 0; solid < body.solids.length(); ++solid) {
            if (brush.solids.find(body.solids[solid].identity) < 0)
                continue;
            for (uint side = 0; side < body.solids[solid].faces.length(); ++side) {
                editor::SourceFace face = body.solids[solid].faces[side];
                if (!body_material(face.material))
                    continue;
                editor::TextureRequest texture;
                texture.face = face.identity;
                texture.position = input.origin + math::rotate_local(face.plane_center, input.item.pose) + phase(input);
                texture.normal = math::rotate_local(face.normal * -1, input.item.pose);
                texture.palette = "black." + (texture.normal.z > 0 ? "floor" : texture.normal.z < 0 ? "ceiling" : "wall");
                texture.tile_size = "4x4";
                texture.upright = false;
                texture.preserve_recipe = true;
                brush.textures.insertLast(texture);
            }
        }
    }

    class MountSurface { editor::Vector position, normal; }

    MountSurface mount_surface(const editor::SourceTemplate &in body) {
        editor::Vector low(1e30, 1e30, 1e30), high(-1e30, -1e30, -1e30);
        for (uint solid = 0; solid < body.solids.length(); ++solid) {
            bool shell = false;
            if (entity_solid(body, body.solids[solid].identity))
                continue;
            for (uint face = 0; face < body.solids[solid].faces.length(); ++face)
                shell = shell || body_material(body.solids[solid].faces[face].material);
            if (!shell)
                continue;
            for (uint vertex = 0; vertex < body.solids[solid].vertices.length(); ++vertex) {
                low = math::minimum(low, body.solids[solid].vertices[vertex]);
                high = math::maximum(high, body.solids[solid].vertices[vertex]);
            }
        }
        MountSurface result;
        editor::Vector extent = high - low;
        if (extent.x <= 0 || extent.y <= 0 || extent.z <= 0)
            return result;
        result.position = (low + high) * 0.5;
        if (extent.x < extent.y && extent.x < extent.z) {
            result.position.x = high.x;
            result.normal.x = 1;
        } else if (extent.y < extent.x && extent.y < extent.z) {
            result.position.y = high.y;
            result.normal.y = 1;
        } else if (extent.z < extent.x && extent.z < extent.y) {
            result.position.z = high.z;
            result.normal.z = 1;
        }
        return result;
    }

    editor::SurfaceQueries surface_queries(const editor::ExportInput &in input) {
        editor::SurfaceQueries result;
        MountSurface mount = mount_surface(source(input, body_resource(input)));
        if (mount.normal == editor::Vector())
            return result;
        editor::Vector center = input.origin + math::rotate_local(mount.position, input.item.pose) + phase(input);
        editor::Vector normal = math::rotate_local(mount.normal, input.item.pose);
        editor::Vector across = laser::lateral(input.item.pose.forward, normal);
        // Check backing cells before this item's embedded surface.
        for (int u = -16; u <= 16; u += 32)
            for (int v = -16; v <= 16; v += 32) {
                editor::FinalTileProbe probe;
                probe.position = center + input.item.pose.forward * u + across * v;
                probe.normal = normal;
                result.source_tiles.insertLast(probe);
            }
        return result;
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        if (!input.source_layout_complete)
            result.diagnostic = "Laser receiver mount requires a complete selected source texture layout.";
        else if (input.source_tiles.length() != 4)
            result.diagnostic = "Laser receiver mount requires four source tile samples.";
        if (result.diagnostic.length() != 0)
            return result;
        for (uint index = 0; index < input.source_tiles.length(); ++index) {
            array<string> kinds = input.source_tiles[index].kinds;
            if (kinds.length() != 1 ||
                (kinds[0] != "white" && kinds[0] != "black" && kinds[0] != "white_4x4" && kinds[0] != "black_4x4"))
                result.diagnostic = "Laser receiver mount requires one complete, unconflicted source tile per quarter.";
        }
        if (input.samples.length() == 0)
            result.diagnostic = "Laser receiver requires selected body material faces.";
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected)
                result.diagnostic = "Laser receiver selected Normal face material is unresolved.";
            result.materials.insertLast(input.samples[index]);
        }
        if (result.diagnostic.length() == 0)
            result.resolved_evidence.insertLast(surface_evidence());
        return result;
    }
}
