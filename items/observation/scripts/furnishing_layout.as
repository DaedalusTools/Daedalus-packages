namespace observation {
    // Additional furnishing indices start at 18, in registration order.
    enum FurnishingModel {
        DRAWER_EMPLOYEE = 5,
        OFFICE_DESKS = 18,
        OFFICE_CABINETS = 19,
        OFFICE_BENCHES = 20,
        STRAIGHT_DESK = 21,
        SWIVEL_CHAIR = 22,
        BLUE_ARMCHAIR = 23,
        BLUE_TRASHCAN = 24
    }

    enum OfficeDeskArrangement {
        DESK_FURNISHED = 0,
        DESK_BARE = 1,
        DESK_TYPING = 2,
        DESK_QUIT = 3,
        DESK_TURRET = 4,
        DESK_FURNISHED_MIRRORED = 5,
        DESK_BARE_MIRRORED = 6,
        DESK_TYPING_MIRRORED = 7,
        DESK_QUIT_MIRRORED = 8,
        DESK_TURRET_MIRRORED = 9,
        DESK_STATIONARY_EMPLOYEE = 10
    }

    enum StraightDeskArrangement {
        STRAIGHT_DESK_TYPING = 0,
        STRAIGHT_DESK_TYPING_MIRRORED = 1,
        STRAIGHT_DESK_ONLY = 2,
        STRAIGHT_DESK_STATIONARY_EMPLOYEE = 3
    }

    enum SwivelChairArrangement {
        SWIVEL_CHAIR_EMPTY = 0,
        SWIVEL_CHAIR_EMPLOYEE_PUSHING = 1
    }

    enum OfficeCabinetArrangement {
        CABINET_A = 0,
        CABINET_B = 1
    }

    enum OfficeBenchArrangement {
        BENCH_EMPTY = 0,
        BENCH_COFFEE = 1,
        BENCH_SEATED = 2,
        BENCH_COFFEE_MIRRORED = 3,
        BENCH_SEATED_MIRRORED = 4
    }

    // Conservative horizontal hulls from the registered models' studio headers, in Source units.
    FurnishingBounds furnishing_bounds(int model) {
        if (model == OFFICE_DESKS) return FurnishingBounds(-101, -93, 83, 93);
        if (model == OFFICE_CABINETS) return FurnishingBounds(-15, -14, 15, 14);
        if (model == OFFICE_BENCHES) return FurnishingBounds(-19, -87, 30, 87);
        if (model == STRAIGHT_DESK) return FurnishingBounds(-21, -67, 71, 67);
        if (model == SWIVEL_CHAIR) return FurnishingBounds(-23, -41, 45, 21);
        if (model == BLUE_ARMCHAIR) return FurnishingBounds(-21, -22, 21, 22);
        if (model == BLUE_TRASHCAN) return FurnishingBounds(-11, -15, 11, 15);
        if (model == DRAWER_EMPLOYEE) return FurnishingBounds(-30, -37, 30, 35);
        script::fail("Observation furnishing is missing doorway clearance bounds.");
        return FurnishingBounds();
    }

    void add_extra_furnishing_assets(editor::Variant &inout variant) {
        variant.models.insertLast(editor::Asset("observation:office_desks"));
        variant.models.insertLast(editor::Asset("observation:office_cabinets"));
        variant.models.insertLast(editor::Asset("observation:office_benches"));
        variant.models.insertLast(editor::Asset("observation:straight_desk"));
        variant.models.insertLast(editor::Asset("observation:swivel_chair"));
        variant.models.insertLast(editor::Asset("observation:office_armchair_blue"));
        variant.models.insertLast(editor::Asset("observation:office_trashcan_blue"));
    }

    // Sequence names and body arrangements come from the packaged Source models.
    // Add mappings here when registering models with animated bodygroups.
    int furnishing_animated_sequence(int model, int body) {
        if (model == OFFICE_DESKS && (body == DESK_TYPING || body == DESK_TYPING_MIRRORED)) return 1;
        if (model == OFFICE_BENCHES && (body == BENCH_COFFEE || body == BENCH_COFFEE_MIRRORED)) return 1;
        if (model == STRAIGHT_DESK && (body == STRAIGHT_DESK_TYPING || body == STRAIGHT_DESK_TYPING_MIRRORED)) return 1;
        return -1;
    }

    ValueDistribution office_desk_arrangements() {
        return ValueDistribution(first: DESK_FURNISHED, last: DESK_STATIONARY_EMPLOYEE,
                                 probabilities: {100, 100, 25, 0, 2, 0, 0, 0, 0, 0, 25});
    }

    Furnishing window_employee(double x_pos, double y_pos, int first_offset = -27, int last_offset = 40,
                               int first_depth_offset = -8, int last_depth_offset = 24) {
        return Furnishing(model_index: DRAWER_EMPLOYEE, x_pos: x_pos, y_pos: y_pos, height_units: 0,
                          yaw_degrees: 0, bodies: ValueDistribution(value: 0),
                          animations: ValueDistribution(first: 0, last: 2, probabilities: {3, 1, 1}),
                          presence_chance: 0.5,
                          sideways_variation: ValueDistribution(first: first_offset, last: last_offset),
                          depth_variation: ValueDistribution(first: first_depth_offset, last: last_depth_offset));
    }

    Furnishing office_employee(double x_pos, double y_pos) {
        return Furnishing(model_index: DRAWER_EMPLOYEE, x_pos: x_pos, y_pos: y_pos, height_units: 0,
                          yaw_degrees: 0, bodies: ValueDistribution(value: 0),
                          animations: ValueDistribution(value: 0), presence_chance: 0.5,
                          yaw_variation: ValueDistribution(first: 0, last: 359),
                          sideways_variation: ValueDistribution(first: -40, last: 40));
    }

    array<FurniturePattern> furniture_patterns() {
        // Offsets are 128u cells across the window and from front to back.
        // Only listed cells are claimed; gaps remain available to other patterns.
        // Instances of the same pattern cannot overlap across gaps. Weights are relative.
        // Patterns are not mirrored automatically; author mirrored layouts separately.
        // Patterns in the same neighbor group are less likely beside one another.
        // Each row needs an eligible single-cell pattern, which may contain no furniture.
        // Furnishing offsets are Source units from the center of their cell.
        // Animation -2 selects the model's automatic animation; -1 disables it.
        // Yaw, sideways and depth variations are seeded integer offsets from the authored values.
        // Optional presence and body/animation distributions vary per model. Explicit occupied
        // offsets describe additional claimed cells that must be visible to show that model.
        return {
            // empty
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {})
            }),
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {})
            }),
            FurniturePattern(chance_weight: 45, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {window_employee(0, -32)})
            }),
            FurniturePattern(chance_weight: 45, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {office_employee(0, 0)})
            }),

            // swivel chair patterns
            FurniturePattern(chance_weight: 35, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: SWIVEL_CHAIR, x_pos: 32, y_pos: 32, height_units: 0, yaw_degrees: -90,
                               bodies: ValueDistribution(first: SWIVEL_CHAIR_EMPTY, last: SWIVEL_CHAIR_EMPTY),
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    window_employee(-24, -48, -4, 16, 0, 16)
                })
            }),
            FurniturePattern(chance_weight: 5, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: SWIVEL_CHAIR, x_pos: 32, y_pos: 32, height_units: 0, yaw_degrees: -90,
                               bodies: ValueDistribution(first: 1, last: 1),
                               animations: ValueDistribution(first: 1, last: 1),
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    window_employee(-24, -48, -4, 16, 0, 16)
                })
            }),

            // straight desk patterns
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: STRAIGHT_DESK, x_pos: 0, y_pos: 64, height_units: 0, yaw_degrees: 90,
                               bodies: ValueDistribution(first: STRAIGHT_DESK_TYPING, last: STRAIGHT_DESK_STATIONARY_EMPLOYEE))
                }),
                PatternCell(x_pos: 0, y_pos: 1, contents: {}),
                PatternCell(x_pos: 1, y_pos: 0, contents: {
                    Furnishing(model_index: STRAIGHT_DESK, x_pos: 0, y_pos: 64, height_units: 0, yaw_degrees: -90,
                               bodies: ValueDistribution(first: STRAIGHT_DESK_TYPING, last: STRAIGHT_DESK_STATIONARY_EMPLOYEE))
                }),
                PatternCell(x_pos: 1, y_pos: 1, contents: {})
            }, neighbor_group: PATTERN_DESK),
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: STRAIGHT_DESK, x_pos: 0, y_pos: 16, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(first: STRAIGHT_DESK_TYPING, last: STRAIGHT_DESK_STATIONARY_EMPLOYEE))
                })
            }, neighbor_group: PATTERN_DESK),

            // office desk patterns
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: OFFICE_DESKS, x_pos: 0, y_pos: 16, height_units: 0, yaw_degrees: -90,
                               bodies: office_desk_arrangements())
                }),
                PatternCell(x_pos: 3, y_pos: 0, contents: {
                    Furnishing(model_index: OFFICE_DESKS, x_pos: 0, y_pos: 16, height_units: 0, yaw_degrees: 0,
                               bodies: office_desk_arrangements())
                })
            }, neighbor_group: PATTERN_DESK),
            FurniturePattern(chance_weight: 100, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_DESKS, x_pos: 0, y_pos: 16, height_units: 0, yaw_degrees: 90,
                               bodies: office_desk_arrangements())
                })
            }, neighbor_group: PATTERN_DESK),
            FurniturePattern(chance_weight: 20, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 0, contents: {
                    Furnishing(model_index: OFFICE_DESKS, x_pos: 64, y_pos: 64, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: DESK_QUIT),
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0), CellOffset(x_pos: 0, y_pos: 1),
                                                CellOffset(x_pos: 1, y_pos: 1)})
                }),
                PatternCell(x_pos: 1, y_pos: 0, contents: {}),
                PatternCell(x_pos: 0, y_pos: 1, contents: {}),
                PatternCell(x_pos: 1, y_pos: 1, contents: {})
            }, neighbor_group: PATTERN_DESK),

            // office bench patterns
            FurniturePattern(chance_weight: 100.0 / 3.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_BENCHES, x_pos: 20, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(first: BENCH_EMPTY, last: BENCH_SEATED_MIRRORED),
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)})
                }),
                PatternCell(x_pos: 1, y_pos: 1, contents: {
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: 37, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.3,
                               occupied_cells: {CellOffset(x_pos: -1, y_pos: 0)},
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: -8, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.5,
                               occupied_cells: {CellOffset(x_pos: -1, y_pos: 0)})
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 3.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_BENCHES, x_pos: 64, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(first: BENCH_EMPTY, last: BENCH_SEATED_MIRRORED),
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)}),
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: -41, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.2,
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)},
                               yaw_variation: ValueDistribution(first: -2, last: 2))
                }),
                PatternCell(x_pos: 1, y_pos: 1, contents: {
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: 41, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.2,
                               occupied_cells: {CellOffset(x_pos: -1, y_pos: 0)},
                               yaw_variation: ValueDistribution(first: -2, last: 2))
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 3.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_BENCHES, x_pos: 108, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(first: BENCH_EMPTY, last: BENCH_SEATED_MIRRORED),
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)}),
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: -37, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.3,
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)},
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 8, y_pos: 40, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.5,
                               occupied_cells: {CellOffset(x_pos: 1, y_pos: 0)})
                }),
                PatternCell(x_pos: 1, y_pos: 1, contents: {})
            }),

            // blue armchair patterns
            FurniturePattern(chance_weight: 25, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: 0, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0),
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 46, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 25, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: -30, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0),
                               yaw_variation: ValueDistribution(first: -15, last: 15)),
                    Furnishing(model_index: BLUE_ARMCHAIR, x_pos: 30, y_pos: 36, height_units: 0, yaw_degrees: 0,
                               bodies: ValueDistribution(value: 0),
                               yaw_variation: ValueDistribution(first: -15, last: 15))
                })
            }),

            // office cabinet patterns
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: -13.75, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_A)),
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: 13.75, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 46, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: 46.75, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_A)),
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: 19.25, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: -16, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: 18, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: -25, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5),
                    office_employee(0, -35)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: 48, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 12, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: -46.75, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_A)),
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: -19.25, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 16, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: -18, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_B)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: 25, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            }),
            FurniturePattern(chance_weight: 100.0 / 7.0, occupied_cells: {
                PatternCell(x_pos: 0, y_pos: 1, contents: {
                    Furnishing(model_index: OFFICE_CABINETS, x_pos: -48, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: CABINET_A)),
                    Furnishing(model_index: BLUE_TRASHCAN, x_pos: -12, y_pos: 40, height_units: 0,
                               yaw_degrees: 0, bodies: ValueDistribution(value: 0), presence_chance: 0.5)
                })
            })
        };
    }
}
