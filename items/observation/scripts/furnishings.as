namespace observation {
    class ValueDistribution {
        int minimum = 0, maximum = 0;
        array<double> weights;

        ValueDistribution() {}
        ValueDistribution(int value) { minimum = value; maximum = value; }
        ValueDistribution(int first, int last) {
            if (first > last) script::fail("Observation value distribution: first exceeds last.");
            minimum = first; maximum = last;
        }
        ValueDistribution(int first, int last, const array<double> &in probabilities) {
            if (first > last || double(last) - double(first) + 1 != double(probabilities.length()))
                script::fail("Observation value distribution: range and weight count must match.");
            double total = 0;
            for (uint index = 0; index < probabilities.length(); ++index) {
                if (!(probabilities[index] >= 0))
                    script::fail("Observation value distribution: weights must be nonnegative.");
                total += probabilities[index];
            }
            if (!(total > 0) || total > 1e100)
                script::fail("Observation value distribution: weight sum must be positive and finite.");
            minimum = first; maximum = last; weights = probabilities;
        }
    }

    class CellOffset {
        int sideways = 0, depth = 0;
        CellOffset() {}
        CellOffset(int x_pos, int y_pos) { sideways = x_pos; depth = y_pos; }
    }

    class FurnishingBounds {
        double min_x = 0, min_y = 0, max_x = 0, max_y = 0;
        FurnishingBounds() {}
        FurnishingBounds(double min_x, double min_y, double max_x, double max_y) {
            this.min_x = min_x; this.min_y = min_y; this.max_x = max_x; this.max_y = max_y;
        }
    }

    class Furnishing {
        int model = 0;
        double sideways = 0, depth = 0, height = 0, yaw = 0, presence = 1;
        ValueDistribution body, animation, yaw_offset, sideways_offset, depth_offset;
        array<CellOffset> occupied;

        Furnishing() {}
        Furnishing(int model_index, double x_pos, double y_pos, double height_units,
                   double yaw_degrees, const ValueDistribution &in bodies,
                   const ValueDistribution &in animations = ValueDistribution(-2),
                   double presence_chance = 1, const array<CellOffset> &in occupied_cells = {},
                   const ValueDistribution &in yaw_variation = ValueDistribution(0),
                   const ValueDistribution &in sideways_variation = ValueDistribution(0),
                   const ValueDistribution &in depth_variation = ValueDistribution(0)) {
            if (!(presence_chance >= 0 && presence_chance <= 1))
                script::fail("Observation furnishing presence must be between zero and one.");
            model = model_index; sideways = x_pos; depth = y_pos;
            height = height_units; yaw = yaw_degrees; presence = presence_chance;
            body = bodies; animation = animations; yaw_offset = yaw_variation; sideways_offset = sideways_variation;
            depth_offset = depth_variation;
            occupied = occupied_cells;
        }
    }

    class PatternCell {
        int sideways = 0, depth = 0;
        array<Furnishing> furnishings;
        PatternCell() {}
        PatternCell(int x_pos, int y_pos, const array<Furnishing> &in contents) {
            sideways = x_pos; depth = y_pos; furnishings = contents;
        }
    }

    enum FurniturePatternGroup {
        PATTERN_UNGROUPED,
        PATTERN_DESK
    }

    class FurniturePattern {
        double weight = 1;
        array<PatternCell> cells;
        FurniturePatternGroup group = PATTERN_UNGROUPED;
        FurniturePattern() {}
        FurniturePattern(double chance_weight, const array<PatternCell> &in occupied_cells,
                         FurniturePatternGroup neighbor_group = PATTERN_UNGROUPED) {
            if (!(chance_weight >= 0 && chance_weight <= 1e50) || occupied_cells.length() == 0)
                script::fail("Observation pattern requires nonnegative weight and occupied cells.");
            weight = chance_weight; cells = occupied_cells; group = neighbor_group;
            int minimum = cells[0].sideways;
            for (uint index = 1; index < cells.length(); ++index)
                if (cells[index].sideways < minimum) minimum = cells[index].sideways;
            for (uint index = 0; index < cells.length(); ++index) cells[index].sideways -= minimum;
        }
    }

    uint furnishing_hash(uint value) {
        value ^= value >> 16;
        value *= 0x7feb352d;
        value ^= value >> 15;
        value *= 0x846ca68b;
        value ^= value >> 16;
        return value;
    }

    double random_fraction(uint value) { return double(value) / 4294967296.0; }

    int choose_value(const ValueDistribution &in distribution, uint random) {
        if (distribution.weights.length() == 0)
            return int(double(distribution.minimum) +
                       floor(random_fraction(random) * (double(distribution.maximum) - double(distribution.minimum) + 1)));
        double total = 0;
        for (uint index = 0; index < distribution.weights.length(); ++index)
            total += distribution.weights[index];
        double choice = random_fraction(random) * total;
        int last_positive = distribution.minimum;
        for (uint index = 0; index < distribution.weights.length(); ++index) {
            if (distribution.weights[index] > 0) last_positive = distribution.minimum + int(index);
            choice -= distribution.weights[index];
            if (choice < 0) return distribution.minimum + int(index);
        }
        return last_positive;
    }

    int pattern_width(const FurniturePattern &in pattern) {
        int width = 0;
        for (uint index = 0; index < pattern.cells.length(); ++index) {
            PatternCell cell = pattern.cells[index];
            if (cell.sideways < 0 || cell.depth < 0 || cell.depth > 1)
                script::fail("Observation pattern cells must use nonnegative columns and two depth rows.");
            if (cell.sideways + 1 > width) width = cell.sideways + 1;
            for (uint previous = 0; previous < index; ++previous)
                if (pattern.cells[previous].sideways == cell.sideways && pattern.cells[previous].depth == cell.depth)
                    script::fail("Observation pattern claims a cell twice.");
            for (uint model = 0; model < cell.furnishings.length(); ++model)
                for (uint part = 0; part < cell.furnishings[model].occupied.length(); ++part) {
                    CellOffset offset = cell.furnishings[model].occupied[part];
                    bool claimed = false;
                    for (uint other = 0; other < pattern.cells.length(); ++other)
                        if (pattern.cells[other].sideways == cell.sideways + offset.sideways &&
                            pattern.cells[other].depth == cell.depth + offset.depth) claimed = true;
                    if (!claimed) script::fail("Observation furnishing occupies an unclaimed pattern cell.");
                }
        }
        return width;
    }

    int region_width(const array<FurniturePattern> &in patterns) {
        int width = 16;
        for (uint index = 0; index < patterns.length(); ++index) {
            int pattern_columns = pattern_width(patterns[index]);
            if (pattern_columns > width) width = pattern_columns;
        }
        return width;
    }

    bool pattern_empty(const FurniturePattern &in pattern) {
        for (uint index = 0; index < pattern.cells.length(); ++index)
            if (pattern.cells[index].furnishings.length() != 0) return false;
        return true;
    }

    bool pattern_fits(const FurniturePattern &in pattern, int width, int column, int row,
                      const array<int64> &in slots, bool &out repeats, int pattern_index,
                      const array<bool> &in empty_patterns) {
        bool covers_first = false;
        repeats = false;
        for (uint index = 0; index < pattern.cells.length(); ++index) {
            int sideways = pattern.cells[index].sideways, depth = pattern.cells[index].depth;
            int x = column + sideways;
            int slot = x * 2 + depth;
            if (x >= width || slots[slot * 2] != -1) return false;
            if (x == column && depth == row) covers_first = true;
            int before = x > 0 ? int(slots[((x - 1) * 2 + depth) * 2]) : -1;
            int after = x + 1 < width ? int(slots[((x + 1) * 2 + depth) * 2]) : -1;
            int across = int(slots[(x * 2 + 1 - depth) * 2]);
            if (before == pattern_index || after == pattern_index || across == pattern_index) repeats = true;
            if (empty_patterns[pattern_index] &&
                ((before >= 0 && empty_patterns[before]) || (after >= 0 && empty_patterns[after]) ||
                 (across >= 0 && empty_patterns[across]))) repeats = true;
        }
        return covers_first;
    }

    bool has_neighboring_group(const FurniturePattern &in pattern, int width, int column,
                               const array<int64> &in slots, const array<FurniturePattern> &in patterns) {
        if (pattern.group == PATTERN_UNGROUPED) return false;
        for (uint index = 0; index < pattern.cells.length(); ++index) {
            int x = column + pattern.cells[index].sideways;
            for (int neighbor_x = x - 1; neighbor_x <= x + 1; ++neighbor_x) {
                if (neighbor_x < 0 || neighbor_x >= width) continue;
                for (int depth = 0; depth < 2; ++depth) {
                    if (neighbor_x == x && depth == pattern.cells[index].depth) continue;
                    int neighbor = int(slots[(neighbor_x * 2 + depth) * 2]);
                    if (neighbor >= 0 && patterns[neighbor].group == pattern.group) return true;
                }
            }
        }
        return false;
    }

    array<int64>@ generate_pattern_region(const array<int64> &in key) {
        array<FurniturePattern> patterns = furniture_patterns();
        int width = region_width(patterns);
        array<int> widths;
        array<bool> empty_patterns;
        array<int> starting_rows;
        for (uint index = 0; index < patterns.length(); ++index) {
            int columns = pattern_width(patterns[index]);
            widths.insertLast(columns);
            empty_patterns.insertLast(pattern_empty(patterns[index]));
            int rows = 0;
            for (uint cell = 0; cell < patterns[index].cells.length(); ++cell) {
                int sideways = patterns[index].cells[cell].sideways;
                int mask = 1 << patterns[index].cells[cell].depth;
                if (sideways == 0) rows |= mask;
            }
            starting_rows.insertLast(rows);
        }
        array<int64>@ slots = array<int64>(width * 4, -1);
        array<int> pattern_ends(patterns.length(), 0);
        uint seed = 0x64f172cb;
        for (uint index = 0; index < key.length(); ++index)
            seed = furnishing_hash(seed ^ uint(key[index]) ^ furnishing_hash(uint(uint64(key[index]) >> 32)));
        for (int column = 0; column < width; ++column) {
            for (int row = 0; row < 2; ++row) {
                if (slots[(column * 2 + row) * 2] != -1) continue;
                array<int> eligible;
                array<bool> repeated;
                array<double> weights;
                bool has_alternative = false;
                for (uint index = 0; index < patterns.length(); ++index) {
                    if (patterns[index].weight == 0 || column < pattern_ends[index]) continue;
                    if ((starting_rows[index] & (1 << row)) == 0) continue;
                    bool repeats = false;
                    if (!pattern_fits(patterns[index], width, column, row,
                                      slots, repeats, int(index), empty_patterns))
                        continue;
                    eligible.insertLast(int(index));
                    repeated.insertLast(repeats);
                    double weight = patterns[index].weight;
                    if (has_neighboring_group(patterns[index], width, column, slots, patterns)) weight *= .25;
                    weights.insertLast(weight);
                    if (!repeats) has_alternative = true;
                }
                double total = 0;
                for (uint index = 0; index < eligible.length(); ++index)
                    if (!has_alternative || !repeated[index]) total += weights[index];
                if (!(total > 0) || total > 1e100)
                    script::fail("Observation patterns need an eligible single-cell pattern for each row.");
                double choice = random_fraction(furnishing_hash(seed ^ uint(column * 2 + row))) * total;
                int selected = -1;
                for (uint index = 0; index < eligible.length(); ++index) {
                    if (has_alternative && repeated[index]) continue;
                    selected = eligible[index];
                    choice -= weights[index];
                    if (choice < 0) break;
                }
                int pattern_index = selected;
                int columns = widths[pattern_index];
                pattern_ends[pattern_index] = column + columns;
                for (uint index = 0; index < patterns[pattern_index].cells.length(); ++index) {
                    int sideways = patterns[pattern_index].cells[index].sideways;
                    int depth = patterns[pattern_index].cells[index].depth;
                    int x = column + sideways;
                    int slot = (x * 2 + depth) * 2;
                    slots[slot] = pattern_index;
                    slots[slot + 1] = int(index);
                }
            }
        }
        return slots;
    }
}
