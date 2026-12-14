namespace math {
    import editor::Vector frame_angles(const editor::Vector &in forward, const editor::Vector &in normal) from "math";
}

namespace piston {
    void model(editor::ScenePlan &inout result, int index, const editor::Item &in item,
               const editor::Vector &in position, const editor::Vector &in normal, bool include_offset = false) {
        editor::Model draw;
        draw.index = index; draw.has_position = draw.absolute_angles = true;
        draw.position = position + editor::Vector(0.5, 0.5, 0.5) +
                        (include_offset ? item.pose.offset : editor::Vector());
        draw.angles = math::frame_angles(item.pose.forward, normal);
        result.models.insertLast(draw);
    }

    bool selected(const editor::ModelInput &in input, const editor::Item &in item) {
        return item.identity != 0 && (input.selected == item.identity || item.handle_state == 2);
    }

    bool handles_visible(const editor::ModelInput &in input, const editor::Item &in parent,
                         const editor::Item &in first, const editor::Item &in second) {
        return selected(input, parent) || (first.identity != 0 && second.identity != 0 &&
                                         (selected(input, first) || selected(input, second)));
    }

    void guide(editor::ScenePlan &inout result, const editor::Vector &in first,
               const editor::Vector &in last, uint color) {
        editor::Guide draw(first, last, color); draw.width = 4;
        result.guides.insertLast(draw);
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        model(result, 0, input.item, input.item.pose.cell, input.item.pose.normal, true);
        editor::Item first = extent(input.related, 0), second = extent(input.related, 1);
        if (first.identity == 0 || second.identity == 0) return result;
        editor::Vector normal = input.item.pose.normal, forward = input.item.pose.forward;
        editor::Vector side = forward.cross(normal);
        double distance = (first.pose.cell - input.item.pose.cell).dot(normal);
        bool hidden = (input.modes & 16) != 0;
        bool start_up = (second.pose.cell - first.pose.cell).dot(normal) < 0;
        if (!(distance > 0 && hidden)) {
            editor::Vector lower = first.pose.cell;
            if (distance > 0) lower = lower - normal * 0.22;
            if (distance > 1) model(result, 6, input.item, lower, normal);
            model(result, 4, input.item, lower, normal);
            if (!hidden) {
                for (int section = 0; section < 3 && section < distance; ++section) {
                    editor::Vector position = input.item.pose.cell +
                        normal * (section + 1 + 0.3 - section * 0.05);
                    if (section == distance - 1) position = position - normal * (section * 0.25);
                    model(result, section + 1, input.item, position, normal);
                }
                model(result, 5, input.item, second.pose.cell + (start_up ? editor::Vector() : normal), normal);
            }
        }
        if ((input.modes & 8) != 0) {
            bool visible = handles_visible(input, input.item, first, second);
            editor::Vector lateral = start_up ? (forward + side) * 0.25 : editor::Vector();
            editor::Vector center = editor::Vector(0.5, 0.5, 0.5) + input.item.pose.offset + lateral;
            editor::Vector lower = first.pose.cell + center + normal * (start_up ? -0.35 : -0.05);
            editor::Vector upper = second.pose.cell + center + normal * (start_up ? -0.25 : 0.25);
            uint color = visible ? ((input.modes & 4) != 0 ? 0x64ffffff : 0xffffffff) : 0x80ffffff;
            guide(result, lower, upper, color);
            if (!visible) {
                editor::Vector a = (side + forward) * 0.1;
                editor::Vector b = (forward - side) * 0.1;
                guide(result, lower + a, lower - a, color); guide(result, lower + b, lower - b, color);
                guide(result, upper + a, upper - a, color); guide(result, upper + b, upper - b, color);
            }
        }
        return result;
    }

    // The owner's StartUp setting and selection state control both grips.
    editor::ScenePlan extent_scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        editor::Item parent = owner(input.related);
        editor::Item first = extent(input.partner_related, 0), second = extent(input.partner_related, 1);
        if (parent.identity == 0 || !handles_visible(input, parent, first, second)) return result;
        bool start_up = parent.property("StartUp") == "1", upper = input.item.saved("ExtentSlot") == "1";
        editor::Vector normal = input.item.pose.normal, forward = input.item.pose.forward;
        editor::Vector position = input.item.pose.cell;
        if (start_up) position = position + (forward + forward.cross(normal)) * 0.25;
        position = position + normal * (upper ? (start_up ? -0.75 : 0.75) : -0.2);
        model(result, upper ? 1 : 0, input.item, position, upper && start_up ? normal * -1 : normal, true);
        result.models[0].extent = true;
        result.models[0].color = selected(input, input.item) ? 0xffffffff : 0x9bffffff;
        result.models[0].overlay_alpha = (selected(input, input.item) ? 155.0 : 100.0) / 255.0;
        return result;
    }
}
