namespace barrier {
    class Bounds {
        editor::Vector minimum, maximum;
        editor::Vector exact_minimum, exact_maximum;
        editor::Region requested;
        bool usable = false;
    }

    double min(double first, double second) { return first < second ? first : second; }
    double max(double first, double second) { return first > second ? first : second; }
    double coordinate(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    void set_coordinate(editor::Vector &inout value, int axis, double component) {
        if (axis == 0) value.x = component;
        else if (axis == 1) value.y = component;
        else value.z = component;
    }

    int floor_cell(double value) { return int(floor(value + 0.000001)); }
    int last_cell(double value) { return int(floor(value - 0.000001)); }

    editor::TerrainCellQuery pane_terrain_query(const editor::Vector &in cell, const editor::Vector &in normal) {
        editor::TerrainCellQuery query;
        query.cell = cell;
        query.surface_normal = normal;
        query.has_surface_normal = true;
        return query;
    }

    void extend_bounds(editor::Vector &inout minimum, editor::Vector &inout maximum,
                       const editor::Vector &in direction, double distance) {
        if (direction.x > 0.5) maximum.x += distance;
        else if (direction.x < -0.5) minimum.x -= distance;
        if (direction.y > 0.5) maximum.y += distance;
        else if (direction.y < -0.5) minimum.y -= distance;
        if (direction.z > 0.5) maximum.z += distance;
        else if (direction.z < -0.5) minimum.z -= distance;
    }

    editor::Vector clamp(const editor::Vector &in point, const editor::Vector &in origin, const editor::Vector &in size) {
        return editor::Vector(min(max(point.x, origin.x), origin.x + size.x),
                              min(max(point.y, origin.y), origin.y + size.y),
                              min(max(point.z, origin.z), origin.z + size.z));
    }

    // clamp opposite corners to raw dimensions and fall back to the anchor when extents are unavailable.
    Bounds bounds(const editor::Item &in item, const array<editor::Item> &in related,
                  const editor::Vector &in origin, const editor::Vector &in size) {
        Bounds result;
        result.minimum = result.maximum = item.pose.cell;
        result.exact_minimum = item.pose.cell;
        result.exact_maximum = item.pose.cell + editor::Vector(1, 1, 1);
        result.requested.minimum = result.exact_minimum;
        result.requested.maximum = result.exact_maximum;
        array<editor::Item> children;
        for (int slot = 0; slot < 3; ++slot) {
            editor::Item child = extent(related, slot);
            if (child.identity == 0) return result;
            children.insertLast(child);
        }
        editor::Vector side = item.pose.forward.cross(item.pose.normal);
        double fallback = distance(item, children[0]);
        double positive = fallback, negative = fallback, height = fallback;
        bool found_positive = false, found_negative = false, found_height = false;
        for (uint slot = 0; slot < children.length(); ++slot) {
            double offset = distance(item, children[slot]);
            if (!found_positive && children[slot].pose.forward == side) {
                positive = offset; found_positive = true;
            }
            if (!found_negative && children[slot].pose.forward == side * -1) {
                negative = offset; found_negative = true;
            }
            if (!found_height && children[slot].pose.forward == item.pose.normal) {
                height = offset; found_height = true;
            }
        }
        editor::Vector exact_minimum = item.pose.cell;
        editor::Vector exact_maximum = item.pose.cell + editor::Vector(1, 1, 1);
        extend_bounds(exact_minimum, exact_maximum, side, positive);
        extend_bounds(exact_minimum, exact_maximum, side * -1, negative);
        extend_bounds(exact_minimum, exact_maximum, item.pose.normal, height);
        result.requested.minimum = exact_minimum;
        result.requested.maximum = exact_maximum;
        result.exact_minimum = clamp(exact_minimum, origin, size);
        result.exact_maximum = clamp(exact_maximum, origin, size);
        result.minimum = editor::Vector(floor_cell(result.exact_minimum.x),
                                        floor_cell(result.exact_minimum.y),
                                        floor_cell(result.exact_minimum.z));
        result.maximum = editor::Vector(last_cell(result.exact_maximum.x),
                                        last_cell(result.exact_maximum.y),
                                        last_cell(result.exact_maximum.z));
        result.usable = true;
        return result;
    }

    uint pane_quarter_mask(const Bounds &in bounds, const editor::Vector &in cell,
                           const editor::Vector &in normal) {
        if (!bounds.usable) return 65535;
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        uint result = 0;
        for (int x = 0; x < 4; ++x)
            for (int y = 0; y < 4; ++y) {
                double first_position = coordinate(cell, first) + (x + 0.5) * 0.25;
                double second_position = coordinate(cell, second) + (y + 0.5) * 0.25;
                if (first_position >= coordinate(bounds.exact_minimum, first) - 0.000001 &&
                    first_position <= coordinate(bounds.exact_maximum, first) + 0.000001 &&
                    second_position >= coordinate(bounds.exact_minimum, second) - 0.000001 &&
                    second_position <= coordinate(bounds.exact_maximum, second) + 0.000001)
                    result |= 1 << (x * 4 + y);
            }
        return result;
    }

    bool contains(const Bounds &in bounds, const editor::Vector &in point) {
        return bounds.usable && point.x >= bounds.minimum.x && point.x <= bounds.maximum.x &&
            point.y >= bounds.minimum.y && point.y <= bounds.maximum.y &&
            point.z >= bounds.minimum.z && point.z <= bounds.maximum.z;
    }
}
