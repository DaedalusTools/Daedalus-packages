// Timer controls step through 0 (off) and 3 to 30 seconds.
int step_delay(int delay, bool increase) {
    if (increase)
        return delay < 3 ? 3 : delay < 30 ? delay + 1 : delay;
    return delay <= 3 ? 0 : delay - 1;
}

bool is_valid_delay(int64 delay) {
    return delay == 0 || (delay >= 3 && delay <= 30);
}
