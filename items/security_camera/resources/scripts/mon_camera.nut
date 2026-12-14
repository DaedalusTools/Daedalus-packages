// Cycles through active cameras.
// Values injected by comp_scriptvar_setter:
// CAM_NUM = int (Number of cameras in the map)
// CAM_ACTIVE = [bool] (For each camera, if it starts on/is on)
// CAM_ACTIVE_NUM = int (Total number of enabled cams)
// CAM_IDLE = Vector (Position in the arrival/departure transition)
// CAM_LOC = [Vector] (For each camera, the location it is at)
// CAM_ANGLES = [Vector] (For each camera, the pitch, yaw, and zero roll)

cur_ind <- 0;

function CamToggle(index) {
	// Unused, for old logic.
	if (CAM_ACTIVE[index]) {
		CamDisable(index);
	} else {
		CamEnable(index);
	}
}

function CamDisable(index) {
	if (!CAM_ACTIVE[index]) {
		return;
	}
	CAM_ACTIVE[index] = 0;
	CAM_ACTIVE_NUM--;
	if(CAM_ACTIVE_NUM == 0) {
		// The arrival/departure transition has a toolsblack surface.
		self.SetAbsOrigin(CAM_IDLE);
		self.SetAngles(0, 90, 0);
	}
}

function CamEnable(index) {
	if (CAM_ACTIVE[index]) {
		return;
	}
	CAM_ACTIVE[index] = 1;
	CAM_ACTIVE_NUM++;
	// Skip to that camera.
	cur_ind = index;
	set_camera();
}

function Think() {
	// Return 2.0 = run every 2 seconds.
	if (CAM_ACTIVE_NUM == 0) {
		// No active cameras to switch, we're already at the target location.
		return 2.0;
	}
	
	// Limit the number of jumps to the number of cameras...
	for(local i = 0; i < CAM_NUM; i++) {
		cur_ind++;
		if (cur_ind == CAM_NUM) {
			// Just loop around..
			cur_ind = 0;
		}
		if(CAM_ACTIVE[cur_ind]) {
			// Skip inactive cameras..
			set_camera();
			return 2.0;
		}
	}
	
	return 2.0;
}

function set_camera() {
	self.SetAbsOrigin(CAM_LOC[cur_ind]);
	local ang = CAM_ANGLES[cur_ind];
	self.SetAngles(ang.x, ang.y, 0);
}
