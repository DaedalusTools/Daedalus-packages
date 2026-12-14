namespace math {
    import double component(const editor::Vector &in value, int axis) from "math";
    import void set_component(editor::Vector &inout value, int axis, double coordinate) from "math";
}

namespace observation {
    class Span {
        int first = 0, last = 0;
        bool supported = false;
    }

    class Section {
        editor::Vector cell;
        int first_column = 0;
        uint mask = 0;
    }

    int rounded(double value) { return int(value < 0 ? value - 0.5 : value + 0.5); }

    Span requested_span(const editor::Item &in item) {
        Span result;
        result.first = -1 - rounded(parseFloat(item.saved("ExtentOffset1", "0")) * 2);
        result.last = 1 + rounded(parseFloat(item.saved("ExtentOffset0", "0")) * 2);
        return result;
    }

    Section section(const editor::Item &in item, int index) {
        Section result;
        editor::Vector side = horizontal_axis(item.pose, 0);
        int axis = side.x != 0 ? 0 : 1;
        double direction = math::component(side, axis);
        double anchor = math::component(item.pose.cell, axis) + 0.5;
        double first = anchor + direction * index * 0.5;
        double last = anchor + direction * (index + 1) * 0.5;
        double minimum = first < last ? first : last;
        double cell = floor(minimum + 0.000001);
        result.cell = item.pose.cell;
        math::set_component(result.cell, axis, cell);
        result.first_column = rounded((minimum - cell) * 4);
        for (int column = result.first_column; column < result.first_column + 2; ++column)
            for (int height = 0; height < 4; ++height)
                result.mask |= 1 << (column * 4 + height);
        return result;
    }

    editor::TerrainCellQueries terrain_queries(const editor::Item &in item) {
        editor::TerrainCellQueries result;
        Span requested = requested_span(item);
        for (int index = requested.first; index < requested.last; ++index) {
            Section piece = section(item, index);
            editor::TerrainCellQuery backing;
            backing.cell = piece.cell - item.pose.normal;
            backing.surface_normal = item.pose.normal * -1;
            backing.has_surface_normal = true;
            backing.include_solid_border = true;
            backing.solid_depth = 9;
            backing.include_item_surfaces = true;
            backing.include_embedded_items = true;
            result.cells.insertLast(backing);
            editor::TerrainCellQuery front;
            front.cell = piece.cell;
            front.surface_normal = item.pose.normal;
            front.has_surface_normal = true;
            front.include_item_surfaces = true;
            result.cells.insertLast(front);
        }
        return result;
    }

    bool section_supported(const editor::Item &in item, const Span &in requested,
                           const array<editor::TerrainCellFact> &in facts, int index) {
        if (index < requested.first || index >= requested.last) return false;
        uint fact = uint(index - requested.first) * 2;
        if (fact + 1 >= facts.length()) return false;
        Section piece = section(item, index);
        uint64 backing = 0;
        for (int column = piece.first_column - 1; column <= piece.first_column + 2; ++column)
            for (int height = -1; height <= 4; ++height)
                backing |= uint64(1) << ((column + 1) * 6 + height + 1);
        return (facts[fact].solid_border_quarters & backing) == backing &&
               (facts[fact].solid_quarters & piece.mask) == piece.mask &&
               (facts[fact].occupied_quarters & piece.mask) == 0 &&
               (facts[fact + 1].solid_quarters & piece.mask) == 0 &&
               (facts[fact + 1].occupied_quarters & piece.mask) == 0;
    }

    Span effective_span(const editor::Item &in item, const array<editor::TerrainCellFact> &in facts) {
        Span requested = requested_span(item), result;
        if (requested.first >= requested.last) return result;
        int center = requested.first > 0 ? requested.first :
                     requested.last <= 0 ? requested.last - 1 : 0;
        if (!section_supported(item, requested, facts, center) && center == 0 &&
            section_supported(item, requested, facts, -1)) center = -1;
        if (!section_supported(item, requested, facts, center)) {
            result.first = center;
            result.last = center + 1;
            return result;
        }
        result.first = center;
        result.last = center + 1;
        result.supported = true;
        while (section_supported(item, requested, facts, result.first - 1)) --result.first;
        while (section_supported(item, requested, facts, result.last)) ++result.last;
        return result;
    }
}
