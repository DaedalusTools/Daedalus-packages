namespace math {
    import double vector_length(const editor::Vector &in value) from "math";
    import double horizontal_length(const editor::Vector &in value) from "math";
    import editor::Vector absolute(const editor::Vector &in value) from "math";
    import editor::Vector minimum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import editor::Vector maximum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import double component(const editor::Vector &in value, int axis) from "math";
}

namespace fizzler {
    editor::Vector axis_vector(int axis) { return editor::Vector(axis == 0 ? 1 : 0, axis == 1 ? 1 : 0, axis == 2 ? 1 : 0); }
    int axis_index(const editor::Vector &in value) { return value.x != 0 ? 0 : value.y != 0 ? 1 : 2; }
    double length(const editor::FieldSpan &in span) {
        editor::Vector delta = span.maximum - span.minimum;
        return math::vector_length(delta);
    }
    editor::Vector forward(const editor::FieldSpan &in span) { return (span.maximum - span.minimum) * (1.0 / length(span)); }
    editor::Vector normal(const editor::FieldSpan &in span) { return math::absolute(span.up.cross(forward(span))); }
    editor::Vector midpoint(const editor::FieldSpan &in span) { return (span.minimum + span.maximum) * 0.5; }
    double wrap(double value, double period) { return value - floor(value / period) * period; }

    // Native box drafts use cardinal world bounds here, so texture axes stay in world space.
    BoxFace face_for(int axis, bool positive) { return BoxFace(axis * 2 + (positive ? 0 : 1)); }
    BoxDraft@ box(EntityDraft@ entity, const editor::Vector &in center,
                  const editor::Vector &in dimensions, const string &in material) {
        return entity.box(PlacementFrame(), center.x - dimensions.x * 0.5, center.y - dimensions.y * 0.5,
                          center.z - dimensions.z * 0.5, center.x + dimensions.x * 0.5,
                          center.y + dimensions.y * 0.5, center.z + dimensions.z * 0.5, material);
    }
    TextureAxis texture_axis(const editor::Vector &in axis, double offset, double scale) {
        return TextureAxis(axis.x, axis.y, axis.z, offset, scale);
    }
    void segment(EntityDraft@ entity, const editor::FieldSpan &in span, double start, double distance,
                 double texture_length, const string &in material, bool deadly, bool trigger) {
        editor::Vector direction = forward(span), perpendicular = normal(span);
        editor::Vector center = span.minimum + direction * (start + distance * 0.5);
        BoxDraft@ brush = box(entity, center, math::absolute(direction) * distance + math::absolute(span.up) * 128 + perpendicular * 2,
                              resource::material_name(trigger ? "tool_materials:trigger" : "tool_materials:nodraw"));
        if (trigger) return;
        double size = deadly ? 512 : 1024;
        editor::Vector down = span.up * -1;
        TextureAxis u = texture_axis(direction, wrap(-size / texture_length * span.minimum.dot(direction), size),
                                     texture_length / size);
        TextureAxis v = texture_axis(down, wrap(-size / 128 * span.minimum.dot(down) + (deadly ? 0 : size / 2), size),
                                     128 / size);
        for (int sign = 0; sign < 2; ++sign)
            brush.surface(face_for(axis_index(perpendicular), sign == 0), material, u, v);
        editor::Vector edge_u = span.up.x != 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector edge_v = span.up.z != 0 ? editor::Vector(0, -1, 0) : editor::Vector(0, 0, -1);
        if (edge_u.dot(perpendicular) == 0) {
            editor::Vector swap_axis = edge_u; edge_u = edge_v; edge_v = swap_axis;
        }
        string edge = resource::material_name(deadly ? "fizzler:red_edge" : "fizzler:blue_edge");
        for (int sign = 0; sign < 2; ++sign)
            brush.surface(face_for(axis_index(span.up), sign == 0), edge,
                          texture_axis(edge_u, 16 + wrap(4 * span.minimum.dot(edge_u), 32), 0.0625),
                          texture_axis(edge_v, 0, 0.0625));
    }

    // precomp/fizzler.py::_texture_fit: end strips are 63 units, fitted over 64 texture units.
    void field_brushes(EntityDraft@ entity, const editor::FieldSpan &in span, bool deadly, bool trigger) {
        double distance = length(span);
        if (deadly || floor(distance + 0.5) == 128) {
            segment(entity, span, 0, distance, distance,
                    resource::material_name(deadly ? "fizzler:laser_field" : "fizzler:field"), deadly, trigger);
            return;
        }
        double end_length = floor(distance + 0.5) <= 128 ? distance / 2 : 63;
        double end_texture = distance > 128 ? 64 : end_length;
        segment(entity, span, 0, end_length, end_texture, resource::material_name("fizzler:field_left"), false, trigger);
        segment(entity, span, distance - end_length, end_length, end_texture, resource::material_name("fizzler:field_right"), false, trigger);
        if (distance > 128)
            segment(entity, span, end_length, distance - 2 * end_length, distance - 2 * end_length,
                    resource::material_name("fizzler:field_center"), false, trigger);
    }
    void goo_brush(EntityDraft@ entity, const editor::Region &in run, const editor::Vector &in up, bool deadly) {
        editor::FieldSpan span;
        span.minimum = run.minimum; span.maximum = run.maximum; span.up = up;
        box(entity, midpoint(span) + up * -104,
            math::absolute(forward(span)) * length(span) + up * 80 + normal(span) * 2,
            resource::material_name(deadly ? "tool_materials:trigger" : "tool_materials:invisible"));
    }
}
