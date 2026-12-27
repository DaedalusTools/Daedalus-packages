namespace math {
    import editor::Vector frame_angles(const editor::Vector &in forward, const editor::Vector &in normal) from "math";
    import double pi() from "math";
    import double radians_per_degree() from "math";
}

namespace observation {
    class PresentationInput {
        editor::Item item;
        array<editor::Item> related;
        array<editor::TerrainCellFact> terrain_facts;
        uint variation_seed = 0, selected = 0;
        // Request the renderer's owner hover highlight, not just terrain hover.
        bool is_hovered = false, is_palette_placement = false;
        array<string> disabled_scene_details;
        int64 logical_cell_x = 0, logical_cell_y = 0, logical_cell_z = 0;
    }

    class SceneQueryInput {
        editor::Item item;
        bool is_palette_placement = false;
    }

    editor::SceneQueries scene_queries(const SceneQueryInput &in input) {
        editor::SceneQueries result;
        if (input.is_palette_placement) return result;
        result.terrain_cells = terrain_queries(input.item).cells;
        return result;
    }

    editor::Vector point(const editor::Vector &in center, const editor::Vector &in side,
                         const editor::Vector &in normal, double horizontal, double depth, double height) {
        return center + side * horizontal - normal * depth + editor::Vector(0, 0, height);
    }

    uint layout_hash(const PresentationInput &in input, int64 cell_x, int64 cell_y, int64 cell_z) {
        uint value = input.variation_seed ^ uint(cell_x) * 0x9e3779b9;
        value ^= uint(cell_y) * 0x85ebca6b;
        value ^= uint(cell_z) * 0xc2b2ae35;
        value ^= uint(int(input.item.pose.normal.x) + 2 * int(input.item.pose.normal.y)) * 0x165667b1;
        value ^= value >> 16;
        value *= 0x7feb352d;
        value ^= value >> 15;
        return value;
    }

    void window_section(editor::ScenePlan &inout result, const editor::Vector &in center,
                        const editor::Vector &in side, const editor::Vector &in normal,
                        double first, double last, bool is_first, bool is_last) {
        bool full = last - first > 0.5 + 0.001;
        editor::Vector angles = math::frame_angles(normal, editor::Vector(0, 0, 1));
        double middle = (first + last) * 0.5;
        editor::Model glazing;
        if (full)
            glazing.index = is_first ? (is_last ? 15 : 13) : (is_last ? 14 : 11);
        else
            glazing.index = is_first && is_last ? 16 : 12;
        glazing.has_position = glazing.absolute_angles = true;
        glazing.highlight = false;
        glazing.position = point(center, side, normal, middle, 0, -0.5);
        glazing.angles = angles;
        result.models.insertLast(glazing);
        editor::Model glass;
        glass.index = full ? 6 : 7;
        glass.has_position = glass.absolute_angles = true;
        glass.highlight = false;
        glass.position = point(center, side, normal, middle, 3.0 / 128.0, 0);
        glass.angles = angles;
        result.models.insertLast(glass);
    }

    void frame_rib(editor::ScenePlan &inout result, const editor::Vector &in position,
                   const editor::Vector &in normal, const editor::Vector &in inward) {
        editor::Model rib;
        rib.index = 17;
        rib.has_position = rib.absolute_angles = true;
        rib.highlight = false;
        rib.position = position;
        rib.angles = math::frame_angles(normal, inward);
        result.models.insertLast(rib);
    }

    void frame_ribs(editor::ScenePlan &inout result, const editor::Vector &in center,
                    const editor::Vector &in side, const editor::Vector &in normal, const Span &in span) {
        editor::Vector up(0, 0, 1);
        int first = span.first;
        while (first < span.last) {
            bool full = span.last - first >= 2;
            if (full) {
                editor::Model ribs;
                ribs.index = 4;
                ribs.has_position = ribs.absolute_angles = true;
                ribs.highlight = false;
                ribs.position = point(center, side, normal, first * 0.5 + 0.5, 0, -0.5);
                ribs.angles = math::frame_angles(normal, up);
                result.models.insertLast(ribs);
            } else {
                double horizontal = first * 0.5 + 0.25;
                frame_rib(result, point(center, side, normal, horizontal, 0, -0.5), normal, up);
                frame_rib(result, point(center, side, normal, horizontal, 0, 0.5), normal, up * -1);
            }
            first += full ? 2 : 1;
        }
        // The omitted first jamb rib at 32u would intersect the crossbeam.
        for (int index = 1; index < 4; ++index) {
            double height = -0.5 + 0.25 + index / 6.0;
            frame_rib(result, point(center, side, normal, span.first * 0.5, 0, height), normal, side);
            frame_rib(result, point(center, side, normal, span.last * 0.5, 0, height), normal, side * -1);
        }
    }

    void outer_frame(editor::ScenePlan &inout result, const editor::Vector &in center,
                     const editor::Vector &in side, const editor::Vector &in normal, const Span &in span) {
        double first = span.first * 0.5 + 0.25, last = span.last * 0.5 - 0.25;
        while (first < last) {
            double length = last - first >= 1 ? 1 : 0.5;
            editor::Model rail;
            rail.index = length == 1 ? 8 : 9;
            rail.has_position = rail.absolute_angles = true;
            rail.highlight = false;
            rail.position = point(center, side, normal, first + length * 0.5, 0, -0.5);
            rail.angles = math::frame_angles(normal, editor::Vector(0, 0, 1));
            result.models.insertLast(rail);
            first += length;
        }
        editor::Model left, right;
        left.index = right.index = 10;
        left.has_position = left.absolute_angles = right.has_position = right.absolute_angles = true;
        left.highlight = right.highlight = false;
        left.position = point(center, side, normal, span.first * 0.5, 0, -0.5);
        right.position = point(center, side, normal, span.last * 0.5, 0, 0.5);
        left.angles = math::frame_angles(normal, editor::Vector(0, 0, 1));
        right.angles = math::frame_angles(normal, editor::Vector(0, 0, -1));
        result.models.insertLast(left);
        result.models.insertLast(right);
        frame_ribs(result, center, side, normal, span);
    }

    void frame_outline(editor::ScenePlan &inout result, const editor::Vector &in center, const editor::Vector &in side,
                       const editor::Vector &in normal, const Span &in span) {
        double depth = 0;
        double first_edge = span.first * 0.5;
        double last_edge = span.last * 0.5;
        double border = 6.0 / 128.0;
        result.glow_mask = {
            point(center, side, normal, first_edge, depth, -0.5),
            point(center, side, normal, last_edge, depth, -0.5),
            point(center, side, normal, last_edge, depth, 0.5),
            point(center, side, normal, first_edge, depth, 0.5),
            point(center, side, normal, first_edge + border, depth, -0.5 + border),
            point(center, side, normal, last_edge - border, depth, -0.5 + border),
            point(center, side, normal, last_edge - border, depth, 0.5 - border),
            point(center, side, normal, first_edge + border, depth, 0.5 - border)
        };
    }

    void window(editor::ScenePlan &inout result, const editor::Vector &in center,
                const editor::Vector &in side, const editor::Vector &in normal, const Span &in span) {
        int first = span.first;
        while (first < span.last) {
            int sections = span.last - first < 2 ? span.last - first : 2;
            window_section(result, center, side, normal, first * 0.5, (first + sections) * 0.5,
                           first == span.first, first + sections == span.last);
            first += sections;
        }
        outer_frame(result, center, side, normal, span);
    }

    uint shaded_room_color(uint color, int edges) {
        double brightness = edges == 0 ? 1.0 : edges == 1 ? 0.86 : 0.74;
        uint red = uint(double((color >> 16) & 255) * brightness);
        uint green = uint(double((color >> 8) & 255) * brightness);
        uint blue = uint(double(color & 255) * brightness);
        return 0xff000000 | (red << 16) | (green << 8) | blue;
    }

    void shaded_room_surface(editor::ScenePlan &inout result, const editor::Vector &in a,
                             const editor::Vector &in b, const editor::Vector &in d,
                             double width, double height, uint color) {
        double horizontal = 0.125 / width, vertical = 0.125 / height;
        array<double> x = {0, horizontal, 1 - horizontal, 1};
        array<double> y = {0, vertical, 1 - vertical, 1};
        for (int column = 0; column < 3; ++column) {
            for (int row = 0; row < 3; ++row) {
                editor::SceneQuad surface;
                surface.vertices = {a + (b - a) * x[column] + (d - a) * y[row],
                                    a + (b - a) * x[column + 1] + (d - a) * y[row],
                                    a + (b - a) * x[column + 1] + (d - a) * y[row + 1],
                                    a + (b - a) * x[column] + (d - a) * y[row + 1]};
                int left = column == 0 ? 1 : 0, right = column == 2 ? 1 : 0;
                int bottom = row == 0 ? 1 : 0, top = row == 2 ? 1 : 0;
                surface.colors = {shaded_room_color(color, left + bottom), shaded_room_color(color, right + bottom),
                                  shaded_room_color(color, right + top), shaded_room_color(color, left + top)};
                surface.depth_write = surface.portal_clipped = true;
                result.quads.insertLast(surface);
            }
        }
    }

    uint room_wall_footing_color() { return 0xff888a87; }

    void room_wall_footing(editor::ScenePlan &inout result, const editor::Vector &in first,
                           const editor::Vector &in last, const editor::Vector &in inward) {
        editor::Vector offset = inward * (0.25 / 128);
        editor::Vector height(0, 0, 4.0 / 128);
        editor::SceneQuad footing;
        footing.vertices = {first + offset, last + offset, last + offset + height, first + offset + height};
        uint color = room_wall_footing_color();
        footing.colors = {color, color, color, color};
        footing.depth_write = footing.portal_clipped = true;
        result.quads.insertLast(footing);
    }

    void room_shell(editor::ScenePlan &inout result, const editor::Vector &in center,
                    const editor::Vector &in side, const editor::Vector &in normal,
                    const Span &in span) {
        double left = span.first * 0.5, right = span.last * 0.5;
        double front = 0.125, back = 2.0;
        editor::Vector front_left_bottom = point(center, side, normal, left, front, -0.5);
        editor::Vector front_right_bottom = point(center, side, normal, right, front, -0.5);
        editor::Vector front_left_top = point(center, side, normal, left, front, 0.5);
        editor::Vector front_right_top = point(center, side, normal, right, front, 0.5);
        editor::Vector back_left_bottom = point(center, side, normal, left, back, -0.5);
        editor::Vector back_right_bottom = point(center, side, normal, right, back, -0.5);
        editor::Vector back_left_top = point(center, side, normal, left, back, 0.5);
        editor::Vector back_right_top = point(center, side, normal, right, back, 0.5);
        shaded_room_surface(result, back_left_bottom, back_right_bottom, back_left_top, right - left, 1, 0xffd5d4ce);
        shaded_room_surface(result, front_left_bottom, back_left_bottom, front_left_top, back - front, 1, 0xffc7c7c2);
        shaded_room_surface(result, back_right_bottom, front_right_bottom, back_right_top, back - front, 1, 0xffc7c7c2);
        shaded_room_surface(result, back_left_top, back_right_top, front_left_top, right - left, back - front, 0xffd0d0ca);
        editor::SceneQuad floor;
        floor.vertices = {front_left_bottom, front_right_bottom, back_right_bottom, back_left_bottom};
        floor.colors = {0xff878f83, 0xff5e6459, 0xffffffff, 0xffffffff};
        floor.texture_coordinates = {editor::Vector(0, 0, 0), editor::Vector((right - left) * 4, 0, 0),
                                     editor::Vector((right - left) * 4, (back - front) * 4, 0),
                                     editor::Vector(0, (back - front) * 4, 0)};
        floor.depth_write = floor.portal_clipped = floor.checkerboard = true;
        result.quads.insertLast(floor);
        room_wall_footing(result, back_left_bottom, back_right_bottom, normal);
        room_wall_footing(result, front_left_bottom, back_left_bottom, side);
        room_wall_footing(result, back_right_bottom, front_right_bottom, side * -1);
    }

    class DoorObstruction {
        double first = 0, last = 0;
        DoorObstruction() {}
        DoorObstruction(double first, double last) { this.first = first; this.last = last; }
    }

    void room_door_panel(editor::ScenePlan &inout result, const editor::Vector &in center,
                         const editor::Vector &in side, const editor::Vector &in normal,
                         double first, double last, double bottom, double top, double depth, uint color) {
        editor::SceneQuad panel;
        panel.vertices = {point(center, side, normal, first / 128, depth / 128, bottom / 128 - .5),
                          point(center, side, normal, last / 128, depth / 128, bottom / 128 - .5),
                          point(center, side, normal, last / 128, depth / 128, top / 128 - .5),
                          point(center, side, normal, first / 128, depth / 128, top / 128 - .5)};
        panel.colors = {color, color, color, color};
        panel.depth_write = panel.portal_clipped = true;
        result.quads.insertLast(panel);
    }

    void room_door_knob(editor::ScenePlan &inout result, const editor::Vector &in center,
                        const editor::Vector &in side, const editor::Vector &in normal, double horizontal) {
        double radius = 2, height = 44.5, depth = 255;
        double pi = math::pi();
        uint color = 0xff686a69;
        for (int segment = 0; segment < 8; ++segment) {
            double angle = segment * (pi / 4);
            editor::SceneQuad part;
            part.vertices.insertLast(point(center, side, normal, horizontal / 128, depth / 128, height / 128 - .5));
            for (int corner = 0; corner < 3; ++corner) {
                double direction = angle + corner * (pi / 8);
                part.vertices.insertLast(point(center, side, normal, (horizontal + radius * cos(direction)) / 128,
                                               depth / 128, (height + radius * sin(direction)) / 128 - .5));
            }
            part.colors = {color, color, color, color};
            part.depth_write = part.portal_clipped = true;
            result.quads.insertLast(part);
        }
    }

    void room_door(editor::ScenePlan &inout result, uint first_furnishing, const PresentationInput &in input,
                   const editor::Vector &in center, const editor::Vector &in side, const editor::Vector &in normal,
                   const Span &in span) {
        double door_width = 48;
        double left = span.first * 64.0 + 8, right = span.last * 64.0 - 8;
        if (right - left < door_width) return;
        array<DoorObstruction> obstructions;
        for (uint index = first_furnishing; index < result.models.length(); ++index) {
            editor::Model model = result.models[index];
            FurnishingBounds bounds = furnishing_bounds(model.index);
            double radians = model.angles.y * math::radians_per_degree();
            editor::Vector x_axis(cos(radians), sin(radians), 0);
            editor::Vector y_axis(-sin(radians), cos(radians), 0);
            double x_side = x_axis.dot(side), y_side = y_axis.dot(side);
            double x_depth = -x_axis.dot(normal), y_depth = -y_axis.dot(normal);
            double horizontal = (model.position - center).dot(side) * 128;
            double depth = -(model.position - center).dot(normal) * 128;
            double min_side = horizontal, max_side = horizontal, min_depth = depth, max_depth = depth;
            array<double> xs = {bounds.min_x, bounds.max_x};
            array<double> ys = {bounds.min_y, bounds.max_y};
            for (uint x = 0; x < 2; ++x) {
                for (uint y = 0; y < 2; ++y) {
                    double h = horizontal + xs[x] * x_side + ys[y] * y_side;
                    double d = depth + xs[x] * x_depth + ys[y] * y_depth;
                    if (x == 0 && y == 0) { min_side = max_side = h; min_depth = max_depth = d; }
                    if (h < min_side) min_side = h;
                    if (h > max_side) max_side = h;
                    if (d < min_depth) min_depth = d;
                    if (d > max_depth) max_depth = d;
                }
            }
            if (min_depth < 256 && max_depth > 192)
                obstructions.insertLast(DoorObstruction(min_side, max_side));
        }
        bool from_left = (layout_hash(input, input.logical_cell_x, input.logical_cell_y, input.logical_cell_z) & 1) == 0;
        double first = from_left ? left : right - door_width;
        bool found = false;
        for (uint attempt = 0; attempt <= obstructions.length(); ++attempt) {
            if (first < left || first + door_width > right) break;
            double next = first;
            for (uint index = 0; index < obstructions.length(); ++index) {
                DoorObstruction obstruction = obstructions[index];
                if (obstruction.first >= first + door_width || obstruction.last <= first) continue;
                if (from_left && obstruction.last > next) next = obstruction.last;
                if (!from_left && obstruction.first - door_width < next) next = obstruction.first - door_width;
            }
            if (next == first) { found = true; break; }
            first = next;
        }
        if (!found) return;
        room_door_panel(result, center, side, normal, first, first + door_width, 0, 96, 255.5, room_wall_footing_color());
        room_door_panel(result, center, side, normal, first + 3, first + door_width - 3, 0, 93, 255.25, 0xffaeb0ad);
        room_door_knob(result, center, side, normal, first + door_width - 7.5);
    }

    void pattern_furnishings(editor::ScenePlan &inout result, const PatternCell &in cell,
                             int64 world_cell, int64 first_cell, double high, uint random,
                             const editor::Vector &in center, const editor::Vector &in side,
                             const editor::Vector &in normal, double middle, int direction) {
        for (uint index = 0; index < cell.furnishings.length(); ++index) {
            Furnishing furnishing = cell.furnishings[index];
            bool visible = true;
            for (uint occupied = 0; occupied < furnishing.occupied.length(); ++occupied) {
                int offset = furnishing.occupied[occupied].sideways * direction;
                int64 required = world_cell + offset;
                if (required < first_cell || double(required + 1) > high) visible = false;
            }
            uint model_random = furnishing_hash(random ^ (index * 2 + 0x526fa9));
            if (!visible || random_fraction(furnishing_hash(model_random ^ 0x341e)) >= furnishing.presence) continue;
            editor::Model model;
            model.index = furnishing.model;
            model.has_position = model.absolute_angles = model.portal_clipped = true;
            model.highlight = false;
            double sideways = furnishing.sideways + choose_value(furnishing.sideways_offset,
                                                                 furnishing_hash(model_random ^ 0x897d));
            double depth = furnishing.depth + choose_value(furnishing.depth_offset,
                                                           furnishing_hash(model_random ^ 0x27b1));
            model.position = point(center, side, normal, middle + sideways / 128,
                                   (cell.depth * 128 + 64 + depth) / 128,
                                   furnishing.height / 128 - 0.5);
            model.angles = math::frame_angles(normal, editor::Vector(0, 0, 1));
            model.angles.y += furnishing.yaw + choose_value(furnishing.yaw_offset, furnishing_hash(model_random ^ 0xe7d2));
            model.body = choose_value(furnishing.body, model_random);
            model.animated_sequence = choose_value(furnishing.animation, furnishing_hash(model_random ^ 0xd543));
            if (model.animated_sequence == -2)
                model.animated_sequence = furnishing_animated_sequence(furnishing.model, model.body);
            if (model.animated_sequence >= 0)
                model.initial_animation_cycle = random_fraction(furnishing_hash(model_random ^ 0xc36a));
            result.models.insertLast(model);
        }
    }

    void interior(editor::ScenePlan &inout result, const PresentationInput &in input,
                  const editor::Vector &in center, const editor::Vector &in side,
                  const editor::Vector &in normal, const Span &in span) {
        room_shell(result, center, side, normal, span);
        int axis = side.x != 0 ? 0 : 1;
        double direction = math::component(side, axis);
        double phase = (axis == 0 ? input.item.pose.phase_x : input.item.pose.phase_y) * 0.25;
        double anchor = math::component(center, axis);
        double first = anchor + phase + direction * span.first * 0.5;
        double last = anchor + phase + direction * span.last * 0.5;
        double low = first < last ? first : last, high = first < last ? last : first;
        int64 first_cell = int64(floor(low));
        if (double(first_cell) < low) ++first_cell;
        uint first_furnishing = result.models.length();
        array<FurniturePattern> patterns = furniture_patterns();
        int width = region_width(patterns);
        int normal_axis = normal.x != 0 ? 0 : 1;
        int64 normal_cell = normal_axis == 0 ? input.logical_cell_x : input.logical_cell_y;
        int normal_phase = normal_axis == 0 ? input.item.pose.phase_x : input.item.pose.phase_y;
        int64 plane = normal_cell * 4 + normal_phase + (math::component(normal, normal_axis) < 0 ? 4 : 0);
        int64 height = input.logical_cell_z * 4 + input.item.pose.phase_z;
        int64 previous_region = 0;
        bool has_region = false;
        array<int64>@ slots;
        for (int64 cell = first_cell; double(cell + 1) <= high; ++cell) {
            double middle = (double(cell) + 0.5 - phase - anchor) * direction;
            int64 offset = cell - int64(math::component(input.item.pose.cell, axis));
            int64 cell_x = input.logical_cell_x + (axis == 0 ? offset : 0);
            int64 cell_y = input.logical_cell_y + (axis == 1 ? offset : 0);
            int64 logical_cell = axis == 0 ? cell_x : cell_y;
            if (direction < 0) logical_cell = -logical_cell - 1;
            int64 region = logical_cell / width;
            if (logical_cell % width < 0) --region;
            if (!has_region || region != previous_region) {
                array<int64> key = {int64(input.variation_seed), plane, height,
                                    int64(normal.x), int64(normal.y), region};
                @slots = script::memoized_array(key, @generate_pattern_region);
                previous_region = region;
                has_region = true;
            }
            int column = int(logical_cell - region * width);
            for (int row = 0; row < 2; ++row) {
                int slot = (column * 2 + row) * 2;
                int pattern_index = int(slots[slot]);
                PatternCell pattern_cell = patterns[pattern_index].cells[int(slots[slot + 1])];
                uint random = layout_hash(input, cell_x, cell_y, input.logical_cell_z) ^ furnishing_hash(uint(row));
                pattern_furnishings(result, pattern_cell, cell, first_cell, high,
                                    random, center, side, normal, middle, int(direction));
            }
        }
        room_door(result, first_furnishing, input, center, side, normal, span);
    }

    editor::Vector handle_position(const editor::Item &in item, const editor::Vector &in normal) {
        return item.pose.cell + item.pose.offset + editor::Vector(0.5, 0.5, 0.5) -
               item.pose.forward * 0.25 - normal * 0.25;
    }

    editor::Vector handle_connector_position(const editor::Item &in item,
                                             const editor::Item &in parent) {
        // handle_grip_trianglesmall.mdl's inward edge is at local X=-0.7775,
        // Z=-0.164, not the model origin. Native translation adds the owner's phase.
        editor::Vector phase = pose_position(item.pose) - item.pose.cell -
                               (pose_position(parent.pose) - parent.pose.cell);
        return handle_position(item, parent.pose.normal) + phase +
               item.pose.forward * 0.7775 - parent.pose.normal * 0.164;
    }

    void extent_guides(editor::ScenePlan &inout result, const PresentationInput &in input) {
        editor::Item first = extent(input.related, 0), last = extent(input.related, 1);
        bool selected = input.selected == input.item.identity || input.item.handle_state == 2 ||
            first.identity == input.selected || first.handle_state == 2 ||
            last.identity == input.selected || last.handle_state == 2;
        if (!selected) return;
        if (first.identity == 0 || last.identity == 0) return;
        editor::Guide guide(handle_connector_position(first, input.item),
                            handle_connector_position(last, input.item), 0xe6ffffff);
        guide.width = 2;
        guide.always_depth = true;
        result.guides.insertLast(guide);
    }

    editor::ScenePlan extent_scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (input.is_palette_placement) return result;
        editor::Item parent = owner(input.related);
        if (parent.identity == 0 ||
            (input.selected != parent.identity && input.selected != input.item.identity &&
             parent.handle_state != 2 && input.item.handle_state != 2)) return result;
        editor::Model model;
        model.has_position = model.absolute_angles = model.extent = true;
        model.position = handle_position(input.item, parent.pose.normal);
        model.angles = math::frame_angles(input.item.pose.forward * -1, parent.pose.normal);
        bool selected = input.selected == input.item.identity || input.item.handle_state == 2;
        model.color = selected ? 0xffffffff : 0x9bffffff;
        model.overlay_alpha = (selected ? 155.0 : 100.0) / 255.0;
        result.models.insertLast(model);
        return result;
    }

    void original_room(editor::ScenePlan &inout result, const editor::Vector &in center,
                       const editor::Vector &in side, const editor::Vector &in normal, const Span &in span) {
        int first = span.first;
        while (first < span.last) {
            int remaining = span.last - first;
            int width = remaining >= 4 ? 4 : remaining >= 2 ? 2 : 1;
            editor::Model model;
            model.index = width == 4 ? 1 : width == 2 ? 2 : 3;
            model.has_position = model.absolute_angles = true;
            // Valve's cards lie at local Z=-64 and their Y bounds are offset by 0.0439453125 units.
            double right_edge = width == 4 ? 1.5 : width == 2 ? 0.5 : 0.25;
            model.position = point(center, side, normal,
                                   first * 0.5 + right_edge + 0.0439453125 / 128.0,
                                   -0.5, 0);
            model.angles = math::frame_angles(editor::Vector(0, 0, 1), normal);
            result.models.insertLast(model);
            first += width;
        }
    }

    editor::ScenePlan scene(const PresentationInput &in input) {
        editor::ScenePlan result;
        if (input.item.hidden) return result;
        if (input.is_palette_placement) {
            result.models.insertLast(editor::Model());
            return result;
        }
        Span span = effective_span(input.item, input.terrain_facts);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector center = input.item.pose.cell + editor::Vector(0.5, 0.5, 0.5) - normal * 0.5;
        if (input.disabled_scene_details.find("observation:detailed_rooms") >= 0 ||
            (parseInt(input.item.saved("errors", "0")) & 15) != 0) {
            original_room(result, center, side, normal, span);
            extent_guides(result, input);
            return result;
        }
        if (span.supported) {
            double inset = 0.015625;
            result.portal = {
                point(center, side, normal, span.first * 0.5 + inset, 0.001, -0.5 + inset),
                point(center, side, normal, span.last * 0.5 - inset, 0.001, -0.5 + inset),
                point(center, side, normal, span.last * 0.5 - inset, 0.001, 0.5 - inset),
                point(center, side, normal, span.first * 0.5 + inset, 0.001, 0.5 - inset)
            };
        }
        window(result, center, side, normal, span);
        frame_outline(result, center, side, normal, span);
        if (span.supported)
            interior(result, input, center, side, normal, span);
        extent_guides(result, input);
        return result;
    }

    editor::ScenePlan scene_pick(const PresentationInput &in input) {
        editor::ScenePlan result;
        Span span = effective_span(input.item, input.terrain_facts);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector center = input.item.pose.cell + editor::Vector(0.5, 0.5, 0.5) - normal * 0.5;
        // Keep owner picking just ahead of the coplanar mounting tile.
        double selection_depth = -0.001;
        editor::SceneQuad face;
        face.vertices = {point(center, side, normal, span.first * 0.5, selection_depth, -0.5),
                         point(center, side, normal, span.last * 0.5, selection_depth, -0.5),
                         point(center, side, normal, span.last * 0.5, selection_depth, 0.5),
                         point(center, side, normal, span.first * 0.5, selection_depth, 0.5)};
        result.quads.insertLast(face);
        return result;
    }
}
