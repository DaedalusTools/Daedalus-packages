namespace security_camera_monitor {
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        if (input.purpose == "monitor_sliding_covers") return finish_sliding_covers(input);
        return finish_retro_cover(input);
    }
}
