#!/usr/bin/env python3
"""Maps all 212 Atlet exercises to verified yuhonas/free-exercise-db (Unlicense) start/end images,
downloads & optimizes them to 560x373 JPEGs in docs/media/exercises/, and updates exercises.json."""
import concurrent.futures
import json
import os
import subprocess
import tempfile
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXERCISES_PATHS = [
    os.path.join(ROOT, "docs", "data", "exercises.json"),
    os.path.join(ROOT, "Atlet", "Resources", "SeedData", "exercises.json"),
]
MEDIA_DIR = os.path.join(ROOT, "docs", "media", "exercises")
MAP_OUT = os.path.join(ROOT, "docs", "data", "exercise_media_map.json")

# Exact curated 1-to-1 mapping from our 212 exercise IDs to free-exercise-db IDs
CURATED_MAP = {
    # Chest
    "bench_press_barbell": "Barbell_Bench_Press_-_Medium_Grip",
    "incline_bench_barbell": "Barbell_Incline_Bench_Press_-_Medium_Grip",
    "decline_bench_barbell": "Decline_Barbell_Bench_Press",
    "bench_press_dumbbell": "Dumbbell_Bench_Press",
    "incline_bench_dumbbell": "Incline_Dumbbell_Press",
    "neutral_grip_db_press": "Dumbbell_Bench_Press_with_Neutral_Grip",
    "dumbbell_fly_flat": "Dumbbell_Flyes",
    "dumbbell_fly_incline": "Incline_Dumbbell_Flyes",
    "machine_chest_press": "Machine_Bench_Press",
    "incline_machine_chest_press": "Leverage_Incline_Chest_Press",
    "pec_deck_fly": "Butterfly",
    "cable_crossover_high": "Cable_Crossover",
    "cable_crossover_low": "Low_Cable_Crossover",
    "cable_chest_press": "Standing_Cable_Chest_Press",
    "push_up_classic": "Pushups",
    "push_up_incline_hands": "Incline_Push-Up",
    "push_up_decline_feet": "Decline_Push-Up",
    "dips_chest_lean": "Dips_-_Chest_Version",

    # Lats
    "pull_up_overhand": "Pullups",
    "pull_up_neutral": "V-Bar_Pullup",
    "chin_up_underhand": "Chin-Up",
    "assisted_pull_up_band": "Band_Assisted_Pull-Up",
    "assisted_pull_up_machine": "Pullups",
    "lat_pulldown_wide": "Wide-Grip_Lat_Pulldown",
    "lat_pulldown_neutral": "V-Bar_Pulldown",
    "lat_pulldown_underhand": "Underhand_Cable_Pulldowns",
    "single_arm_lat_pulldown": "One_Arm_Lat_Pulldown",
    "straight_arm_pulldown": "Straight-Arm_Pulldown",
    "dumbbell_pullover": "Bent-Arm_Dumbbell_Pullover",
    "one_arm_dumbbell_row": "One-Arm_Dumbbell_Row",
    "barbell_bent_over_row": "Bent_Over_Barbell_Row",
    "pendlay_row_barbell": "Reverse_Grip_Bent-Over_Rows",
    "machine_high_row": "Leverage_High_Row",
    "band_lat_pulldown": "Band_Assisted_Pull-Up",

    # Upper Back
    "seated_cable_row_neutral": "Seated_Cable_Rows",
    "seated_cable_row_wide": "Elevated_Cable_Rows",
    "chest_supported_db_row": "Dumbbell_Incline_Row",
    "t_bar_row_chest_supported": "Lying_T-Bar_Row",
    "t_bar_row_free": "T-Bar_Row_with_Handle",
    "machine_seated_row": "Leverage_Iso_Row",
    "inverted_row_bar": "Inverted_Row",
    "barbell_seal_row": "Lying_Cambered_Barbell_Row",
    "barbell_shrugs": "Barbell_Shrug",
    "dumbbell_shrugs": "Dumbbell_Shrug",
    "cable_face_pull_high_trap": "Face_Pull",
    "kelso_shrugs_db": "Middle_Back_Shrug",
    "band_seated_row": "Seated_Cable_Rows",
    "band_pull_apart": "Band_Pull_Apart",
    "rack_pull_mid_shin": "Rack_Pulls",

    # Front Delts
    "overhead_press_barbell": "Standing_Military_Press",
    "seated_barbell_press": "Seated_Barbell_Military_Press",
    "seated_dumbbell_press": "Seated_Dumbbell_Press",
    "standing_dumbbell_press": "Standing_Dumbbell_Press",
    "arnold_press_dumbbell": "Arnold_Dumbbell_Press",
    "machine_shoulder_press": "Leverage_Shoulder_Press",
    "landmine_press_single": "Single-Arm_Linear_Jammer",
    "front_raise_dumbbell": "Front_Dumbbell_Raise",
    "front_raise_cable": "Front_Cable_Raise",
    "front_raise_barbell": "Front_Plate_Raise",
    "pike_push_up": "Handstand_Push-Ups",
    "band_overhead_press": "Shoulder_Press_-_With_Bands",

    # Side Delts
    "lateral_raise_dumbbell": "Side_Lateral_Raise",
    "seated_lateral_raise_db": "Seated_Side_Lateral_Raise",
    "leaning_db_lateral_raise": "One-Arm_Side_Laterals",
    "cable_lateral_raise_single": "Standing_Low-Pulley_Deltoid_Raise",
    "cable_lateral_raise_behind": "Bent_Over_Low-Pulley_Side_Lateral",
    "machine_lateral_raise": "Cable_Seated_Lateral_Raise",
    "upright_row_ez_wide": "Upright_Barbell_Row",
    "upright_row_cable_rope": "Upright_Cable_Row",
    "upright_row_dumbbell": "Standing_Dumbbell_Upright_Row",
    "lu_raises_dumbbell": "Side_Laterals_to_Front_Raise",
    "band_lateral_raise": "Lateral_Raise_-_With_Bands",
    "y_raise_incline_db": "Dumbbell_Scaption",

    # Rear Delts
    "rear_delt_fly_dumbbell": "Seated_Bent-Over_Rear_Delt_Raise",
    "rear_delt_chest_supported": "Dumbbell_Lying_Rear_Lateral_Raise",
    "reverse_pec_deck": "Reverse_Machine_Flyes",
    "cable_face_pull_rope": "Face_Pull",
    "cable_rear_delt_crossover": "Cable_Rear_Delt_Fly",
    "single_arm_cable_rear_fly": "Cable_Rope_Rear-Delt_Rows",
    "rear_delt_barbell_row": "Barbell_Rear_Delt_Row",
    "rear_delt_machine_row": "Reverse_Flyes",
    "band_face_pull": "Back_Flyes_-_With_Bands",
    "band_reverse_fly": "Band_Pull_Apart",
    "prone_w_raise": "Lying_Rear_Delt_Raise",
    "cable_external_rotation": "External_Rotation_with_Cable",

    # Biceps
    "barbell_curl_straight": "Barbell_Curl",
    "ez_bar_curl": "EZ-Bar_Curl",
    "preacher_curl_ez": "Preacher_Curl",
    "dumbbell_curl_standing": "Dumbbell_Alternate_Bicep_Curl",
    "incline_dumbbell_curl": "Incline_Dumbbell_Curl",
    "hammer_curl_dumbbell": "Hammer_Curls",
    "concentration_curl_db": "Concentration_Curls",
    "spider_curl_db": "Spider_Curl",
    "cable_curl_straight": "Standing_Biceps_Cable_Curl",
    "cable_hammer_curl_rope": "Cable_Hammer_Curls_-_Rope_Attachment",
    "bayesian_cable_curl": "Standing_One-Arm_Cable_Curl",
    "machine_bicep_curl": "Machine_Bicep_Curl",
    "machine_preacher_curl": "Machine_Preacher_Curls",
    "pelican_curl_bodyweight": "Chin-Up",
    "band_bicep_curl": "Close-Grip_EZ-Bar_Curl_with_Band",

    # Triceps
    "close_grip_bench_barbell": "Close-Grip_Barbell_Bench_Press",
    "skull_crusher_ez": "EZ-Bar_Skullcrusher",
    "jm_press_barbell": "JM_Press",
    "overhead_db_tricep_ext": "Standing_Dumbbell_Triceps_Extension",
    "dumbbell_skull_crusher": "Lying_Dumbbell_Tricep_Extension",
    "dumbbell_tricep_kickback": "Tricep_Dumbbell_Kickback",
    "cable_tricep_pushdown_rope": "Triceps_Pushdown_-_Rope_Attachment",
    "cable_tricep_pushdown_bar": "Triceps_Pushdown",
    "cable_overhead_tricep_rope": "Triceps_Overhead_Extension_with_Rope",
    "single_arm_cable_pushdown": "Cable_One_Arm_Tricep_Extension",
    "dips_tricep_upright": "Dips_-_Triceps_Version",
    "machine_tricep_dip": "Dip_Machine",
    "machine_tricep_extension": "Machine_Triceps_Extension",
    "diamond_push_up": "Push-Ups_-_Close_Triceps_Position",
    "band_tricep_pushdown": "Band_Skull_Crusher",

    # Forearms
    "barbell_wrist_curl": "Palms-Up_Barbell_Wrist_Curl_Over_A_Bench",
    "barbell_reverse_wrist_curl": "Palms-Down_Wrist_Curl_Over_A_Bench",
    "reverse_barbell_curl": "Reverse_Barbell_Curl",
    "dumbbell_wrist_curl": "Palms-Up_Dumbbell_Wrist_Curl_Over_A_Bench",
    "zottman_curl_db": "Zottman_Curl",
    "farmers_walk_db": "Farmers_Walk",
    "dead_hang_bar": "One_Handed_Hang",
    "cable_wrist_curl": "Cable_Wrist_Curl",
    "machine_grip_squeeze": "Standing_Olympic_Plate_Hand_Squeeze",
    "band_wrist_extension": "Palms-Down_Dumbbell_Wrist_Curl_Over_A_Bench",

    # Quads
    "back_squat_barbell": "Barbell_Full_Squat",
    "front_squat_barbell": "Front_Barbell_Squat",
    "pause_squat_barbell": "Barbell_Squat",
    "goblet_squat_db": "Goblet_Squat",
    "bulgarian_split_squat_db": "Split_Squat_with_Dumbbells",
    "walking_lunges_db": "Dumbbell_Lunges",
    "reverse_lunge_db": "Dumbbell_Rear_Lunge",
    "step_up_dumbbell": "Dumbbell_Step_Ups",
    "leg_press_45": "Leg_Press",
    "hack_squat_machine": "Hack_Squat",
    "pendulum_squat_machine": "Lying_Machine_Squat",
    "leg_extension_machine": "Leg_Extensions",
    "smith_squat_quad": "Smith_Machine_Squat",
    "cable_goblet_squat": "Goblet_Squat",
    "sissy_squat_bodyweight": "Weighted_Sissy_Squat",
    "bodyweight_squat": "Bodyweight_Squat",
    "split_squat_bodyweight": "Split_Squats",
    "band_squat_high_rep": "Squats_-_With_Bands",

    # Hamstrings
    "romanian_deadlift_barbell": "Romanian_Deadlift",
    "stiff_leg_deadlift_barbell": "Stiff-Legged_Barbell_Deadlift",
    "conventional_deadlift": "Barbell_Deadlift",
    "good_morning_barbell": "Good_Morning",
    "romanian_deadlift_db": "Stiff-Legged_Dumbbell_Deadlift",
    "single_leg_rdl_db": "Kettlebell_One-Legged_Deadlift",
    "seated_leg_curl_machine": "Seated_Leg_Curl",
    "lying_leg_curl_machine": "Lying_Leg_Curls",
    "standing_leg_curl_machine": "Standing_Leg_Curl",
    "back_extension_hamstring": "Hyperextensions_Back_Extensions",
    "cable_pull_through_ham": "Pull_Through",
    "cable_standing_leg_curl": "Standing_Leg_Curl",
    "nordic_hamstring_eccentric": "Natural_Glute_Ham_Raise",
    "glute_ham_bridge_floor": "Floor_Glute-Ham_Raise",
    "band_good_morning": "Band_Good_Morning",

    # Glutes
    "hip_thrust_barbell": "Barbell_Hip_Thrust",
    "sumo_deadlift_barbell": "Sumo_Deadlift",
    "glute_bridge_barbell": "Barbell_Glute_Bridge",
    "hip_thrust_dumbbell": "Barbell_Hip_Thrust",
    "sumo_squat_dumbbell": "Plie_Dumbbell_Squat",
    "curtsy_lunge_db": "Crossover_Reverse_Lunge",
    "hip_thrust_machine": "Barbell_Hip_Thrust",
    "hip_abduction_machine": "Thigh_Abductor",
    "glute_kickback_machine": "Glute_Kickback",
    "cable_glute_kickback": "One-Legged_Cable_Kickback",
    "cable_hip_abduction": "Thigh_Abductor",
    "cable_pull_through_glute": "Pull_Through",
    "single_leg_glute_bridge": "Single_Leg_Glute_Bridge",
    "frog_pump_bodyweight": "Butt_Lift_Bridge",
    "band_clamshell_side": "Monster_Walk",

    # Calves
    "standing_calf_raise_machine": "Standing_Calf_Raises",
    "seated_calf_raise_machine": "Seated_Calf_Raise",
    "leg_press_calf_raise": "Calf_Press_On_The_Leg_Press_Machine",
    "smith_standing_calf_raise": "Smith_Machine_Calf_Raise",
    "standing_calf_raise_barbell": "Standing_Barbell_Calf_Raise",
    "single_leg_calf_raise_db": "Calf_Raise_On_A_Dumbbell",
    "seated_calf_raise_db": "Dumbbell_Seated_One-Leg_Calf_Raise",
    "donkey_calf_raise_bw": "Donkey_Calf_Raises",
    "single_leg_calf_bw": "Standing_Dumbbell_Calf_Raise",
    "band_calf_press": "Calf_Raises_-_With_Bands",

    # Abs
    "hanging_leg_raise": "Hanging_Leg_Raise",
    "hanging_knee_raise": "Bent-Knee_Hip_Raise",
    "captains_chair_leg_raise": "Knee_Hip_Raise_On_Parallel_Bars",
    "cable_crunch_kneeling": "Cable_Crunch",
    "cable_woodchop_high_to_low": "Standing_Cable_Wood_Chop",
    "machine_ab_crunch": "Ab_Crunch_Machine",
    "decline_bench_crunch": "Decline_Crunch",
    "weighted_decline_crunch": "Decline_Oblique_Crunch",
    "floor_crunch_classic": "Crunches",
    "reverse_crunch_floor": "Reverse_Crunch",
    "bicycle_crunch": "Air_Bike",
    "dead_bug_bodyweight": "Dead_Bug",
    "russian_twist_db": "Russian_Twist",
    "barbell_ab_rollout": "Barbell_Ab_Rollout_-_On_Knees",
    "band_standing_crunch": "Standing_Rope_Crunch",

    # Core
    "plank_forearm": "Plank",
    "side_plank_forearm": "Side_Bridge",
    "pallof_press_cable": "Pallof_Press",
    "pallof_press_band": "Pallof_Press_With_Rotation",
    "suitcase_carry_db": "Farmers_Walk",
    "suitcase_carry_barbell": "Rickshaw_Carry",
    "bird_dog_bodyweight": "Superman",
    "hollow_body_hold": "Jackknife_Sit-Up",
    "hyperextension_back": "Hyperextensions_Back_Extensions",
    "weighted_hyperextension": "Hyperextensions_Back_Extensions",
    "l_sit_dip_bars": "Knee_Hip_Raise_On_Parallel_Bars",
    "landmine_rotation_bar": "Landmine_180s",
    "cable_anti_rotation_chop": "Standing_Cable_Lift",
    "superman_hold_bw": "Superman",
}


def main():
    with open(EXERCISES_PATHS[0], "r", encoding="utf-8") as f:
        exercises = json.load(f)

    # Verify all 212 exercise IDs are covered
    missing = [e["id"] for e in exercises if e["id"] not in CURATED_MAP]
    if missing:
        raise ValueError(f"Missing curated mappings for: {missing}")

    # Verify all target IDs exist in free-exercise-db
    db_url = "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json"
    db = json.loads(urllib.request.urlopen(db_url, timeout=25).read().decode("utf-8"))
    db_by_id = {e["id"]: e for e in db}

    unique_targets = sorted(set(CURATED_MAP.values()))
    for tid in unique_targets:
        if tid not in db_by_id or len(db_by_id[tid].get("images", [])) < 2:
            raise ValueError(f"Invalid free-exercise-db target ID or missing images: {tid}")

    os.makedirs(MEDIA_DIR, exist_ok=True)
    raw_dir = tempfile.mkdtemp(prefix="atlet_fedb_")

    # Download unique 0.jpg and 1.jpg files concurrently
    jobs = []
    for tid in unique_targets:
        for frame_idx in (0, 1):
            rel_img = db_by_id[tid]["images"][frame_idx]
            out_jpg = os.path.join(MEDIA_DIR, f"{tid}_{frame_idx}.jpg")
            if not os.path.isfile(out_jpg):
                raw_path = os.path.join(raw_dir, f"{tid}_{frame_idx}.jpg")
                url = f"https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/{rel_img}"
                jobs.append((url, raw_path, out_jpg))

    print(f"Downloading {len(jobs)} unique exercise frames ({len(unique_targets)} exercises)...")

    def download_one(item):
        url, raw_path, out_jpg = item
        req = urllib.request.Request(url, headers={"User-Agent": "Atlet-Builder/1.0"})
        with urllib.request.urlopen(req, timeout=25) as r:
            data = r.read()
        with open(raw_path, "wb") as f:
            f.write(data)
        return (raw_path, out_jpg)

    downloaded = []
    if jobs:
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            downloaded = list(pool.map(download_one, jobs))

        # Batch resize & compress to 560x373 JPEG Q78 via System.Drawing in PowerShell
        manifest_txt = os.path.join(raw_dir, "batch.tsv")
        with open(manifest_txt, "w", encoding="utf-8") as mf:
            for src, dst in downloaded:
                mf.write(f"{src}\t{dst}\n")

        ps_script = os.path.join(raw_dir, "resize.ps1")
        with open(ps_script, "w", encoding="utf-8") as pf:
            pf.write(f"""
Add-Type -AssemblyName System.Drawing
$encoder = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object {{ $_.MimeType -eq 'image/jpeg' }}
$encParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
$encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]78)

Get-Content -Encoding UTF8 "{manifest_txt}" | ForEach-Object {{
    $parts = $_ -split "`t"
    $src = $parts[0]; $dst = $parts[1]
    $img = [System.Drawing.Image]::FromFile($src)
    $bmp = New-Object System.Drawing.Bitmap(560, 373)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.DrawImage($img, 0, 0, 560, 373)
    $bmp.Save($dst, $encoder, $encParams)
    $g.Dispose(); $bmp.Dispose(); $img.Dispose()
}}
""")
        subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_script],
            check=True,
        )

    # Save persistent mapping + enrich both exercises.json files
    media_map = {}
    for ex in exercises:
        tid = CURATED_MAP[ex["id"]]
        media_map[ex["id"]] = {
            "startImage": f"./media/exercises/{tid}_0.jpg",
            "endImage": f"./media/exercises/{tid}_1.jpg",
        }
        ex["startImage"] = media_map[ex["id"]]["startImage"]
        ex["endImage"] = media_map[ex["id"]]["endImage"]

    with open(MAP_OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump(media_map, f, ensure_ascii=False, indent=2)
        f.write("\n")

    for path in EXERCISES_PATHS:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(exercises, f, ensure_ascii=False, indent=2)
            f.write("\n")

    total_kb = sum(os.path.getsize(os.path.join(MEDIA_DIR, fn)) for fn in os.listdir(MEDIA_DIR)) / 1024.0
    print(f"Synced {len(exercises)} exercises -> {len(os.listdir(MEDIA_DIR))} files ({total_kb:.1f} KB total)")


if __name__ == "__main__":
    main()
