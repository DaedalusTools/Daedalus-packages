namespace math {
    import editor::Vector frame_angles(const editor::Vector &in forward, const editor::Vector &in normal) from "math";
}

namespace rail {
    void model(editor::ScenePlan &inout result, int index, const editor::Vector &in position,
               const editor::Vector &in forward, const editor::Vector &in normal) {
        editor::Model draw;
        draw.index = index; draw.has_position = draw.absolute_angles = true;
        draw.position = position + editor::Vector(0.5, 0.5, 0.5);
        draw.angles = math::frame_angles(forward, normal);
        result.models.insertLast(draw);
    }

    bool selected(const editor::ModelInput &in input, const editor::Item &in item) {
        return item.identity != 0 && (input.selected == item.identity || item.handle_state == 2);
    }

    bool handles_visible(const editor::ModelInput &in input, const editor::Item &in parent,
                         const array<editor::Item> &in children) {
        if (selected(input, parent)) return true;
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(children, slot);
            if (child.identity == 0 || child.saved("byte10", "0") != "0") return false;
        }
        for (uint index = 0; index < children.length(); ++index)
            if (selected(input, children[index])) return true;
        return false;
    }

    editor::Vector first_displacement(const editor::Item &in parent, const array<editor::Item> &in children) {
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(children, slot);
            if (child.identity == 0 || child.saved("byte10", "0") != "0") return editor::Vector();
        }
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(children, slot);
            editor::Vector delta = child.pose.cell - parent.pose.cell;
            if (delta != editor::Vector()) return delta * (1.0 / (abs(delta.x) + abs(delta.y) + abs(delta.z)));
        }
        return editor::Vector();
    }

    array<editor::Vector> track_cells(const editor::Item &in parent, const array<editor::Item> &in children) {
        array<editor::Vector> cells;
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(children, slot);
            if (child.identity == 0 || child.saved("byte10", "0") != "0") return cells;
        }
        cells.insertLast(parent.pose.cell);
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(children, slot);
            editor::Vector direction = child.pose.forward, delta = child.pose.cell - parent.pose.cell;
            int distance = int(delta.dot(direction));
            if (distance < 0 || delta != direction * distance) continue;
            for (int step = distance; step > 0; --step)
                cells.insertLast(parent.pose.cell + direction * step);
        }
        return cells;
    }

    editor::SceneQueries scene_queries(const editor::ModelInput &in input) {
        editor::SceneQueries result;
        if (input.item.child == "platform" && (input.modes & 16) == 0) {
            array<editor::Vector> cells = track_cells(input.item, input.related);
            for (uint index = 0; index < cells.length(); ++index) {
                editor::TerrainCellQuery query; query.cell = cells[index]; query.unphased = true;
                result.terrain_cells.insertLast(query);
            }
        } else if (input.item.child == "extent" && input.partner.identity != 0 &&
                   input.item.pose.cell == input.partner.pose.cell) {
            editor::TerrainCellQuery query; query.cell = input.item.pose.cell + input.item.pose.forward;
            result.terrain_cells.insertLast(query);
        }
        return result;
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        model(result, 0, input.item.pose.cell + input.item.pose.offset, input.item.pose.forward, input.item.pose.normal);
        if ((input.modes & 16) != 0) return result;
        editor::Vector displacement = first_displacement(input.item, input.related);
        editor::Item first = extent(input.related, 0);
        editor::Vector forward = displacement == editor::Vector() ?
                                 (first.identity == 0 ? input.item.pose.forward : first.pose.forward) :
                                 displacement.cross(input.item.pose.normal);
        if (forward.x + forward.y + forward.z < 0) forward = forward * -1;
        array<editor::Vector> cells = track_cells(input.item, input.related);
        for (uint index = 0; index < cells.length(); ++index) {
            bool occupied = index < input.terrain_facts.length() && input.terrain_facts[index].occupied;
            model(result, occupied ? 2 : 1, cells[index] + (index == 0 ? input.item.pose.offset : editor::Vector()),
                  forward, input.item.pose.normal);
        }
        return result;
    }

    editor::ScenePlan extent_scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        editor::Item parent = owner(input.related);
        if ((input.modes & 32) == 0 || parent.identity == 0 ||
            !handles_visible(input, parent, input.partner_related)) return result;
        editor::Vector direction = first_displacement(parent, input.partner_related);
        double alignment = direction.dot(input.item.pose.forward);
        if (direction != editor::Vector() && (alignment == 0 ||
            (alignment < 0 && parent.property("Oscillate") == "0"))) return result;
        bool coincident = input.item.pose.cell == parent.pose.cell;
        if (coincident && input.terrain_facts.length() != 0 && input.terrain_facts[0].solid) return result;
        editor::Vector position = input.item.pose.cell + input.item.pose.offset +
                                  input.item.pose.forward * (coincident ? 0 : -0.5);
        model(result, 0, position, input.item.pose.forward * -1, input.item.pose.normal);
        result.models[0].extent = true;
        result.models[0].color = selected(input, input.item) ? 0xffffffff : 0x9bffffff;
        result.models[0].overlay_alpha = (selected(input, input.item) ? 155.0 : 100.0) / 255.0;
        return result;
    }
}
