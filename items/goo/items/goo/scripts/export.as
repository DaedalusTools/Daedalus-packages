namespace math {
    import double component(const editor::Vector &in value, int axis) from "math";
    import void set_component(editor::Vector &inout value, int axis, double coordinate) from "math";
}

namespace goo {
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
    }

    class SourceCell {
        int x, y, z;
        SourceCell() { x = y = z = 0; }
        SourceCell(int x, int y, int z) { this.x = x; this.y = y; this.z = z; }
        int opCmp(const SourceCell &in other) const {
            if (x != other.x) return x < other.x ? -1 : 1;
            if (y != other.y) return y < other.y ? -1 : 1;
            if (z != other.z) return z < other.z ? -1 : 1;
            return 0;
        }
    }

    class FineSpan {
        int x, y, x_end, y_end, z, end, value;
        FineSpan() { x = y = x_end = y_end = z = end = value = 0; }
        FineSpan(int x, int y, int x_end, int y_end, int z, int end, int value) {
            this.x = x; this.y = y; this.x_end = x_end; this.y_end = y_end;
            this.z = z; this.end = end; this.value = value;
        }
        int opCmp(const FineSpan &in other) const {
            if (x != other.x) return x < other.x ? -1 : 1;
            if (y != other.y) return y < other.y ? -1 : 1;
            if (x_end != other.x_end) return x_end < other.x_end ? -1 : 1;
            if (y_end != other.y_end) return y_end < other.y_end ? -1 : 1;
            if (z != other.z) return z < other.z ? -1 : 1;
            return 0;
        }
    }

    bool active(const editor::Item &in item, const editor::Item &in owner) {
        return item.is_owned && item.child == owner.child && !item.hidden && item.enabled();
    }

    int ceil_div(int value, int divisor) {
        return value >= 0 ? (value + divisor - 1) / divisor : value / divisor;
    }

    int floor_div(int value, int divisor) {
        return value / divisor - (value % divisor < 0 ? 1 : 0);
    }

    bool complete_field_voxel(const editor::VolumeEmissionInput &in input, int size,
                              const editor::EmissionFieldRegion &in region, const array<int> &in voxel) {
        int count = 0;
        for (uint other = 0; other < input.regions.length(); ++other) {
            const editor::EmissionFieldRegion part = input.regions[other];
            if (part.id != "goo" || part.value != region.value) continue;
            array<int> part_low = {int(part.minimum.x), int(part.minimum.y), int(part.minimum.z)};
            array<int> part_high = {int(part.maximum.x), int(part.maximum.y), int(part.maximum.z)};
            int volume = 1;
            for (int axis = 0; axis < 3; ++axis) {
                int begin = part_low[axis] > voxel[axis] ? part_low[axis] : voxel[axis];
                int end = part_high[axis] < voxel[axis] + size ? part_high[axis] : voxel[axis] + size;
                if (end <= begin) { volume = 0; break; }
                volume *= end - begin;
            }
            count += volume;
        }
        return count == size * size * size;
    }

    bool has_partial_voxels(const editor::VolumeEmissionInput &in input, int size) {
        for (uint index = 0; index < input.regions.length(); ++index) {
            const editor::EmissionFieldRegion region = input.regions[index];
            if (region.id != "goo") continue;
            array<int> low = {int(region.minimum.x), int(region.minimum.y), int(region.minimum.z)};
            array<int> high = {int(region.maximum.x), int(region.maximum.y), int(region.maximum.z)};
            bool aligned = true;
            for (int axis = 0; axis < 3; ++axis)
                if (low[axis] % size != 0 || high[axis] % size != 0) aligned = false;
            if (aligned) continue;
            for (int axis = 0; axis < 3; ++axis) {
                int a = (axis + 1) % 3, b = (axis + 2) % 3;
                for (int side = 0; side < 2; ++side) {
                    int bound = side == 0 ? low[axis] : high[axis];
                    if (bound % size == 0) continue;
                    int plane = floor_div(bound, size);
                    for (int first = floor_div(low[a], size); first < ceil_div(high[a], size); ++first)
                        for (int second = floor_div(low[b], size); second < ceil_div(high[b], size); ++second) {
                            array<int> voxel(3);
                            voxel[axis] = plane * size; voxel[a] = first * size; voxel[b] = second * size;
                            if (!complete_field_voxel(input, size, region, voxel)) return true;
                        }
                }
            }
        }
        return false;
    }

    editor::TerrainEmissionRays export_terrain_rays(const editor::VolumeEmissionInput &in input) {
        editor::TerrainEmissionRays result;
        uint owner = 0;
        for (uint index = 0; index < input.items.length(); ++index) {
            const editor::Item item = input.items[index];
            if (!active(item, input.item)) continue;
            if (owner == 0) owner = item.identity;
            editor::EmissionRay ray;
            ray.start = item.pose.cell;
            ray.direction = editor::Vector(0, 0, -1);
            result.rays.insertLast(ray);
        }
        if (owner != input.item.identity) return result;
        int cells_per_voxel = 128 / input.storage_units;
        if (has_partial_voxels(input, cells_per_voxel)) return result;
        array<SourceCell> cells;
        for (uint index = 0; index < input.regions.length(); ++index) {
            const editor::EmissionFieldRegion region = input.regions[index];
            if (region.id != "goo" || region.value != 2) continue;
            for (int x = ceil_div(int(region.minimum.x), cells_per_voxel); x < ceil_div(int(region.maximum.x), cells_per_voxel); ++x)
                for (int y = ceil_div(int(region.minimum.y), cells_per_voxel); y < ceil_div(int(region.maximum.y), cells_per_voxel); ++y)
                    for (int z = ceil_div(int(region.minimum.z), cells_per_voxel); z < ceil_div(int(region.maximum.z), cells_per_voxel); ++z) {
                        if (cells.length() >= 8192) {
                            result.diagnostic = "Goo export complexity exceeds the brush workspace limit.";
                            return result;
                        }
                        cells.insertLast(SourceCell(x, y, z));
                    }
        }
        cells.sortAsc();
        for (uint index = 0; index < cells.length(); ++index) {
            if (index != 0 && cells[index].opCmp(cells[index - 1]) == 0) continue;
            editor::EmissionRay ray;
            ray.start = editor::Vector(cells[index].x, cells[index].y, cells[index].z);
            ray.direction = editor::Vector(0, 0, -1);
            result.rays.insertLast(ray);
        }
        return result;
    }

    // Fine regions extend the original voxel-based VMF policy
    void append_fine_layout(editor::VolumeEmissionPlan &inout result, const editor::VolumeEmissionInput &in input) {
        const int scale = input.storage_units / 32;
        array<FineSpan> spans;
        for (uint index = 0; index < input.regions.length(); ++index) {
            const editor::EmissionFieldRegion region = input.regions[index];
            if (region.id != "goo") continue;
            int z = int(region.minimum.z) * scale, limit = int(region.maximum.z) * scale;
            while (z < limit) {
                int voxel_z = floor_div(z, 4);
                int end = region.value == 2 ? (voxel_z + 1) * 4 : limit;
                if (end > limit) end = limit;
                int liquid_end = end;
                if (region.value == 2 && liquid_end > voxel_z * 4 + 3) liquid_end = voxel_z * 4 + 3;
                if (liquid_end > z) {
                    if (spans.length() >= 8192) {
                        result.diagnostic = "Goo export complexity exceeds the brush workspace limit.";
                        return;
                    }
                    spans.insertLast(FineSpan(int(region.minimum.x) * scale, int(region.minimum.y) * scale,
                                              int(region.maximum.x) * scale, int(region.maximum.y) * scale,
                                              z, liquid_end, region.value));
                }
                z = end;
            }
        }
        spans.sortAsc();
        for (uint index = 0; index < spans.length();) {
            const FineSpan first = spans[index];
            int end = first.end, last_value = first.value;
            ++index;
            while (index < spans.length() && spans[index].x == first.x && spans[index].y == first.y &&
                   spans[index].x_end == first.x_end && spans[index].y_end == first.y_end && spans[index].z == end) {
                last_value = spans[index].value;
                end = spans[index].end; ++index;
            }
            editor::EmissionPrism prism;
            prism.minimum = editor::Vector(first.x * 32, first.y * 32, first.z * 32);
            prism.maximum = editor::Vector(first.x_end * 32, first.y_end * 32, end * 32);
            prism.medium = "goo";
            prism.units = 32;
            prism.has_surface = last_value == 2 && end - floor_div(end, 4) * 4 == 3;
            result.prisms.insertLast(prism);
        }
        for (uint index = 0; index < spans.length();) {
            const FineSpan first = spans[index];
            int end = first.end;
            ++index;
            while (index < spans.length() && spans[index].x == first.x && spans[index].y == first.y &&
                   spans[index].x_end == first.x_end && spans[index].y_end == first.y_end &&
                   spans[index].z == end && spans[index].value == first.value) {
                end = spans[index].end; ++index;
            }
            editor::EmissionSampleRegion sample;
            sample.minimum = editor::Vector(first.x + input.item.pose.phase_x, first.y + input.item.pose.phase_y,
                                            first.z + input.item.pose.phase_z);
            sample.maximum = editor::Vector(first.x_end + input.item.pose.phase_x, first.y_end + input.item.pose.phase_y,
                                            end + input.item.pose.phase_z);
            sample.medium = "goo";
            sample.classification = first.value == 2 ? "top" : "body";
            sample.units = 32;
            result.samples.insertLast(sample);
        }
        if (result.prisms.length() != 0) result.features.insertLast("goo");
    }

    editor::VolumeEmissionPlan export_volume_layout(const editor::VolumeEmissionInput &in input) {
        editor::VolumeEmissionPlan result;
        if (input.style != "BEE2_CLEAN") {
            result.diagnostic = "Native Goo source generation requires the selected BEE2 Clean style.";
            return result;
        }
        uint owner = 0, ray_index = 0;
        for (uint index = 0; index < input.items.length(); ++index) {
            const editor::Item item = input.items[index];
            if (!active(item, input.item)) continue;
            if (owner == 0) owner = item.identity;
            ++ray_index;
        }
        if (owner != input.item.identity) return result;
        if (has_partial_voxels(input, 128 / input.storage_units)) {
            append_fine_layout(result, input);
            return result;
        }
        // The first active item exports the shared field's top faces.
        for (; ray_index < input.ray_results.length(); ++ray_index) {
            const editor::EmissionRayResult hit = input.ray_results[ray_index];
            if (hit.field_id != "goo" || hit.field_value != 2) continue;
            editor::EmissionPrism prism;
            prism.medium = "goo";
            prism.minimum = editor::Vector(hit.start.x * 128, hit.start.y * 128, hit.end.z * 128);
            prism.maximum = editor::Vector((hit.start.x + 1) * 128, (hit.start.y + 1) * 128, hit.start.z * 128 + 96);
            if (prism.maximum.z <= prism.minimum.z) {
                result.diagnostic = "Source goo column has unresolved non-positive emitted geometry.";
                return result;
            }
            result.prisms.insertLast(prism);
        }
        result.diagnostic = validate_columns(result.prisms);
        if (result.diagnostic.length() == 0) {
            append_emission_samples(result, input.item.pose);
            // brushLoc.py::Grid.read_from_map: emitted fluids contribute map features.
            if (result.prisms.length() != 0) result.features.insertLast("goo");
        }
        return result;
    }

    bool canonical_coordinate(double world, bool top = false) {
        double cell = (world - (top ? 96 : 0)) / 128;
        double nearest = floor(cell + 0.5);
        return abs(cell - nearest) <= 0.000001 && nearest > -2147483648.0 && nearest < 2147483647.0;
    }

    int source_coordinate(double world, bool top = false) {
        return int(floor((world - (top ? 96 : 0)) / 128 + 0.5));
    }

    string validate_columns(const array<editor::EmissionPrism> &in prisms) {
        array<SourceCell> tops;
        for (uint index = 0; index < prisms.length(); ++index) {
            const editor::EmissionPrism prism = prisms[index];
            if (prism.medium != "goo") return "Clean Goo source generation cannot emit a pit contribution.";
            if (abs(prism.maximum.x - prism.minimum.x - 128) > 0.000001 ||
                abs(prism.maximum.y - prism.minimum.y - 128) > 0.000001)
                return "Source Goo columns must retain their canonical Source128 footprint.";
            if (!(prism.maximum.z > prism.minimum.z))
                return "Source Goo columns require positive world-space height.";
            if (!canonical_coordinate(prism.minimum.x) || !canonical_coordinate(prism.minimum.y) ||
                !canonical_coordinate(prism.minimum.z) || !canonical_coordinate(prism.maximum.z, true))
                return "Source Goo layout must use canonical 128-unit prism bounds.";
            tops.insertLast(SourceCell(source_coordinate(prism.minimum.x), source_coordinate(prism.minimum.y),
                                      source_coordinate(prism.maximum.z, true)));
        }
        tops.sortAsc();
        for (uint index = 1; index < tops.length(); ++index)
            if (tops[index].opCmp(tops[index - 1]) == 0)
                return "Source Goo layout contains a duplicate top column.";
        return "";
    }

    class Rectangle {
        int x0, y0, x1, y1;
        Rectangle() { x0 = y0 = x1 = y1 = 0; }
        Rectangle(int x0, int y0, int x1, int y1) {
            this.x0 = x0; this.y0 = y0; this.x1 = x1; this.y1 = y1;
        }
    }

    int lookup(const array<SourceCell> &in cells, int x, int y) {
        int low = 0, high = int(cells.length());
        while (low < high) {
            int middle = (low + high) / 2;
            if (cells[middle].x < x || (cells[middle].x == x && cells[middle].y < y)) low = middle + 1;
            else high = middle;
        }
        if (low < int(cells.length()) && cells[low].x == x && cells[low].y == y) return low;
        return -1;
    }

    bool contains(const array<SourceCell> &in cells, const array<bool> &in removed, int x, int y) {
        int index = lookup(cells, x, y);
        return index >= 0 && !removed[index];
    }

    array<Rectangle> optimize(array<SourceCell> cells) {
        cells.sortAsc();
        array<bool> removed(cells.length(), false);
        array<Rectangle> rectangles;
        for (uint index = 0; index < cells.length(); ++index) {
            if (removed[index]) continue;
            int x = cells[index].x, y = cells[index].y;
            int xx = x, xy = y;
            while (contains(cells, removed, xx, y)) ++xx;
            for (;; ++xy) {
                bool full = true;
                for (int ix = x; ix < xx; ++ix)
                    if (!contains(cells, removed, ix, xy)) { full = false; break; }
                if (!full) break;
            }
            int yy = y, yx = x;
            while (contains(cells, removed, x, yy)) ++yy;
            for (;; ++yx) {
                bool full = true;
                for (int iy = y; iy < yy; ++iy)
                    if (!contains(cells, removed, yx, iy)) { full = false; break; }
                if (!full) break;
            }
            int end_x = (xx - x) * (xy - y) > (yx - x) * (yy - y) ? xx : yx;
            int end_y = (xx - x) * (xy - y) > (yx - x) * (yy - y) ? xy : yy;
            rectangles.insertLast(Rectangle(x, y, end_x, end_y));
            for (int ix = x; ix < end_x; ++ix)
                for (int iy = y; iy < end_y; ++iy)
                    removed[lookup(cells, ix, iy)] = true;
        }
        return rectangles;
    }

    class ColumnGroup {
        int bottom, top;
        array<SourceCell> cells;
        ColumnGroup() { bottom = top = 0; }
        ColumnGroup(int bottom, int top) { this.bottom = bottom; this.top = top; }
        int opCmp(const ColumnGroup &in other) const {
            if (bottom != other.bottom) return bottom < other.bottom ? -1 : 1;
            if (top != other.top) return top < other.top ? -1 : 1;
            return 0;
        }
    }

    array<ColumnGroup> volume_groups(const array<editor::EmissionPrism> &in prisms) {
        array<ColumnGroup> groups;
        for (uint index = 0; index < prisms.length(); ++index) {
            const editor::EmissionPrism prism = prisms[index];
            int bottom = source_coordinate(prism.minimum.z), top = source_coordinate(prism.maximum.z, true);
            int group = -1;
            for (uint i = 0; i < groups.length(); ++i)
                if (groups[i].bottom == bottom && groups[i].top == top) { group = int(i); break; }
            if (group < 0) { groups.insertLast(ColumnGroup(bottom, top)); group = int(groups.length()) - 1; }
            groups[group].cells.insertLast(SourceCell(source_coordinate(prism.minimum.x),
                                                     source_coordinate(prism.minimum.y), top));
        }
        groups.sortAsc();
        return groups;
    }

    void append_emission_samples(editor::VolumeEmissionPlan &inout plan, const editor::Pose &in pose) {
        // brushLoc.py::Grid.read_from_map samples min+64 in 128-unit steps,
        // floors after phase, and classifies the final Z sample as the top.
        int phase_x = int(floor((64 + pose.phase_x * 32) / 128.0));
        int phase_y = int(floor((64 + pose.phase_y * 32) / 128.0));
        int phase_z = int(floor((64 + pose.phase_z * 32) / 128.0));
        array<ColumnGroup> groups = volume_groups(plan.prisms);
        for (uint group = 0; group < groups.length(); ++group) {
            array<Rectangle> rectangles = optimize(groups[group].cells);
            for (uint index = 0; index < rectangles.length(); ++index) {
                const Rectangle rectangle = rectangles[index];
                editor::EmissionSampleRegion sample;
                sample.medium = "goo";
                sample.minimum = editor::Vector(rectangle.x0 + phase_x, rectangle.y0 + phase_y,
                                                groups[group].bottom + phase_z);
                sample.maximum = editor::Vector(rectangle.x1 + phase_x, rectangle.y1 + phase_y,
                                                groups[group].top + phase_z);
                if (groups[group].bottom < groups[group].top) {
                    sample.classification = "body";
                    plan.samples.insertLast(sample);
                }
                sample.minimum.z = groups[group].top + phase_z;
                sample.maximum.z = sample.minimum.z + 1;
                sample.classification = "top";
                plan.samples.insertLast(sample);
            }
        }
    }

    editor::ExportBox box(const Rectangle &in rectangle, int bottom, int top, int height, int entity,
                          const string &in material) {
        editor::ExportBox result;
        result.minimum = editor::Vector(rectangle.x0 * 128, rectangle.y0 * 128, bottom * 128);
        result.maximum = editor::Vector(rectangle.x1 * 128, rectangle.y1 * 128, top * 128 + height);
        result.entity = entity;
        string nodraw = resource::material_name("tool_materials:nodraw");
        result.materials = {material, nodraw, nodraw, nodraw, nodraw, nodraw};
        return result;
    }

    void add_output(editor::ExportBoxEntity &inout entity, const string &in event, const string &in target,
                    const string &in input, const string &in parameter, double delay) {
        editor::EntityOutput output;
        output.event = event; output.target = target; output.input = input;
        output.parameter = parameter; output.delay = delay;
        entity.outputs.insertLast(output);
    }

    editor::ExportBox fine_box(const Rectangle &in rectangle, int bottom, int top, int entity,
                               const string &in material) {
        editor::ExportBox result;
        result.minimum = editor::Vector(rectangle.x0 * 32, rectangle.y0 * 32, bottom);
        result.maximum = editor::Vector(rectangle.x1 * 32, rectangle.y1 * 32, top);
        result.entity = entity;
        string nodraw = resource::material_name("tool_materials:nodraw");
        result.materials = {material, nodraw, nodraw, nodraw, nodraw, nodraw};
        result.emission_units = 32;
        return result;
    }

    editor::VolumeExportPlan export_fine_volumes(const editor::VolumeExportInput &in input) {
        editor::VolumeExportPlan result;
        result.known_collision_contents = 511;
        array<int> heights, counts;
        for (uint index = 0; index < input.prisms.length(); ++index) {
            const editor::EmissionPrism prism = input.prisms[index];
            if (prism.medium != "goo" || prism.units != 32 ||
                prism.maximum.x <= prism.minimum.x || prism.maximum.y <= prism.minimum.y ||
                prism.maximum.z <= prism.minimum.z) {
                result.diagnostic = "Invalid fine Goo emission prism.";
                return result;
            }
            if (prism.has_surface) {
                int top = int(prism.maximum.z);
                int height = heights.find(top);
                if (height < 0) { heights.insertLast(top); counts.insertLast(0); height = int(heights.length()) - 1; }
                counts[height] += int((prism.maximum.x - prism.minimum.x) / 32) *
                                  int((prism.maximum.y - prism.minimum.y) / 32);
            }
        }
        int best = 0;
        for (uint i = 1; i < heights.length(); ++i)
            if (counts[i] > counts[best]) best = int(i);
        bool reflective = false, cheap = false;
        editor::ExportBoxEntity physics, hurt;
        physics.class_name = "trigger_multiple"; hurt.class_name = "trigger_hurt";
        physics.fields = {editor::Field("spawnflags", "8"), editor::Field("wait", "0.1")};
        hurt.fields = {editor::Field("spawnflags", "1"), editor::Field("damage", "1000"),
                       editor::Field("damagecap", "1000"), editor::Field("damagetype", "262144")};
        add_output(physics, "OnStartTouch", "!activator", "SilentDissolve", "", 0);
        add_output(physics, "OnStartTouch", "!activator", "CallScriptFunction", "FellInGoo", 0.01);
        add_output(physics, "OnStartTouch", "!activator", "Kill", "", 0.1);
        for (uint index = 0; index < input.prisms.length(); ++index) {
            const editor::EmissionPrism prism = input.prisms[index];
            const Rectangle rectangle(int(prism.minimum.x / 32), int(prism.minimum.y / 32),
                                      int(prism.maximum.x / 32), int(prism.maximum.y / 32));
            int bottom = int(prism.minimum.z), top = int(prism.maximum.z);
            bool fancy = !prism.has_surface || heights.length() == 0 || top == heights[best];
            if (fancy) reflective = true; else cheap = true;
            editor::ExportBox brush = fine_box(rectangle, bottom, top, -1,
                resource::material_name(fancy ? "goo.goo:reflective_goo_material" : "goo.goo:cheap_goo_material"));
            brush.has_surface = prism.has_surface;
            brush.top_mapping_mode = 8;
            brush.keep_default_axes = false; brush.declare_noneditable = true;
            brush.top_uaxis = "[1 0 0 0] 1.000000"; brush.top_vaxis = "[0 -1 0 0] 1.000000";
            result.boxes.insertLast(brush);
            if (prism.has_surface) {
                if (bottom < top - 96) bottom = top - 96;
                int physics_top = top - 70, hurt_top = top - 19;
                if (physics_top <= bottom) physics_top = top;
                if (hurt_top <= bottom) hurt_top = top;
                physics.origin = hurt.origin = editor::Vector(rectangle.x0 * 32 + 16, rectangle.y0 * 32 + 16, bottom);
                string trigger = resource::material_name("tool_materials:trigger");
                editor::ExportBox physics_box = fine_box(rectangle, bottom, physics_top, 0, trigger);
                editor::ExportBox hurt_box = fine_box(rectangle, bottom, hurt_top, 1, trigger);
                physics_box.materials = {trigger, trigger, trigger, trigger, trigger, trigger};
                hurt_box.materials = physics_box.materials;
                result.boxes.insertLast(physics_box); result.boxes.insertLast(hurt_box);
            }
        }
        if (heights.length() != 0) {
            result.entities.insertLast(physics); result.entities.insertLast(hurt);
        }
        if (reflective) result.required_resources.insertLast(resource::engine_path("goo.goo:reflective_goo_material"));
        if (cheap) result.required_resources.insertLast(resource::engine_path("goo.goo:cheap_goo_material"));
        result.required_evidence.insertLast("Clean Goo tidelines require exact per-cell final TILES faces and the map-hash-seeded BEE2 random stream.");
        return result;
    }

    // Clean material, rectangle and trigger policy: third_party\bee2\src\precomp\tiling.py::generate_goo.
    editor::VolumeExportPlan export_volumes(const editor::VolumeExportInput &in input) {
        editor::VolumeExportPlan result;
        if (input.style != "BEE2_CLEAN") {
            result.required_evidence.insertLast("Native Goo source generation requires the selected BEE2 Clean style.");
            return result;
        }
        if (input.item.source_instances.length() != 0) {
            result.required_evidence.insertLast("Native Clean Goo cannot replace unexpected PETI instance geometry.");
            return result;
        }
        if (input.prisms.length() != 0 && input.prisms[0].units == 32)
            return export_fine_volumes(input);
        result.diagnostic = validate_columns(input.prisms);
        if (result.diagnostic.length() != 0) return result;
        result.known_collision_contents = 511;
        if (input.prisms.length() == 0) return result;
        array<ColumnGroup> volumes = volume_groups(input.prisms), tops;
        array<int> heights, counts;
        for (uint index = 0; index < input.prisms.length(); ++index) {
            const editor::EmissionPrism prism = input.prisms[index];
            int x = source_coordinate(prism.minimum.x), y = source_coordinate(prism.minimum.y);
            int top = source_coordinate(prism.maximum.z, true);
            int surface = -1, height = -1;
            for (uint i = 0; i < tops.length(); ++i)
                if (tops[i].top == top) { surface = int(i); break; }
            if (surface < 0) { tops.insertLast(ColumnGroup(0, top)); surface = int(tops.length()) - 1; }
            for (uint i = 0; i < heights.length(); ++i)
                if (heights[i] == top) { height = int(i); break; }
            if (height < 0) { heights.insertLast(top); counts.insertLast(0); height = int(heights.length()) - 1; }
            ++counts[height];
            tops[surface].cells.insertLast(SourceCell(x, y, top));
        }
        int best = 0;
        for (uint i = 1; i < heights.length(); ++i)
            if (counts[i] > counts[best]) best = int(i);
        tops.sortAsc();
        bool reflective = false, cheap = false;
        for (uint group = 0; group < volumes.length(); ++group) {
            bool fancy = volumes[group].top == heights[best];
            if (fancy) reflective = true; else cheap = true;
            array<Rectangle> rectangles = optimize(volumes[group].cells);
            for (uint index = 0; index < rectangles.length(); ++index) {
                editor::ExportBox brush = box(rectangles[index], volumes[group].bottom, volumes[group].top, 96, -1,
                    resource::material_name(fancy ? "goo.goo:reflective_goo_material" : "goo.goo:cheap_goo_material"));
                brush.top_mapping_mode = 8;
                brush.keep_default_axes = false; brush.declare_noneditable = true;
                brush.top_uaxis = "[1 0 0 0] 1.000000"; brush.top_vaxis = "[0 -1 0 0] 1.000000";
                result.boxes.insertLast(brush);
            }
        }
        editor::ExportBoxEntity physics, hurt;
        physics.class_name = "trigger_multiple"; hurt.class_name = "trigger_hurt";
        physics.fields = {editor::Field("spawnflags", "8"), editor::Field("wait", "0.1")};
        hurt.fields = {editor::Field("spawnflags", "1"), editor::Field("damage", "1000"),
                       editor::Field("damagecap", "1000"), editor::Field("damagetype", "262144")};
        add_output(physics, "OnStartTouch", "!activator", "SilentDissolve", "", 0);
        add_output(physics, "OnStartTouch", "!activator", "CallScriptFunction", "FellInGoo", 0.01);
        add_output(physics, "OnStartTouch", "!activator", "Kill", "", 0.1);
        for (uint group = 0; group < tops.length(); ++group) {
            array<Rectangle> rectangles = optimize(tops[group].cells);
            for (uint index = 0; index < rectangles.length(); ++index) {
                const Rectangle rectangle = rectangles[index];
                physics.origin = hurt.origin = editor::Vector(rectangle.x0 * 128 + 64, rectangle.y0 * 128 + 64,
                                                               tops[group].top * 128 + 64);
                string trigger = resource::material_name("tool_materials:trigger");
                editor::ExportBox physics_box = box(rectangle, tops[group].top, tops[group].top, 26, 0, trigger);
                editor::ExportBox hurt_box = box(rectangle, tops[group].top, tops[group].top, 77, 1, trigger);
                physics_box.materials = {trigger, trigger, trigger, trigger, trigger, trigger};
                hurt_box.materials = physics_box.materials;
                result.boxes.insertLast(physics_box); result.boxes.insertLast(hurt_box);
            }
        }
        result.entities.insertLast(physics); result.entities.insertLast(hurt);
        if (reflective) result.required_resources.insertLast(resource::engine_path("goo.goo:reflective_goo_material"));
        if (cheap) result.required_resources.insertLast(resource::engine_path("goo.goo:cheap_goo_material"));
        result.required_evidence.insertLast("Clean Goo tidelines require exact per-cell final TILES faces and the map-hash-seeded BEE2 random stream.");
        return result;
    }

    class TideCandidate {
        int x, y, z, nx, ny;
        TideCandidate() { x = y = z = nx = ny = 0; }
    }
    class TideSegment {
        int z, bucket_x, bucket_y, nx, ny, first_x, first_y;
        double midpoint, minimum, maximum;
        bool fine = false;
        array<editor::OverlayRegion> regions;
        array<string> face_keys;
        TideSegment() { z = bucket_x = bucket_y = nx = ny = first_x = first_y = 0; midpoint = minimum = maximum = 0; }
    }
    class TideResolution {
        bool resolved = true;
        array<TideSegment> segments;
    }

    int bucket(int value) { return value >= 0 ? value / 8 : -((-value + 7) / 8); }
    string vector_key(const editor::Vector &in v) { return "" + int(v.x) + ":" + int(v.y) + ":" + int(v.z); }
    string pending_tidelines() {
        return "Clean Goo tidelines require exact per-cell final TILES faces and the map-hash-seeded BEE2 random stream.";
    }
    array<TideCandidate> tide_candidates(const editor::VolumeOverlayInput &in input) {
        array<SourceCell> cells;
        for (uint i = 0; i < input.boxes.length(); ++i) {
            const editor::ExportBox box = input.boxes[i];
            int x0 = int(box.minimum.x / 128), y0 = int(box.minimum.y / 128);
            int x1 = int(box.maximum.x / 128), y1 = int(box.maximum.y / 128);
            int z = int((box.maximum.z - 96) / 128);
            for (int x = x0; x < x1; ++x)
                for (int y = y0; y < y1; ++y)
                    cells.insertLast(SourceCell(x, y, z));
        }
        cells.sortAsc();
        array<TideCandidate> result;
        for (uint index = 0; index < cells.length(); ++index) {
            for (int side = 0; side < 4; ++side) {
                TideCandidate candidate;
                candidate.x = cells[index].x; candidate.y = cells[index].y; candidate.z = cells[index].z;
                candidate.nx = side == 0 ? -1 : side == 2 ? 1 : 0;
                candidate.ny = side == 1 ? -1 : side == 3 ? 1 : 0;
                result.insertLast(candidate);
            }
        }
        return result;
    }

    void add_fine_tide(array<TideCandidate> &inout candidates, int x, int y, int z, int nx, int ny) {
        TideCandidate candidate;
        candidate.x = x; candidate.y = y; candidate.z = z;
        candidate.nx = nx; candidate.ny = ny;
        candidates.insertLast(candidate);
    }

    array<TideCandidate> fine_tide_candidates(const editor::VolumeOverlayInput &in input) {
        array<TideCandidate> result;
        for (uint i = 0; i < input.boxes.length(); ++i) {
            const editor::ExportBox box = input.boxes[i];
            if (!box.has_surface) continue;
            int z = int((box.maximum.z - 96) / 128);
            int x0 = int(box.minimum.x / 32), x1 = int(box.maximum.x / 32);
            int y0 = int(box.minimum.y / 32), y1 = int(box.maximum.y / 32);
            for (int x = x0; x < x1; ++x) {
                add_fine_tide(result, x, y0, z, 0, 1);
                add_fine_tide(result, x, y1 - 1, z, 0, -1);
            }
            for (int y = y0; y < y1; ++y) {
                add_fine_tide(result, x0, y, z, 1, 0);
                add_fine_tide(result, x1 - 1, y, z, -1, 0);
            }
        }
        return result;
    }

    editor::Vector fine_tide_probe(const TideCandidate &in c) {
        double x = c.nx != 0 ? c.x * 32 + (c.nx < 0 ? 32 : 0) - c.nx * 64 : c.x * 32 + 64;
        double y = c.ny != 0 ? c.y * 32 + (c.ny < 0 ? 32 : 0) - c.ny * 64 : c.y * 32 + 64;
        return editor::Vector(x, y, c.z * 128 + 64);
    }

    editor::FinalTileQueries export_side_queries(const editor::VolumeOverlayInput &in input) {
        editor::FinalTileQueries result;
        if (input.boxes.length() != 0 && input.boxes[0].emission_units == 32) {
            array<TideCandidate> fine = fine_tide_candidates(input);
            for (uint i = 0; i < fine.length(); ++i) {
                editor::FinalTileProbe probe;
                probe.position = fine_tide_probe(fine[i]);
                probe.normal = editor::Vector(fine[i].nx, fine[i].ny, 0);
                result.probes.insertLast(probe);
            }
            return result;
        }
        array<TideCandidate> candidates = tide_candidates(input);
        for (uint i = 0; i < candidates.length(); ++i) {
            const TideCandidate c = candidates[i];
            editor::FinalTileProbe probe;
            probe.position = editor::Vector(c.x * 128 + 64 - c.nx * 128, c.y * 128 + 64 - c.ny * 128, c.z * 128 + 64);
            probe.normal = editor::Vector(c.nx, c.ny, 0);
            result.probes.insertLast(probe);
        }
        return result;
    }

    TideResolution resolve_fine_tides(const editor::VolumeOverlayInput &in input) {
        TideResolution result;
        array<TideCandidate> candidates = fine_tide_candidates(input);
        if (candidates.length() != input.sides.length()) { result.resolved = false; return result; }
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        for (uint i = 0; i < candidates.length(); ++i) {
            const TideCandidate c = candidates[i];
            const editor::SourceSideFact side = input.sides[i];
            int axis = c.nx != 0 ? 0 : 1, tangent_axis = 1 - axis, sign = c.nx + c.ny;
            const editor::Vector normal(c.nx, c.ny, 0);
            editor::Vector probe = fine_tide_probe(c);
            editor::Vector source((probe.x - 64 + phase.x) / 32, (probe.y - 64 + phase.y) / 32,
                                  (probe.z - 64 + phase.z) / 32);
            if (!side.is_resolved || !(side.normal == normal) || !(side.source_cell == source) ||
                side.quarters.length() != 16) { result.resolved = false; continue; }
            int tangent_cell = axis == 0 ? c.y : c.x;
            int phased_tangent = tangent_cell + (axis == 0 ? input.item.pose.phase_y : input.item.pose.phase_x);
            double plane = axis == 0 ? c.x * 32 + (c.nx < 0 ? 32 : 0) : c.y * 32 + (c.ny < 0 ? 32 : 0);
            TideSegment segment;
            segment.fine = true;
            segment.z = c.z; segment.nx = c.nx; segment.ny = c.ny;
            segment.first_x = c.x; segment.first_y = c.y;
            double center_x = c.x * 32 + 16 + phase.x, center_y = c.y * 32 + 16 + phase.y;
            segment.midpoint = segment.minimum = segment.maximum = -center_x * c.ny + center_y * c.nx;
            bool any_entry = false, complete = true;
            int selected = 0;
            for (uint q = 0; q < side.quarters.length(); ++q) {
                const editor::SourceSideQuarter quarter = side.quarters[q];
                if (int(math::component(quarter.quarter_cell, tangent_axis)) != phased_tangent) continue;
                ++selected;
                if (!quarter.presence_is_resolved) complete = false;
                if (!quarter.has_source_tile_entry) continue;
                any_entry = true;
                if (quarter.faces.length() == 0) complete = false;
                for (uint f = 0; f < quarter.faces.length(); ++f) {
                    const editor::FinalTileFace face = quarter.faces[f];
                    if ((face.kind != "nodraw" && face.kind != "tile") || face.axis != axis || face.sign != sign ||
                        abs(face.plane - plane) > 0.000001 ||
                        (face.is_terrain && !(face.quarter_cell == quarter.quarter_cell))) {
                        complete = false; continue;
                    }
                    editor::Vector minimum = face.minimum, maximum = face.maximum;
                    bool valid = true;
                    for (int coordinate = 0; coordinate < 3; ++coordinate) {
                        double low = math::component(minimum, coordinate), high = math::component(maximum, coordinate);
                        if (coordinate != axis) {
                            double quarter_low = math::component(quarter.quarter_cell, coordinate) * 32 -
                                                 math::component(phase, coordinate);
                            if (low < quarter_low) low = quarter_low;
                            if (high > quarter_low + 32) high = quarter_low + 32;
                            if (high <= low + 0.000001) valid = false;
                        } else if (abs(low - plane) > 0.000001 || abs(high - plane) > 0.000001) valid = false;
                        math::set_component(minimum, coordinate, low / 128);
                        math::set_component(maximum, coordinate, high / 128);
                    }
                    if (!valid) { complete = false; continue; }
                    string key = "" + face.is_terrain + ":" + face.owner + ":" + face.brush + ":" + face.side + ":" +
                                 vector_key(quarter.quarter_cell);
                    if (segment.face_keys.find(key) < 0) {
                        editor::OverlayRegion region;
                        region.minimum = minimum; region.maximum = maximum;
                        segment.regions.insertLast(region);
                        segment.face_keys.insertLast(key);
                    }
                }
            }
            if (selected != 4 || !complete || (any_entry && segment.regions.length() == 0)) {
                result.resolved = false; continue;
            }
            if (any_entry) result.segments.insertLast(segment);
        }
        return result;
    }

    // Clean tideline grouping and per-side provenance: third_party\bee2\src\precomp\tiling.py::generate_goo.
    TideResolution resolve_tides(const editor::VolumeOverlayInput &in input) {
        TideResolution result;
        if (input.boxes.length() == 0) { result.resolved = false; return result; }
        if (input.boxes[0].emission_units == 32) return resolve_fine_tides(input);
        array<TideCandidate> candidates = tide_candidates(input);
        if (candidates.length() != input.sides.length()) { result.resolved = false; return result; }
        array<string> seen_sides;
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        for (uint i = 0; i < candidates.length(); ++i) {
            const TideCandidate c = candidates[i];
            const editor::SourceSideFact side = input.sides[i];
            editor::Vector normal(c.nx, c.ny, 0);
            editor::Vector source(c.x * 4 + input.item.pose.phase_x - c.nx * 4,
                                  c.y * 4 + input.item.pose.phase_y - c.ny * 4,
                                  c.z * 4 + input.item.pose.phase_z);
            int axis = c.nx != 0 ? 0 : 1, sign = c.nx + c.ny;
            if (!side.is_resolved || !(side.normal == normal) || !(side.source_cell == source) ||
                side.quarters.length() != 16) { result.resolved = false; continue; }
            array<string> quarters;
            bool complete = true, any_entry = false;
            for (uint q = 0; q < side.quarters.length(); ++q) {
                const editor::SourceSideQuarter quarter = side.quarters[q];
                editor::Vector relative = quarter.quarter_cell - source;
                int normal_offset = int(math::component(relative, axis));
                int tangent = axis == 0 ? int(relative.y) : int(relative.x);
                int vertical = int(relative.z);
                string key = vector_key(quarter.quarter_cell);
                if (!quarter.presence_is_resolved || normal_offset != (sign > 0 ? 4 : -1) ||
                    tangent < 0 || tangent >= 4 || vertical < 0 || vertical >= 4 || quarters.find(key) >= 0)
                    complete = false;
                quarters.insertLast(key);
                any_entry = any_entry || quarter.has_source_tile_entry;
            }
            if (!complete) { result.resolved = false; continue; }
            string side_key = vector_key(source) + ":" + vector_key(normal);
            if (seen_sides.find(side_key) >= 0) continue;
            seen_sides.insertLast(side_key);
            if (!side.has_source_tile_entry) {
                if (any_entry) result.resolved = false;
                continue;
            }
            int segment = -1;
            for (uint n = 0; n < result.segments.length(); ++n) {
                const TideSegment existing = result.segments[n];
                if (existing.z == c.z && existing.bucket_x == bucket(c.x) && existing.bucket_y == bucket(c.y) &&
                    existing.nx == c.nx && existing.ny == c.ny) { segment = int(n); break; }
            }
            double center_x = c.x * 128 + 64 + phase.x, center_y = c.y * 128 + 64 + phase.y;
            double offset = -center_x * c.ny + center_y * c.nx;
            if (segment < 0) {
                TideSegment entry;
                entry.z = c.z; entry.bucket_x = bucket(c.x); entry.bucket_y = bucket(c.y);
                entry.nx = c.nx; entry.ny = c.ny; entry.first_x = c.x; entry.first_y = c.y;
                entry.midpoint = entry.minimum = entry.maximum = offset;
                result.segments.insertLast(entry); segment = int(result.segments.length()) - 1;
            } else {
                if (offset < result.segments[segment].minimum) result.segments[segment].minimum = offset;
                if (offset > result.segments[segment].maximum) result.segments[segment].maximum = offset;
            }
            bool has_face = false;
            for (uint q = 0; q < side.quarters.length(); ++q) {
                const editor::SourceSideQuarter quarter = side.quarters[q];
                if (!quarter.has_source_tile_entry) continue;
                if (quarter.faces.length() == 0) { result.resolved = false; continue; }
                for (uint f = 0; f < quarter.faces.length(); ++f) {
                    const editor::FinalTileFace face = quarter.faces[f];
                    if ((face.kind != "nodraw" && face.kind != "tile") || face.axis != axis || face.sign != sign ||
                        (face.is_terrain && !(face.quarter_cell == quarter.quarter_cell)) ||
                        abs(math::component(face.minimum, axis) - math::component(face.maximum, axis)) > 0.000001 ||
                        abs(math::component(face.minimum, axis) - face.plane) > 0.000001) {
                        result.resolved = false; continue;
                    }
                    editor::Vector minimum = face.minimum, maximum = face.maximum;
                    bool valid = true;
                    for (int coordinate = 0; coordinate < 3; ++coordinate) {
                        double low = math::component(minimum, coordinate), high = math::component(maximum, coordinate);
                        if (low > high) valid = false;
                        if (coordinate != axis) {
                            double quarter_low = math::component(quarter.quarter_cell, coordinate) * 32 - math::component(phase, coordinate);
                            if (low < quarter_low) low = quarter_low;
                            if (high > quarter_low + 32) high = quarter_low + 32;
                            if (high <= low + 0.000001) valid = false;
                        }
                        math::set_component(minimum, coordinate, low / 128);
                        math::set_component(maximum, coordinate, high / 128);
                    }
                    if (!valid) { result.resolved = false; continue; }
                    string face_key = "" + face.is_terrain + ":" + face.owner + ":" + face.brush + ":" + face.side + ":" +
                                      vector_key(quarter.quarter_cell);
                    if (result.segments[segment].face_keys.find(face_key) < 0) {
                        editor::OverlayRegion region;
                        region.minimum = minimum; region.maximum = maximum;
                        result.segments[segment].regions.insertLast(region);
                        result.segments[segment].face_keys.insertLast(face_key);
                    }
                    has_face = true;
                }
            }
            if (!has_face) result.resolved = false;
        }
        for (uint i = 0; i < result.segments.length(); ++i)
            if (result.segments[i].regions.length() == 0) result.resolved = false;
        return result;
    }

    editor::FloatPairRandomRequests export_overlay_random_queries(const editor::VolumeOverlayInput &in input) {
        editor::FloatPairRandomRequests result;
        TideResolution resolution = resolve_tides(input);
        if (!resolution.resolved) return result;
        for (uint i = 0; i < resolution.segments.length(); ++i) {
            const TideSegment segment = resolution.segments[i];
            editor::FloatPairRandomRequest request;
            request.purpose = "tideline";
            double half = segment.fine ? 16 : 64;
            request.first = segment.minimum - segment.midpoint - half;
            request.second = segment.maximum - segment.midpoint + half;
            request.lower = {0, -36, 28, 28, -36};
            request.upper = {1, -28, 32, 32, -28};
            result.requests.insertLast(request);
        }
        return result;
    }

    editor::VolumeOverlayPlan finish_volume_overlays(const editor::VolumeOverlayInput &in input) {
        editor::VolumeOverlayPlan result;
        if (input.boxes.length() == 0) return result;
        TideResolution resolution = resolve_tides(input);
        if (!resolution.resolved || resolution.segments.length() != input.random.length()) {
            result.diagnostic = pending_tidelines();
            return result;
        }
        for (uint i = 0; i < resolution.segments.length(); ++i) {
            const TideSegment segment = resolution.segments[i];
            const array<int> values = input.random[i].values;
            if (values.length() != 5) {
                result.diagnostic = pending_tidelines();
                return result;
            }
            double half = segment.fine ? 16 : 64;
            double low = segment.minimum - segment.midpoint - half, high = segment.maximum - segment.midpoint + half;
            double width = (high - low) / 128;
            editor::DetailedOverlay overlay;
            overlay.material = resource::material_name("goo.goo:tideline_material");
            double unit = segment.fine ? 32 : 128;
            overlay.origin = editor::Vector(segment.first_x * unit + unit / 2 + unit / 4 * segment.nx,
                                            segment.first_y * unit + unit / 2 + unit / 4 * segment.ny,
                                            segment.z * 128 + 96);
            overlay.normal = editor::Vector(segment.nx, segment.ny, 0);
            overlay.basis_u = editor::Vector(-segment.ny, segment.nx, 0);
            overlay.basis_v = editor::Vector(0, 0, 1);
            overlay.uv = {editor::Vector(low, values[1], 0), editor::Vector(low, values[2], 0),
                          editor::Vector(high, values[3], 0), editor::Vector(high, values[4], 0)};
            overlay.start_u = values[0] != 0 ? 0 : width; overlay.end_u = values[0] != 0 ? width : 0;
            overlay.start_v = 1; overlay.end_v = 0;
            overlay.face = segment.nx != 0 ? (segment.nx < 0 ? 3 : 0) : (segment.ny < 0 ? 4 : 1);
            overlay.regions = segment.regions;
            result.overlays.insertLast(overlay);
        }
        if (result.overlays.length() != 0) result.required_resources.insertLast(resource::engine_path("goo.goo:tideline_material"));
        result.resolved_evidence.insertLast(pending_tidelines());
        return result;
    }
}
